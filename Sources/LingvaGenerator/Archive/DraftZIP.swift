import Foundation
import ZIPFoundation
import zlib

enum DraftZIP {
    static func decode(_ bytes: Data, operation: String) throws -> Data {
        try Task.checkCancellation()
        if bytes.count > GenerationLimits.archiveBytes {
            throw GenerationError.archiveLimit(operation)
        }
        let envelope = try ZIPEnvelope(bytes, operation: operation)
        try envelope.validateDeflate(in: bytes, operation: operation)

        var payload = Data()
        do {
            let archive = try Archive(data: bytes, accessMode: .read)
            let members = archive.makeIterator()
            guard let entry = members.next(), entry.path == name, entry.type == .file,
                  members.next() == nil else {
                throw invalid(operation, "The ZIP must contain a single regular generation.json member.")
            }
            let crc = try archive.extract(entry, bufferSize: bufferBytes) { chunk in
                try Task.checkCancellation()
                if chunk.count > envelope.payloadBytes - payload.count {
                    throw invalid(operation, "The expanded member exceeds its declared size.")
                }
                payload.append(chunk)
            }
            if payload.count != envelope.payloadBytes || crc != envelope.crc {
                throw invalid(operation, "The generation.json size or CRC does not match the ZIP headers.")
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as GenerationError {
            throw error
        } catch {
            throw invalid(operation, "The ZIP member could not be read.")
        }
        try validatePayload(payload, operation: operation)
        try Task.checkCancellation()
        return payload
    }

    static func encode(_ payload: Data) throws -> Data {
        let operation = "save"
        try Task.checkCancellation()
        try validatePayload(payload, operation: operation)
        do {
            let archive = try Archive(accessMode: .create)
            try archive.addEntry(with: name, type: .file, uncompressedSize: Int64(payload.count),
                                 modificationDate: Date(timeIntervalSince1970: 946_684_800), permissions: 0o600,
                                 compressionMethod: .deflate, bufferSize: bufferBytes) { position, size in
                try Task.checkCancellation()
                let start = payload.startIndex + Int(position)
                return payload.subdata(in: start..<(start + size))
            }
            guard let bytes = archive.data else {
                throw GenerationError.archiveIO(operation, "Could not retrieve the prepared ZIP bytes.")
            }
            if bytes.count > GenerationLimits.archiveBytes {
                throw GenerationError.archiveLimit(operation)
            }
            try Task.checkCancellation()
            return bytes
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as GenerationError {
            throw error
        } catch {
            throw GenerationError.archiveIO(operation, "Could not encode the Deflate member.")
        }
    }
}

extension GenerationError {
    static func archiveIO(_ operation: String, _ reason: String, path: [String] = []) -> Self {
        .init("archiveIO", category: .failure, operation: operation, path: path, reason: reason,
              action: "Check the path and available space, then retry.")
    }

    static func archiveLimit(_ operation: String) -> Self {
        .init("archiveLimit", operation: operation, reason: "The ZIP exceeds the supported archive size.",
              action: "Use a draft within the archive size limit.")
    }
}

private struct ZIPEnvelope {
    let compressedRange: Range<Int>
    let crc: UInt32
    let payloadBytes: Int

    init(_ bytes: Data, operation: String) throws {
        self = try bytes.withUnsafeBytes { fields in
            let name = Array(DraftZIP.name.utf8)
            let dataStart = 30 + name.count
            let end = fields.count - 22
            let directory = end - 46 - name.count
            guard directory > dataStart,
                  fields.zip32(end) == 0x0605_4b50,
                  fields.zip16(end + 4) == 0, fields.zip16(end + 6) == 0,
                  fields.zip16(end + 8) == GenerationLimits.members,
                  fields.zip16(end + 10) == GenerationLimits.members,
                  fields.zip32(end + 12) == 46 + name.count,
                  fields.zip32(end + 16) == directory, fields.zip16(end + 20) == 0 else {
                throw DraftZIP.invalid(operation, "Expected one complete ZIP directory without extra records.")
            }

            // Match both headers before letting the ZIP reader use either view of a field.
            let flags = fields.zip16(directory + 8)
            let attributes = fields.zip32(directory + 38)
            let mode = (attributes >> 16) & 0o170000
            let compressed = fields.zip32(directory + 20)
            let crc = fields.zip32(directory + 16)
            let expanded = fields.zip32(directory + 24)
            guard fields.zip32(0) == 0x0403_4b50, fields.zip32(directory) == 0x0201_4b50,
                  fields.zip16(4) == 20, fields.zip16(directory + 6) == 20,
                  flags & ~UInt16(0x0800) == 0, fields.zip16(6) == flags,
                  fields.zip16(8) == 8, fields.zip16(directory + 10) == 8,
                  fields.zip32(10) == fields.zip32(directory + 12),
                  fields.zip16(26) == name.count, fields.zip16(directory + 28) == name.count,
                  fields.zip16(28) == 0, fields.zip16(directory + 30) == 0,
                  fields.zip16(directory + 32) == 0, fields.zip16(directory + 34) == 0,
                  fields.zip32(directory + 42) == 0, (mode == 0 || mode == 0o100000), attributes & 0x18 == 0,
                  fields[30..<dataStart].elementsEqual(name), fields[(directory + 46)..<end].elementsEqual(name),
                  fields.zip32(14) == crc, fields.zip32(18) == compressed, fields.zip32(22) == expanded,
                  compressed == directory - dataStart else {
                throw DraftZIP.invalid(operation, "Expected matching regular Deflate generation.json headers and exact member boundaries.")
            }
            if expanded > GenerationLimits.payloadBytes {
                throw GenerationError("payloadLimit", operation: operation, path: [DraftZIP.name],
                                      reason: "The declared member size exceeds the payload limit.",
                                      action: "Use a draft within the payload size limit.")
            }
            return ZIPEnvelope(compressedRange: dataStart..<directory, crc: crc, payloadBytes: Int(expanded))
        }
    }

    private init(compressedRange: Range<Int>, crc: UInt32, payloadBytes: Int) {
        self.compressedRange = compressedRange
        self.crc = crc
        self.payloadBytes = payloadBytes
    }
}

private extension DraftZIP {
    static let bufferBytes = 64 * 1_024
    static let name = "generation.json"

    static func invalid(_ operation: String, _ reason: String) -> GenerationError {
        .init("invalidArchive", operation: operation, path: [name], reason: reason,
              action: "Open or write a format 1 draft ZIP containing one generation.json object.")
    }

    static func validatePayload(_ data: Data, operation: String) throws {
        try GeneratorJSON.validate(data)
        let whitespace: Set<UInt8> = [9, 10, 13, 32]
        if data.first(where: { !whitespace.contains($0) }) != 123 {
            throw GenerationError("invalidJSON", operation: operation, path: [name],
                                  reason: "The generation.json root must be an object.",
                                  action: "Supply a JSON object as the draft payload.")
        }
    }
}

private extension ZIPEnvelope {
    func validateDeflate(in bytes: Data, operation: String) throws {
        // ZIPFoundation verifies content but doesn't report unconsumed Deflate input.
        // Confirm exact consumption using one reusable output buffer.
        let output = UnsafeMutablePointer<UInt8>.allocate(capacity: DraftZIP.bufferBytes)
        defer { output.deallocate() }
        try bytes.withUnsafeBytes { (fields: UnsafeRawBufferPointer) in
            let source = fields.bindMemory(to: UInt8.self)
            guard let start = source.baseAddress?.advanced(by: compressedRange.lowerBound) else {
                throw DraftZIP.invalid(operation, "Missing Deflate data.")
            }
            var stream = z_stream()
            let size = Int32(MemoryLayout<z_stream>.size)
            guard inflateInit2_(&stream, -MAX_WBITS, zlibVersion(), size) == Z_OK else {
                throw DraftZIP.invalid(operation, "Could not initialize the Deflate reader.")
            }
            defer { inflateEnd(&stream) }
            stream.next_in = UnsafeMutablePointer(mutating: start)
            stream.avail_in = UInt32(compressedRange.count)
            var remainingBytes = payloadBytes
            while true {
                try Task.checkCancellation()
                let previousInput = stream.avail_in
                stream.next_out = output
                stream.avail_out = UInt32(DraftZIP.bufferBytes)
                let result = inflate(&stream, Z_NO_FLUSH)
                let produced = DraftZIP.bufferBytes - Int(stream.avail_out)
                if produced > remainingBytes {
                    throw DraftZIP.invalid(operation, "The expanded member exceeds its declared size.")
                }
                remainingBytes -= produced
                if result == Z_STREAM_END {
                    if stream.avail_in != 0 || remainingBytes != 0 {
                        throw DraftZIP.invalid(operation, "The Deflate stream does not match the declared member boundaries.")
                    }
                    return
                }
                if result != Z_OK || (previousInput == stream.avail_in && produced == 0) {
                    throw DraftZIP.invalid(operation, "The Deflate stream is damaged or incomplete.")
                }
            }
        }
    }
}

private extension UnsafeRawBufferPointer {
    func zip16(_ offset: Int) -> UInt16 {
        UInt16(littleEndian: loadUnaligned(fromByteOffset: offset, as: UInt16.self))
    }

    func zip32(_ offset: Int) -> UInt32 {
        UInt32(littleEndian: loadUnaligned(fromByteOffset: offset, as: UInt32.self))
    }
}
