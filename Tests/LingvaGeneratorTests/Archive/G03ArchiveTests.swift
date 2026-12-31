import Darwin
import Foundation
@testable import LingvaGenerator
import XCTest
import ZIPFoundation

@MainActor
final class G03ArchiveTests: XCTestCase {
    func testCancellingBeforeAndAfterPublication() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("cancel.lingva")
        let storage = DraftStorage.live
        let first = Data(#"{"decision":"pending"}"#.utf8)
        let second = Data(#"{"decision":"applied"}"#.utf8)
        let pending = try await storage.prepare(url, first, nil)
        let baseline = try pending.commit()

        let discarded = try await storage.prepare(url, second, baseline)
        discarded.cancel()
        discarded.cancel()
        XCTAssertThrowsError(try discarded.commit()) { XCTAssertTrue($0 is CancellationError) }
        try assertNoTemporaryFiles(in: directory)
        XCTAssertEqual(try Data(contentsOf: url), baseline)

        let taskCancelled = try await storage.prepare(url, second, baseline)
        do {
            _ = try await Task {
                withUnsafeCurrentTask { $0?.cancel() }
                return try taskCancelled.commit()
            }.value
            XCTFail("Cancelled task published a file")
        } catch is CancellationError {}
        try assertNoTemporaryFiles(in: directory)
        XCTAssertEqual(try Data(contentsOf: url), baseline)

        let applied = try await storage.prepare(url, second, baseline)
        let saved = try await Task {
            let committed = try applied.commit()
            withUnsafeCurrentTask { $0?.cancel() }
            return committed
        }.value
        applied.cancel()
        XCTAssertEqual(try Data(contentsOf: url), saved)
        let reopened = try await storage.read(url)
        XCTAssertEqual(reopened.payload, second)
        try assertNoTemporaryFiles(in: directory)
    }

    func testCodecsPreserveExactPayloadAndSupportPlainZIPWriters() throws {
        let source = Data("a {\n \"state\": \"é\", \"values\": [true, null, 18446744073709551615] }".utf8)
        let payload = source.dropFirst()
        let bytes = try DraftZIP.encode(payload)
        let reopened = try DraftZIP.decode(bytes, operation: "open")
        XCTAssertEqual(reopened, payload)

        let archive = try Archive(data: bytes, accessMode: .read)
        XCTAssertEqual(Array(archive).map(\.path), ["generation.json"])
        XCTAssertTrue(try XCTUnwrap(archive["generation.json"]).isCompressed)
        let layout = Layout(bytes)
        let plain = bytes.setting(UInt16(0), at: 6)
            .setting(UInt16(0), at: layout.directory + 8)
            .setting(UInt32(0o600 << 16), at: layout.directory + 38)
        XCTAssertEqual(try DraftZIP.decode(plain, operation: "open"), payload)
    }

    func testCorruptAndInconsistentZIPViewsAreRejected() throws {
        let bytes = try DraftZIP.encode(Data(#"{"state":"pending"}"#.utf8))
        let layout = Layout(bytes)
        var extraCompressedByte = bytes
        extraCompressedByte.insert(0, at: layout.directory)
        extraCompressedByte = extraCompressedByte.setting(UInt32(layout.compressedSize + 1), at: 18)
            .setting(UInt32(layout.compressedSize + 1), at: layout.directory + 21)
            .setting(UInt32(layout.directory + 1), at: layout.end + 17)
        let badCRC = bytes.setting(UInt32(0), at: 14).setting(UInt32(0), at: layout.directory + 16)
        let shortExpansion = bytes.setting(UInt32(2), at: 22).setting(UInt32(2), at: layout.directory + 24)
        let longExpansion = bytes.setting(UInt32(128), at: 22).setting(UInt32(128), at: layout.directory + 24)
        let cases: [(String, Data)] = [
            ("truncated ZIP", bytes.dropLast()),
            ("empty ZIP", Data()),
            ("trailing ZIP data", bytes + Data([0])),
            ("prepended byte", Data([0]) + bytes),
            ("wrong directory size", bytes.setting(UInt32(1), at: layout.end + 12)),
            ("wrong directory offset", bytes.setting(UInt32(0), at: layout.end + 16)),
            ("second member claimed", bytes.setting(UInt16(2), at: layout.end + 8).setting(UInt16(2), at: layout.end + 10)),
            ("second member present", try rawZIP(Data("{}".utf8), extraMember: true)),
            ("multidisk", bytes.setting(UInt16(1), at: layout.end + 4)),
            ("local name", bytes.setting(UInt8(47), at: 30)),
            ("directory name", bytes.setting(UInt8(47), at: layout.directory + 46)),
            ("other name", try rawZIP(Data("{}".utf8), name: "unrelated.json")),
            ("unsafe name", try rawZIP(Data("{}".utf8), name: "../generation.json")),
            ("symlink mode", bytes.setting(UInt32(0o120777 << 16), at: layout.directory + 38)),
            ("fifo mode", bytes.setting(UInt32(0o010600 << 16), at: layout.directory + 38)),
            ("directory attribute", bytes.setting(UInt32(0x10), at: layout.directory + 38)),
            ("stored", try rawZIP(Data("{}".utf8), compression: .none)),
            ("disagreeing compression", bytes.setting(UInt16(0), at: 8)),
            ("unsupported descriptor", bytes.setting(UInt16(0x0808), at: 6).setting(UInt16(0x0808), at: layout.directory + 8)),
            ("invalid CRC", badCRC),
            ("wrong expanded size, small", shortExpansion),
            ("wrong expanded size, large", longExpansion),
            ("damaged stream", bytes.setting(UInt8(0xff), at: 45)),
            ("trailing member data", extraCompressedByte)
        ]
        try cases.forEach { label, damaged in
            XCTAssertThrowsError(try DraftZIP.decode(damaged, operation: "open"), label) {
                XCTAssertEqual(($0 as? GenerationError)?.code, "invalidArchive", label)
            }
        }
    }

    func testLimitsAndStrictJSONBeforeSaveAndAfterExpansion() throws {
        let depth = GenerationLimits.jsonDepth
        let nested = "{\"children\":" + String(repeating: "[", count: depth) + "0" + String(repeating: "]", count: depth) + "}"
        let cases: [(Data, String, [String]?)] = [
            (Data(#"{"id":1,"id":2}"#.utf8), "duplicateKey", ["id"]),
            (Data(#"{"x":1e0}"#.utf8), "invalidInteger", ["x"]),
            (Data("[1]".utf8), "invalidJSON", ["generation.json"]),
            (Data("\u{feff}{}".utf8), "invalidJSON", nil),
            (Data([0x7b, 0xff, 0x7d]), "invalidUTF8", nil),
            (Data(nested.utf8), "depthLimit", nil)
        ]
        try cases.forEach { payload, code, path in
            assertError(code, path: path) { try DraftZIP.encode(payload) }
            let raw = try rawZIP(payload)
            assertError(code, path: path) { try DraftZIP.decode(raw, operation: "open") }
        }

        let limit = GenerationLimits.payloadBytes
        var maximum = Data("{\"x\":\"".utf8)
        maximum.append(Data(repeating: 120, count: limit - maximum.count - 2))
        maximum.append(contentsOf: [34, 125])
        let maximumZIP = try DraftZIP.encode(maximum)
        XCTAssertEqual(try DraftZIP.decode(maximumZIP, operation: "open"), maximum)
        maximum.append(32)
        assertError("payloadLimit") { try DraftZIP.encode(maximum) }
        let largeZIP = try rawZIP(maximum)
        assertError("payloadLimit") { try DraftZIP.decode(largeZIP, operation: "open") }
        let layout = Layout(largeZIP)
        let falseLength = largeZIP.setting(UInt32(limit), at: 22).setting(UInt32(limit), at: layout.directory + 24)
        assertError("invalidArchive") { try DraftZIP.decode(falseLength, operation: "open") }
        assertError("archiveLimit") {
            try DraftZIP.decode(Data(count: GenerationLimits.archiveBytes + 1), operation: "open")
        }
    }

    func testReplacementComparesExactBytesAndCleansUpAfterConflicts() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("project.lingva")
        let storage = DraftStorage.live
        let original = Data(#"{"revision":7,"value":0}"#.utf8)
        let alternate = Data(#"{"revision":7,"value":1}"#.utf8)
        let initial = try await storage.prepare(url, original, nil)
        let baseline = try initial.commit()
        XCTAssertEqual(try Data(contentsOf: url), baseline)
        let opened = try await storage.read(url)
        XCTAssertEqual(opened.archive, baseline)
        XCTAssertEqual(opened.payload, original)
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        XCTAssertEqual(attrs[.posixPermissions] as? Int, 0o600)

        let stale = try await storage.prepare(url, original, opened.archive)
        let current = try await storage.prepare(url, alternate, opened.archive)
        let currentBytes = try current.commit()
        let create = try await storage.prepare(url, original, nil)
        try [stale, create].forEach { pending in
            XCTAssertThrowsError(try pending.commit()) { error in
                XCTAssertEqual((error as? GenerationError)?.category, .conflict)
            }
        }
        XCTAssertEqual(try Data(contentsOf: url), currentBytes)
        let reopening = try await storage.read(url)
        XCTAssertEqual(reopening.payload, alternate)

        let missing = try await storage.prepare(url, original, currentBytes)
        try FileManager.default.removeItem(at: url)
        XCTAssertThrowsError(try missing.commit()) { error in
            XCTAssertEqual((error as? GenerationError)?.category, .conflict)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        try assertNoTemporaryFiles(in: directory)
    }

    func testSpecialFilesAndSymlinksAreRejected() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let original = directory.appendingPathComponent("original.lingva")
        let storage = DraftStorage.live
        let payload = Data("{}".utf8)
        let preparation = try await storage.prepare(original, payload, nil)
        let baseline = try preparation.commit()
        let link = directory.appendingPathComponent("link.lingva")
        let fifo = directory.appendingPathComponent("fifo.lingva")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: original)
        XCTAssertEqual(mkfifo(fifo.path, 0o600), 0)

        for file in [link, fifo] {
            do {
                _ = try await storage.read(file)
                XCTFail("Read a special file")
            } catch let error as GenerationError {
                XCTAssertEqual(error.category, .failure)
            }
            let pending = try await storage.prepare(file, payload, nil)
            XCTAssertThrowsError(try pending.commit()) {
                XCTAssertEqual(($0 as? GenerationError)?.category, .failure)
            }
        }

        let locked = directory.appendingPathComponent("locked.lingva")
        let lockLink = directory.appendingPathComponent(".lingva-archive-lock-locked.lingva")
        try FileManager.default.createSymbolicLink(at: lockLink, withDestinationURL: original)
        let pending = try await storage.prepare(locked, payload, nil)
        XCTAssertThrowsError(try pending.commit()) {
            XCTAssertEqual(($0 as? GenerationError)?.category, .failure)
        }
        XCTAssertEqual(try Data(contentsOf: original), baseline)
        XCTAssertFalse(FileManager.default.fileExists(atPath: locked.path))
        try assertNoTemporaryFiles(in: directory)
    }
}

private struct Layout {
    let compressedSize: Int
    let directory: Int
    let end: Int

    init(_ bytes: Data) {
        let end = bytes.count - 22
        let directory = bytes.withUnsafeBytes {
            Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: end + 16, as: UInt32.self)))
        }
        self.end = end
        self.directory = directory
        compressedSize = directory - 45
    }
}

private extension G03ArchiveTests {
    func assertError(
        _ code: String, path: [String]? = nil, file: StaticString = #filePath, line: UInt = #line, _ operation: () throws -> Data
    ) {
        XCTAssertThrowsError(try operation(), file: file, line: line) {
            let diagnostic = $0 as? GenerationError
            XCTAssertEqual(diagnostic?.code, code, file: file, line: line)
            if let path { XCTAssertEqual(diagnostic?.path, path, file: file, line: line) }
        }
    }

    func assertNoTemporaryFiles(in directory: URL) throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertFalse(files.contains { $0.hasPrefix(".lingva-archive-tmp-") })
    }

    func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    func rawZIP(
        _ payload: Data, name: String = "generation.json", compression: CompressionMethod = .deflate, extraMember: Bool = false
    ) throws -> Data {
        let archive = try Archive(accessMode: .create)
        try archive.addEntry(with: name, type: .file, uncompressedSize: Int64(payload.count), compressionMethod: compression) {
            position, size in
            payload.subdata(in: Int(position)..<(Int(position) + size))
        }
        if extraMember {
            try archive.addEntry(with: "extra.json", type: .file, uncompressedSize: Int64(2), compressionMethod: compression) {
                _, _ in Data("{}".utf8)
            }
        }
        return try XCTUnwrap(archive.data)
    }
}

private extension Data {
    func setting<T: FixedWidthInteger>(_ number: T, at offset: Int) -> Data {
        var copy = self
        Swift.withUnsafeBytes(of: number.littleEndian) { field in
            copy.replaceSubrange(offset..<(offset + field.count), with: field)
        }
        return copy
    }
}
