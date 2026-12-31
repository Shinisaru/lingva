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

    func testDelayedWorkerTimesOutAndIsReaped() async throws {
        try await withWorkspace { directory in
            let fixture = try Fixture("timeout", in: directory, expected: nil)
            let worker = try startWorker("delayed", fixture: fixture)
            defer { cleanUp(worker) }
            try await wait("delayed writer to start", workers: [worker]) {
                if let exit = try worker.pollExit() {
                    throw ProcessFailure.earlyExit(worker.name, exit, worker.output())
                }
                return FileManager.default.fileExists(atPath: fixture.file("delayed.ready").path)
            }

            let group = try String(contentsOf: fixture.file("delayed.group"), encoding: .utf8)
            XCTAssertEqual(group, String(worker.pid), "The XCTest worker must belong to the group being stopped.")

            let clock = ContinuousClock()
            let started = clock.now
            do {
                try await wait("delayed writer", timeout: .milliseconds(100), workers: [worker]) {
                    try worker.succeeded()
                }
                XCTFail("The delayed writer should time out")
            } catch ProcessFailure.timeout(let message, let output) {
                XCTAssertEqual(message, "delayed writer")
                XCTAssertTrue(output.contains("delayed writer ready"), output)
            }
            try worker.stop()
            XCTAssertEqual(try worker.pollExit(), .signal(SIGKILL))
            assertReaped(worker)
            XCTAssertLessThan(started.duration(to: clock.now), .seconds(5))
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
            defer { cleanUp(worker) }
            try await wait("limited writer", workers: [worker]) { try worker.succeeded() }
            XCTAssertEqual(try String(contentsOf: fixture.file("limited.result"), encoding: .utf8), "write failure")

            let restored = try await DraftStorage.live.read(destination)
            XCTAssertEqual(restored.archive, archive)
            XCTAssertEqual(restored.payload, payload)
            XCTAssertEqual(try lockIdentity(in: directory), lock)
        }
    }

    func testFailingWorkerReportsExitStatusAndOutput() async throws {
        try await withWorkspace { directory in
            let fixture = try Fixture("failure", in: directory, expected: nil)
            let worker = try startWorker("failing", fixture: fixture)
            defer { cleanUp(worker) }
            do {
                try await wait("failing writer", workers: [worker]) { try worker.succeeded() }
                XCTFail("The failing writer should exit with status 17")
            } catch ProcessFailure.childFailed(let name, let exit, let output) {
                XCTAssertEqual(name, "failing")
                XCTAssertEqual(exit, .exit(17))
                XCTAssertTrue(output.contains("deliberate writer failure"), output)
            }
            assertReaped(worker)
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

    enum ProcessFailure: CustomStringConvertible, Error {
        case childFailed(String, WorkerExit, String)
        case earlyExit(String, WorkerExit, String)
        case systemCall(String, String, Int32)
        case timeout(String, String)
    }

    final class Worker {
        let log: URL
        let name: String
        let pid: pid_t
        var exit: WorkerExit?
        var ownsChild = true

        init(log: URL, name: String, pid: pid_t) {
            self.log = log
            self.name = name
            self.pid = pid
        }
    }

    enum WorkerExit: Equatable {
        case exit(Int32)
        case signal(Int32)
    }

    func assertReaped(_ worker: Worker, file: StaticString = #filePath, line: UInt = #line) {
        var status = siginfo_t()
        let result = waitid(P_PID, id_t(worker.pid), &status, WEXITED | WNOHANG | WNOWAIT)
        let code = errno
        XCTAssertEqual(result, -1, file: file, line: line)
        XCTAssertEqual(code, ECHILD, file: file, line: line)
    }

    func check(_ code: Int32, _ operation: String, worker: String) throws {
        if code != 0 { throw ProcessFailure.systemCall(worker, operation, code) }
    }

    func cleanUp(_ worker: Worker) {
        do {
            try worker.stop()
        } catch {
            XCTFail("Worker cleanup failed: \(error)\n\(worker.output())")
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
        var workers: [Worker] = []
        defer { workers.forEach(cleanUp) }
        try writers.forEach { writer in
            workers.append(try startWorker(writer, fixture: fixture))
        }
        try await wait("both writers to prepare", workers: workers) {
            try workers.forEach { worker in
                if let exit = try worker.pollExit() {
                    throw ProcessFailure.earlyExit(worker.name, exit, worker.output())
                }
            }
            return writers.allSatisfy { FileManager.default.fileExists(atPath: fixture.file($0 + ".ready").path) }
        }

        if let expected {
            XCTAssertEqual(try Data(contentsOf: fixture.destination), expected)
        } else {
            XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.destination.path))
        }
        try Data().write(to: fixture.file("go"), options: .atomic)

        try await wait("both writers to exit", workers: workers) {
            let finished = try workers.map { try $0.succeeded() }
            return finished.allSatisfy { $0 }
        }
        let outcomes = try writers.map { writer in
            try String(contentsOf: fixture.file(writer + ".result"), encoding: .utf8)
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

        if writer == "delayed" {
            try FileHandle.standardError.write(contentsOf: Data("delayed writer ready\n".utf8))
            try Data(String(getpgrp()).utf8).write(to: fixture.file("delayed.group"))
            try Data().write(to: fixture.file("delayed.ready"), options: .atomic)
            try await Task.sleep(for: .seconds(60))
            XCTFail("The parent should have reaped this delayed worker")
            return
        }
        if writer == "failing" {
            try FileHandle.standardError.write(contentsOf: Data("deliberate writer failure\n".utf8))
            Darwin._exit(17)
        }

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

    func startWorker(_ writer: String, fixture: Fixture) throws -> Worker {
        let log = fixture.file(writer + ".log")
        var actions: posix_spawn_file_actions_t?
        try check(posix_spawn_file_actions_init(&actions), "posix_spawn_file_actions_init", worker: writer)
        defer { posix_spawn_file_actions_destroy(&actions) }
        try check(
            posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, log.path, O_WRONLY | O_CREAT | O_TRUNC, mode_t(0o600)),
            "redirect stdout", worker: writer
        )
        try check(posix_spawn_file_actions_adddup2(&actions, STDOUT_FILENO, STDERR_FILENO), "redirect stderr", worker: writer)
        try check(
            posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0),
            "redirect stdin", worker: writer
        )

        var attributes: posix_spawnattr_t?
        try check(posix_spawnattr_init(&attributes), "posix_spawnattr_init", worker: writer)
        defer { posix_spawnattr_destroy(&attributes) }
        // Keep xcrun and any child it starts in a group owned by this test.
        try check(posix_spawnattr_setpgroup(&attributes, 0), "set worker group", worker: writer)
        let flags = Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT)
        try check(posix_spawnattr_setflags(&attributes, flags), "set spawn flags", worker: writer)

        let executable = "/usr/bin/xcrun"
        let arguments = [
            executable, "xctest", "-XCTest", "LingvaGeneratorTests.G03ProcessTests/testConcurrentCreatorsAndReplacers",
            Bundle(for: G03ProcessTests.self).bundleURL.path
        ]
        var environment = ProcessInfo.processInfo.environment
        environment["LINGVA_G03_PROCESS_FIXTURE"] = fixture.directory.path
        environment["LINGVA_G03_PROCESS_WRITER"] = writer
        var pid: pid_t = 0
        try withCStringVector(arguments) { argv in
            try withCStringVector(environment.map { "\($0.key)=\($0.value)" }) { envp in
                try check(posix_spawn(&pid, executable, &actions, &attributes, argv, envp), "posix_spawn", worker: writer)
            }
        }
        return Worker(log: log, name: writer, pid: pid)
    }

    func wait(
        _ description: String, timeout: Duration = .seconds(30), workers: [Worker] = [],
        until condition: () throws -> Bool
    ) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while try !condition() {
            if clock.now >= deadline {
                let output = workers.map { "\($0.name):\n\($0.output())" }.joined(separator: "\n")
                throw ProcessFailure.timeout(description, output)
            }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    func withCStringVector<Value>(
        _ strings: [String], _ use: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) throws -> Value
    ) throws -> Value {
        var pointers: [UnsafeMutablePointer<CChar>?] = []
        defer { pointers.forEach { free($0) } }
        try strings.forEach { string in
            guard let pointer = strdup(string) else { throw POSIXError(.ENOMEM) }
            pointers.append(pointer)
        }
        pointers.append(nil)
        return try pointers.withUnsafeMutableBufferPointer { try use($0.baseAddress) }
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

private extension G03ProcessTests.ProcessFailure {
    var description: String {
        switch self {
        case .childFailed(let writer, let exit, let log):
            "Writer \(writer) failed with \(exit).\n\(log)"
        case .earlyExit(let writer, let exit, let log):
            "Writer \(writer) ended before publication with \(exit).\n\(log)"
        case .systemCall(let writer, let operation, let code):
            "Writer \(writer): \(operation) failed with POSIX error \(code)."
        case .timeout(let stage, let log):
            "Timed out waiting for \(stage).\n\(log)"
        }
    }
}

private extension G03ProcessTests.Worker {
    func finish(leaderExited: Bool) throws -> G03ProcessTests.WorkerExit {
        // Reap the child even if signaling fails. All waits stay nonblocking.
        let signal = Result { try signalGroup(leaderExited: leaderExited) }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(2))
        while true {
            if let exit = try readExit(keepingChild: false) {
                try signal.get()
                return exit
            }
            if clock.now >= deadline {
                try signal.get()
                throw G03ProcessTests.ProcessFailure.timeout("reaping \(name) after SIGKILL", output())
            }
            Thread.sleep(forTimeInterval: 0.02)
        }
    }

    func output() -> String {
        do {
            let file = try FileHandle(forReadingFrom: log)
            defer { try? file.close() }
            let end = try file.seekToEnd()
            let limit = 8_192
            try file.seek(toOffset: end - min(end, UInt64(limit)))
            return String(decoding: try file.read(upToCount: limit) ?? Data(), as: UTF8.self)
        } catch {
            return "Could not read \(log.lastPathComponent): \(error)"
        }
    }

    func pollExit() throws -> G03ProcessTests.WorkerExit? {
        if let exit { return exit }
        guard try readExit(keepingChild: true) != nil else { return nil }
        // Leave the leader unreaped until after the group signal. Its PID still
        // belongs to this test, even if xcrun has already exited.
        return try finish(leaderExited: true)
    }

    func readExit(keepingChild: Bool) throws -> G03ProcessTests.WorkerExit? {
        guard ownsChild else { throw G03ProcessTests.ProcessFailure.systemCall(name, "waitid", ECHILD) }
        var status = siginfo_t()
        let options = WEXITED | WNOHANG | (keepingChild ? WNOWAIT : 0)
        if waitid(P_PID, id_t(pid), &status, options) != 0 {
            let code = errno
            if code == EINTR { return nil }
            if code == ECHILD { ownsChild = false }
            throw G03ProcessTests.ProcessFailure.systemCall(name, "waitid", code)
        }
        if status.si_pid == 0 { return nil }
        let result: G03ProcessTests.WorkerExit = status.si_code == CLD_EXITED
            ? .exit(status.si_status) : .signal(status.si_status)
        if !keepingChild {
            ownsChild = false
            exit = result
        }
        return result
    }

    func signalGroup(leaderExited: Bool) throws {
        guard ownsChild, pid > 1 else {
            throw G03ProcessTests.ProcessFailure.systemCall(name, "signal unowned worker group", ECHILD)
        }
        if kill(-pid, SIGKILL) != 0 {
            let code = errno
            if code == ESRCH { return }
            // Darwin can return EPERM when the owned group contains only the
            // exited leader. Confirm its exit before accepting that result.
            if code == EPERM {
                if leaderExited { return }
                if try readExit(keepingChild: true) != nil { return }
            }
            throw G03ProcessTests.ProcessFailure.systemCall(name, "kill worker group", code)
        }
    }

    func stop() throws {
        guard ownsChild else { return }
        let leaderExited = try readExit(keepingChild: true) != nil
        _ = try finish(leaderExited: leaderExited)
    }

    func succeeded() throws -> Bool {
        guard let exit = try pollExit() else { return false }
        if exit != .exit(0) {
            throw G03ProcessTests.ProcessFailure.childFailed(name, exit, output())
        }
        return true
    }
}
