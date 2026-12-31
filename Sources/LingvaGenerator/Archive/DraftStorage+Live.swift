import Darwin
import Foundation

extension DraftStorage {
    static var live: DraftStorage {
        .init(prepare: DraftFiles.prepare, read: DraftFiles.open)
    }
}

private enum DraftFiles {
    @concurrent static func open(_ url: URL) async throws -> OpenedDraft {
        try Task.checkCancellation()
        let location = try DraftLocation(url, operation: "open")
        guard let bytes = try location.readArchive(location.name, operation: "open") else {
            throw GenerationError.archiveIO("open", "The draft file does not exist.")
        }
        let payload = try DraftZIP.decode(bytes, operation: "open")
        return OpenedDraft(archive: bytes, payload: payload)
    }

    @concurrent static func prepare(_ url: URL, payload: Data, expectedArchive: Data?) async throws -> PreparedDraft {
        try Task.checkCancellation()
        if let expectedArchive, expectedArchive.count > GenerationLimits.archiveBytes {
            throw GenerationError.archiveLimit("save")
        }
        let encoded = try DraftZIP.encode(payload)
        let location = try DraftLocation(url, operation: "save")
        let temporary = DraftLocation.reservedPrefix + "tmp-" + UUID().uuidString
        try location.writeTemporary(temporary, bytes: encoded)
        do {
            guard let verified = try location.readArchive(temporary, operation: "save"),
                  verified == encoded, try DraftZIP.decode(verified, operation: "save") == payload else {
                throw GenerationError.archiveIO("save", "The prepared file did not reopen with the expected bytes.")
            }
            try Task.checkCancellation()
            let pending = PendingDraft(archive: verified, expected: expectedArchive, location: location, temporary: temporary)
            return PreparedDraft(cancel: pending.cancel, commit: pending.commit)
        } catch {
            location.removeTemporary(temporary)
            throw error
        }
    }
}

/// The directory descriptor is immutable and remains open for all operations that retain this location.
private final class DraftLocation: @unchecked Sendable {
    static let reservedPrefix = ".lingva-archive-"

    let directory: Int32
    let name: String

    init(_ url: URL, operation: String) throws {
        let name = url.lastPathComponent
        if !url.isFileURL || url.hasDirectoryPath || name.isEmpty || name == "." || name == ".." ||
            name.lowercased().hasPrefix(Self.reservedPrefix) || url.path.utf8.contains(0) {
            throw GenerationError.archiveIO(operation, "Expected a draft file URL outside the reserved archive names.")
        }
        let parent = url.deletingLastPathComponent().path
        let descriptor = Darwin.open(parent, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        if descriptor < 0 { throw Self.ioFailure(operation, "Cannot open the draft directory", errno) }
        self.directory = descriptor
        self.name = name
    }

    deinit {
        Darwin.close(directory)
    }

    static func conflict() -> GenerationError {
        .init("fileConflict", category: .conflict, operation: "save",
              reason: "The destination does not match the previously opened archive.",
              action: "Reopen the draft or choose an unused destination, then retry.")
    }

    func acquireLock(checkCancellation: () throws -> Void) throws -> Int32 {
        let lockName = Self.reservedPrefix + "lock-" + name
        let descriptor = try openSiblingLock(lockName, checkCancellation: checkCancellation)
        do {
            let opened = try Self.regularFile(descriptor, operation: "save")
            if opened.st_nlink != 1 {
                throw GenerationError.archiveIO("save", "The sibling lock must have one filesystem link.")
            }
            while true {
                try checkCancellation()
                if flock(descriptor, LOCK_EX | LOCK_NB) == 0 { break }
                let failure = errno
                if failure == EINTR { continue }
                if failure != EWOULDBLOCK { throw Self.ioFailure("save", "Cannot acquire the sibling lock", failure) }
                Thread.sleep(forTimeInterval: 0.01)
            }
            var current = stat()
            if fstatat(directory, lockName, &current, AT_SYMLINK_NOFOLLOW) != 0 ||
                current.st_dev != opened.st_dev || current.st_ino != opened.st_ino {
                throw GenerationError.archiveIO("save", "The sibling lock changed during acquisition.")
            }
            return descriptor
        } catch {
            Darwin.close(descriptor)
            throw error
        }
    }

    func readArchive(_ file: String, operation: String) throws -> Data? {
        let descriptor = openat(directory, file, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if descriptor < 0 {
            let failure = errno
            if failure == ENOENT { return nil }
            throw Self.ioFailure(operation, "Cannot open the archive file", failure)
        }
        defer { Darwin.close(descriptor) }
        let info = try Self.regularFile(descriptor, operation: operation)
        if info.st_size > GenerationLimits.archiveBytes {
            throw GenerationError.archiveLimit(operation)
        }
        var result = Data()
        result.reserveCapacity(Int(info.st_size))
        var buffer = [UInt8](repeating: 0, count: Self.chunkBytes)
        while true {
            try Task.checkCancellation()
            let count = buffer.withUnsafeMutableBytes { region in
                Darwin.read(descriptor, region.baseAddress, min(region.count, GenerationLimits.archiveBytes - result.count + 1))
            }
            if count < 0 {
                let failure = errno
                if failure == EINTR { continue }
                throw Self.ioFailure(operation, "Cannot read the archive file", failure)
            }
            if count == 0 { return result }
            if count > GenerationLimits.archiveBytes - result.count {
                throw GenerationError.archiveLimit(operation)
            }
            result.append(contentsOf: buffer.prefix(count))
        }
    }

    func removeTemporary(_ file: String) {
        _ = unlinkat(directory, file, 0)
    }

    func rename(_ temporary: String, replacing: Bool) throws {
        let status = replacing
            ? renameat(directory, temporary, directory, name)
            : renameatx_np(directory, temporary, directory, name, UInt32(RENAME_EXCL))
        if status != 0 {
            let failure = errno
            if !replacing && failure == EEXIST { throw Self.conflict() }
            throw Self.ioFailure("save", "Cannot publish the prepared archive", failure)
        }
    }

    func writeTemporary(_ file: String, bytes: Data) throws {
        let descriptor = openat(directory, file, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        if descriptor < 0 { throw Self.ioFailure("save", "Cannot create a private temporary file", errno) }
        var isOpen = true
        do {
            try bytes.withUnsafeBytes { region in
                guard let start = region.baseAddress else { return }
                var position = 0
                while position < region.count {
                    try Task.checkCancellation()
                    let count = Darwin.write(descriptor, start.advanced(by: position),
                                             min(Self.chunkBytes, region.count - position))
                    if count <= 0 {
                        let failure = count < 0 ? errno : EIO
                        if failure == EINTR { continue }
                        throw Self.ioFailure("save", "Cannot write the prepared archive", failure)
                    }
                    position += count
                }
            }
            while fsync(descriptor) != 0 {
                let failure = errno
                if failure != EINTR { throw Self.ioFailure("save", "Cannot flush the prepared archive", failure) }
                try Task.checkCancellation()
            }
            isOpen = false
            if Darwin.close(descriptor) != 0 {
                throw Self.ioFailure("save", "Cannot close the prepared archive", errno)
            }
        } catch {
            if isOpen { Darwin.close(descriptor) }
            removeTemporary(file)
            throw error
        }
    }
}

/// State is protected by the mutex. A commit takes ownership of the temporary file once.
private final class PendingDraft: @unchecked Sendable {
    private let archive: Data
    private let expected: Data?
    private let location: DraftLocation
    private let mutex = NSLock()
    private var cancelled = false
    private var temporary: String?

    init(archive: Data, expected: Data?, location: DraftLocation, temporary: String) {
        self.archive = archive
        self.expected = expected
        self.location = location
        self.temporary = temporary
    }

    deinit {
        cancel()
    }

    func cancel() {
        let file = mutex.withLock {
            cancelled = true
            let file = temporary
            temporary = nil
            return file
        }
        if let file { location.removeTemporary(file) }
    }

    func commit() throws -> Data {
        guard let file = mutex.withLock({ () -> String? in
            defer { temporary = nil }
            return temporary
        }) else { throw CancellationError() }

        var published = false
        defer {
            if !published { location.removeTemporary(file) }
        }
        let lock = try location.acquireLock(checkCancellation: checkCancellation)
        defer { Darwin.close(lock) }
        let current: Data?
        do {
            current = try location.readArchive(location.name, operation: "save")
        } catch let error as GenerationError where error.code == "archiveLimit" {
            throw DraftLocation.conflict()
        }
        if current != expected { throw DraftLocation.conflict() }

        try mutex.withLock {
            if cancelled { throw CancellationError() }
            try Task.checkCancellation()
            try location.rename(file, replacing: expected != nil)
        }
        published = true
        return archive
    }

    private func checkCancellation() throws {
        if mutex.withLock({ cancelled }) { throw CancellationError() }
        try Task.checkCancellation()
    }
}

private extension DraftLocation {
    static let chunkBytes = 64 * 1_024

    static func ioFailure(_ operation: String, _ detail: String, _ code: Int32) -> GenerationError {
        GenerationError.archiveIO(operation, "\(detail) (POSIX error \(code)).")
    }

    static func regularFile(_ descriptor: Int32, operation: String) throws -> stat {
        var info = stat()
        if fstat(descriptor, &info) != 0 {
            throw ioFailure(operation, "Cannot inspect the archive file or lock", errno)
        }
        if info.st_mode & S_IFMT != S_IFREG {
            throw GenerationError.archiveIO(operation, "Expected a regular archive file or lock.")
        }
        return info
    }

    func openSiblingLock(_ file: String, checkCancellation: () throws -> Void) throws -> Int32 {
        let flags = O_RDWR | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC
        while true {
            try checkCancellation()
            let existing = openat(directory, file, flags)
            if existing >= 0 { return existing }
            let openingFailure = errno
            if openingFailure == EINTR { continue }
            if openingFailure != ENOENT {
                throw Self.ioFailure("save", "Cannot open the sibling lock", openingFailure)
            }
            let created = openat(directory, file, flags | O_CREAT | O_EXCL, 0o600)
            if created >= 0 { return created }
            let creationFailure = errno
            if creationFailure != EEXIST && creationFailure != EINTR {
                throw Self.ioFailure("save", "Cannot create the sibling lock", creationFailure)
            }
        }
    }
}
