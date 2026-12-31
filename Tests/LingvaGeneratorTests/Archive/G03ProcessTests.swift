import Darwin
import Foundation
@testable import LingvaGenerator
import XCTest

final class G03ProcessTests: XCTestCase {
    func testConcurrentCreatorsAndReplacers() async throws {
        if let location = ProcessInfo.processInfo.environment["LINGVA_G03_PROCESS_FIXTURE"] {
            try await runWorker(in: URL(fileURLWithPath: location, isDirectory: true))
            return
        }

        try await withWorkspace { directory in
            let destination = directory.appendingPathComponent("draft.lingva")
            let created = try await race("create", in: directory, expected: nil)
            let lock = try lockIdentity(in: directory)
            let replaced = try await race("replace", in: directory, expected: created.archive)
            XCTAssertNotEqual(created.archive, replaced.archive)
            XCTAssertEqual(try lockIdentity(in: directory), lock)
            XCTAssertEqual(try Data(contentsOf: destination), replaced.archive)
        }
    }

    func testFailedSubprocessWriteLeavesThePriorArchiveAndLock() async throws {
        try await withWorkspace { directory in
            let destination = directory.appendingPathComponent("draft.lingva")
            let payload = Data(#"{"revision":7,"writer":"original"}"#.utf8)
            let initial = try await DraftStorage.live.prepare(destination, payload, nil)
            let archive = try initial.commit()
            let lock = try lockIdentity(in: directory)

            let fixture = try Fixture("limited", in: directory, expected: archive)
            let worker = try startWorker("limited", fixture: fixture)
            defer { stop(worker) }
            try await wait("limited writer") { !worker.isRunning }
            try checkExit(worker, log: fixture.file("limited.log"))
            XCTAssertEqual(try String(contentsOf: fixture.file("limited.result"), encoding: .utf8), "write failure")

            let restored = try await DraftStorage.live.read(destination)
            XCTAssertEqual(restored.archive, archive)
            XCTAssertEqual(restored.payload, payload)
            XCTAssertEqual(try lockIdentity(in: directory), lock)
        }
    }
}

private extension G03ProcessTests {
    struct Fixture {
        let directory: URL
        let destination: URL

        init(_ round: String, in workspace: URL, expected: Data?) throws {
            directory = workspace.appendingPathComponent(round, isDirectory: true)
            destination = workspace.appendingPathComponent("draft.lingva")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            try expected?.write(to: directory.appendingPathComponent("expected.zip"))
        }
    }

    struct LockIdentity: Equatable {
        let device: NSNumber
        let inode: NSNumber
    }

    enum ProcessFailure: Error {
        case childFailed(Int32, String)
        case timeout(String)
    }

    func checkExit(_ process: Process, log: URL) throws {
        if process.terminationReason != .exit || process.terminationStatus != 0 {
            let text = try String(contentsOf: log, encoding: .utf8)
            throw ProcessFailure.childFailed(process.terminationStatus, text)
        }
    }

    func forceWriteFailure(fixture: Fixture, expected: Data?) async throws {
        var original = rlimit()
        if getrlimit(RLIMIT_FSIZE, &original) != 0 { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        var limited = original
        limited.rlim_cur = 1
        let previous = signal(SIGXFSZ, SIG_IGN)
        defer { _ = signal(SIGXFSZ, previous) }
        if setrlimit(RLIMIT_FSIZE, &limited) != 0 { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { XCTAssertEqual(setrlimit(RLIMIT_FSIZE, &original), 0) }

        do {
            let prepared = try await DraftStorage.live.prepare(fixture.destination, payload("limited"), expected)
            prepared.cancel()
            XCTFail("Preparing a ZIP with a one-byte file limit should fail")
        } catch let error as GenerationError {
            XCTAssertEqual(error.category, .failure)
            XCTAssertEqual(error.code, "archiveIO")
            XCTAssertEqual(error.operation, "save")
            XCTAssertTrue(error.reason.contains("POSIX error \(EFBIG)"), error.reason)
        }
    }

    func lockIdentity(in directory: URL) throws -> LockIdentity {
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
        let siblings = try files.filter { file in
            if file.lastPathComponent == "draft.lingva" { return false }
            return try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true
        }
        XCTAssertEqual(siblings.count, 1, "The stable lock should be the only regular sibling after publication or failure")
        let attributes = try FileManager.default.attributesOfItem(atPath: XCTUnwrap(siblings.first).path)
        return LockIdentity(device: try XCTUnwrap(attributes[.systemNumber] as? NSNumber),
                            inode: try XCTUnwrap(attributes[.systemFileNumber] as? NSNumber))
    }

    func payload(_ writer: String) -> Data {
        Data(#"{"revision":7,"writer":"\#(writer)"}"#.utf8)
    }

    func race(_ round: String, in workspace: URL, expected: Data?) async throws -> OpenedDraft {
        let fixture = try Fixture(round, in: workspace, expected: expected)
        let writers = ["one", "two"]
        var workers: [Process] = []
        defer { workers.forEach(stop) }
        try writers.forEach { writer in
            workers.append(try startWorker(writer, fixture: fixture))
        }
        try await wait("both writers to prepare") {
            try zip(writers, workers).forEach { writer, worker in
                if !worker.isRunning { try checkExit(worker, log: fixture.file(writer + ".log")) }
            }
            return writers.allSatisfy { FileManager.default.fileExists(atPath: fixture.file($0 + ".ready").path) }
        }

        if let expected {
            XCTAssertEqual(try Data(contentsOf: fixture.destination), expected)
        } else {
            XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.destination.path))
        }
        try Data().write(to: fixture.file("go"), options: .atomic)

        try await wait("both writers to exit") { workers.allSatisfy { !$0.isRunning } }
        let outcomes = try zip(writers, workers).map { writer, worker in
            try checkExit(worker, log: fixture.file(writer + ".log"))
            return try String(contentsOf: fixture.file(writer + ".result"), encoding: .utf8)
        }
        XCTAssertEqual(outcomes.sorted(), ["committed", "conflict"])
        let winner = try XCTUnwrap(zip(writers, outcomes).first { $0.1 == "committed" }?.0)
        let opened = try await DraftStorage.live.read(fixture.destination)
        // The contender payloads and the preceding round all carry revision 7.
        XCTAssertEqual(opened.payload, payload(round + "-" + winner))
        XCTAssertEqual(opened.archive, try Data(contentsOf: fixture.file(winner + ".archive")))
        return opened
    }

    func runWorker(in directory: URL) async throws {
        let writer = try XCTUnwrap(ProcessInfo.processInfo.environment["LINGVA_G03_PROCESS_WRITER"])
        let fixture = Fixture(directory: directory)
        let expected = try FileManager.default.fileExists(atPath: fixture.file("expected.zip").path)
            ? Data(contentsOf: fixture.file("expected.zip")) : nil

        if writer == "limited" {
            try await forceWriteFailure(fixture: fixture, expected: expected)
            try Data("write failure".utf8).write(to: fixture.file(writer + ".result"))
            return
        }

        let prepared = try await DraftStorage.live.prepare(
            fixture.destination, payload(directory.lastPathComponent + "-" + writer), expected
        )
        defer { prepared.cancel() }
        try Data().write(to: fixture.file(writer + ".ready"), options: .atomic)
        try await wait("publication gate") { FileManager.default.fileExists(atPath: fixture.file("go").path) }
        let outcome: String
        do {
            let archive = try prepared.commit()
            try archive.write(to: fixture.file(writer + ".archive"))
            outcome = "committed"
        } catch let error as GenerationError where error.category == .conflict {
            outcome = "conflict"
        }
        try Data(outcome.utf8).write(to: fixture.file(writer + ".result"))
    }

    func startWorker(_ writer: String, fixture: Fixture) throws -> Process {
        let log = fixture.file(writer + ".log")
        try Data().write(to: log)
        let handle = try FileHandle(forWritingTo: log)
        defer { try? handle.close() }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["xctest", "-XCTest", "LingvaGeneratorTests.G03ProcessTests/testConcurrentCreatorsAndReplacers",
                             Bundle(for: G03ProcessTests.self).bundleURL.path]
        process.currentDirectoryURL = fixture.directory
        var environment = ProcessInfo.processInfo.environment
        environment["LINGVA_G03_PROCESS_FIXTURE"] = fixture.directory.path
        environment["LINGVA_G03_PROCESS_WRITER"] = writer
        process.environment = environment
        process.standardOutput = handle
        process.standardError = handle
        try process.run()
        return process
    }

    func stop(_ process: Process) {
        if process.isRunning { process.terminate() }
        process.waitUntilExit()
    }

    func wait(_ description: String, until condition: () throws -> Bool) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(30))
        while try !condition() {
            if clock.now >= deadline { throw ProcessFailure.timeout(description) }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    func withWorkspace(_ body: (URL) async throws -> Void) async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("G03-process-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        try await body(directory)
    }
}

private extension G03ProcessTests.Fixture {
    init(directory: URL) {
        self.directory = directory
        destination = directory.deletingLastPathComponent().appendingPathComponent("draft.lingva")
    }

    func file(_ name: String) -> URL {
        directory.appendingPathComponent(name)
    }
}
