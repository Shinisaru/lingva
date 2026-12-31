import Foundation
import LingvaGenerator
@testable import lingva
import XCTest

@MainActor
final class G04CommandTests: XCTestCase {
    func testAttachedOptionsPreserveLeadingHyphensAndFlagBoundaries() async throws {
        let project = try RecordingProject()
        let app = application(project, files: ["choices=1.json": #"[{"changeID":"change-1","decision":{"accept":{}}}]"#])
        _ = try object(await app.run(["review", "draft.lingva", "--id=--opaque"]))
        _ = try object(await app.run(["accept", "draft.lingva", "--token=--opaque"]))
        _ = try object(await app.run(["decide", "draft.lingva", "--input=choices=1.json", "--token", "-opaque-token"]))
        let bare = try failure(await app.run(["decide", "draft.lingva", "--token", "--input=choices=1.json"]), status: 2)
        XCTAssertEqual(bare.code, "missingArgument")
        XCTAssertEqual(bare.path, ["token"])
        let empty = try failure(await app.run(["review", "draft.lingva", "--id="]), status: 2)
        XCTAssertEqual(empty.code, "missingArgument")
        XCTAssertEqual(empty.path, ["id"])
        let duplicate = try failure(await app.run(["review", "draft.lingva", "--id=--opaque", "--id", "other"]), status: 2)
        XCTAssertEqual(duplicate.code, "duplicateOption")
        XCTAssertEqual(duplicate.path, ["id"])
        let received = await project.events
        XCTAssertEqual(received, [
            .open(draftPath), .review(try ReviewID(rawValue: "--opaque")),
            .open(draftPath), .accept(try ReviewToken(rawValue: "--opaque")), .save(draftPath),
            .open(draftPath), .decide([try ChangeID(rawValue: "change-1"): .accept], try ReviewToken(rawValue: "-opaque-token")),
            .save(draftPath)
        ])
    }

    func testCreateUsesExactSeedAndOrderedSources() async throws {
        let recorder = try RecordingProject()
        let app = application(recorder, files: ["sources.json": #"[{"name":"Humans"},{"name":"Elves"},{}]"#])
        let result = try object(await app.run(["create", "draft.lingva", "--seed", String(UInt64.max), "--sources", "sources.json"]))
        XCTAssertEqual(result["seed"] as? String, String(UInt64.max))
        let sources = try XCTUnwrap(result["sources"] as? [[String: Any]])
        XCTAssertEqual(sources.first?["variant"] as? String, String(UInt64.max))
        let received = await recorder.events
        XCTAssertEqual(received, [
            .create(.max, try ["Humans", "Elves", nil].map { try SourceSpec(name: $0) }),
            .inspect, .save(draftPath)
        ])

        let automatic = try RecordingProject()
        _ = try object(await application(automatic).run(["create", "draft.lingva", "--seed", "0"]))
        let defaults = await automatic.events
        XCTAssertEqual(defaults, [.create(0, []), .inspect, .save(draftPath)])
    }

    func testEditAndDecideUseTypedValuesAndSave() async throws {
        let recorder = try RecordingProject()
        let source = try SourceID(rawValue: "source-1")
        let root = try LineageID(rawValue: "lineage-1")
        let token = try ReviewToken(rawValue: "token")
        let app = application(recorder, files: [
            "edits.json": """
            [{"addLineage":{"sourceID":"source-1","kind":"isolate","label":"A"}},
             {"renameSource":{"sourceID":"source-1","label":"New"}},
             {"renameLineage":{"lineageID":"lineage-1","label":"B"}},
             {"protectLineage":{"lineageID":"lineage-1","isProtected":false}},
             {"removeLineage":{"lineageID":"lineage-1"}}]
            """,
            "choices.json": """
            [{"changeID":"change-1","decision":{"accept":{}}},
             {"changeID":"change-2","decision":{"reject":{}}},
             {"changeID":"change-3","decision":{"replace":{"edit":{"protectLineage":{"lineageID":"lineage-1","isProtected":true}}}}}]
            """
        ])
        _ = try object(await app.run(["edit", "draft.lingva", "--input", "edits.json"]))
        _ = try object(await app.run(["decide", "draft.lingva", "--input", "choices.json", "--token", token.rawValue]))
        let received = await recorder.events
        XCTAssertEqual(received, [
            .open(draftPath),
            .edit([.addLineage(to: source, kind: .isolate, label: "A"), .renameSource(source, "New"),
                   .renameLineage(root, "B"), .protectLineage(root, false), .removeLineage(root)]),
            .save(draftPath),
            .open(draftPath),
            .decide([
                try ChangeID(rawValue: "change-1"): .accept,
                try ChangeID(rawValue: "change-2"): .reject,
                try ChangeID(rawValue: "change-3"): .replace(.protectLineage(root, true))
            ], token),
            .save(draftPath)
        ])
    }

    func testErrorsAreExclusiveAndNeverRetryOrSaveAfterRejection() async throws {
        let stale = GenerationError("staleReview", category: .prerequisite, operation: "apply", ownerID: "source-1",
                                    path: ["token"], reason: "The token is stale.", action: "Review the new proposal.")
        let project = try RecordingProject(operationError: stale)
        let staleResult = await application(project).run(["apply", "draft.lingva", "--token", "token"])
        XCTAssertEqual(try failure(staleResult, status: 3), stale)
        let staleEvents = await project.events
        XCTAssertEqual(staleEvents, [.open(draftPath), .apply(try ReviewToken(rawValue: "token"))])

        let conflict = GenerationError("fileConflict", category: .conflict, operation: "save", path: [],
                                       reason: "The draft changed on disk.", action: "Reopen the draft.")
        let recorder = try RecordingProject(saveError: conflict)
        let app = application(recorder)
        let run = await app.run(["run", "1", "draft.lingva"])
        let create = await app.run(["create", "draft.lingva", "--seed", "1"])
        XCTAssertEqual(try failure(run, status: 4), conflict)
        XCTAssertEqual(try failure(create, status: 4), conflict)
        let events = await recorder.events
        XCTAssertEqual(events, [
            .open(draftPath), .run(.families(), .current), .save(draftPath),
            .create(1, []), .inspect, .save(draftPath)
        ])

        let missing = GenerationError("missingPrerequisite", category: .prerequisite, operation: "run", path: ["step"],
                                      reason: "A prerequisite is missing.", action: "Run the prerequisite explicitly.")
        let blocked = try RecordingProject(operationError: missing)
        let blockedResult = await application(blocked).run(["run", "1", "draft.lingva"])
        XCTAssertEqual(try failure(blockedResult, status: 3), missing)
        let blockedEvents = await blocked.events
        XCTAssertEqual(blockedEvents, [.open(draftPath), .run(.families(), .current)])

        let broken = try RecordingProject(saveError: CocoaError(.fileWriteUnknown))
        let unknown = await application(broken).run(["discard", "draft.lingva", "--token", "token"])
        XCTAssertEqual(try failure(unknown, status: 1).code, "commandFailed")
    }

    func testInvalidArgumentsAndFilesNeverOpenProject() async throws {
        let project = try RecordingProject()
        let app = application(project, files: [
            "bad-source": #"[{},{"counts":{"exact":{"families":0,"isolates":0}}}]"#,
            "unknown-source": #"[{"label":"A"}]"#,
            "blank-source": #"[{},{"name":" "}]"#,
            "duplicate": #"{"variant":"1","\u0076ariant":"2"}"#,
            "unknown": #"{"extra":true}"#,
            "numeric": #"{"variant":18446744073709551615}"#,
            "negative": #"{"variant":"-1"}"#,
            "overflow": #"{"variant":"18446744073709551616"}"#,
            "zero": #"{"variant":"0"}"#,
            "null": #"{"variant":null}"#,
            "counts": #"{"sourceID":"source-1","counts":{"automatic":{"breadth":101}}}"#,
            "fraction": #"{"sourceID":"source-1","counts":{"exact":{"families":1.0,"isolates":1}}}"#,
            "unowned-counts": #"{"counts":{"automatic":{"breadth":50}}}"#,
            "choice": #"[{"changeID":"c","decision":{"accept":{"value":true}}}]"#,
            "duplicate-choice": #"[{"changeID":"c","decision":{"accept":{}}},{"changeID":"c","decision":{"reject":{}}}]"#,
            "bad-edit-id": #"[{"removeLineage":{"lineageID":"bad id"}}]"#
        ])
        let cases: [([String], String, [String])] = [
            (["bogus"], "unknownCommand", ["command"]),
            (["list", "1"], "unexpectedArgument", []),
            (["run", "1"], "missingArgument", ["project"]),
            (["create", "draft.lingva"], "missingArgument", ["seed"]),
            (["create", "draft.lingva", "--seed", "18446744073709551616"], "invalidValue", ["seed"]),
            (["create", "draft.lingva", "--seed", "+1"], "invalidValue", ["seed"]),
            (["create", "draft.lingva", "--seed", "１"], "invalidValue", ["seed"]),
            (["create", "draft.lingva", "--seed", "1", "--seed", "2"], "duplicateOption", ["seed"]),
            (["create", "draft.lingva", "--seed", "1", "--sources", "bad-source"], "invalidValue", ["1", "counts", "exact"]),
            (["create", "draft.lingva", "--seed", "1", "--sources", "unknown-source"], "unknownKey", ["0", "label"]),
            (["create", "draft.lingva", "--seed", "1", "--sources", "blank-source"], "invalidValue", ["1", "name"]),
            (["run", "1", "draft.lingva", "--input", "missing"], "unreadableInput", ["input"]),
            (["run", "1", "draft.lingva", "--input", "duplicate"], "duplicateKey", ["variant"]),
            (["run", "1", "draft.lingva", "--input", "unknown"], "unknownKey", ["extra"]),
            (["run", "1", "draft.lingva", "--input", "numeric"], "invalidJSON", ["variant"]),
            (["run", "1", "draft.lingva", "--input", "negative"], "invalidValue", ["variant"]),
            (["run", "1", "draft.lingva", "--input", "overflow"], "invalidValue", ["variant"]),
            (["run", "1", "draft.lingva", "--input", "zero"], "invalidValue", ["variant"]),
            (["run", "1", "draft.lingva", "--input", "null"], "nullValue", ["variant"]),
            (["run", "1", "draft.lingva", "--input", "counts"], "invalidValue", ["counts", "automatic", "breadth"]),
            (["run", "1", "draft.lingva", "--input", "fraction"], "invalidInteger", ["counts", "exact", "families"]),
            (["run", "1", "draft.lingva", "--input", "unowned-counts"], "invalidValue", ["sourceID"]),
            (["run", "6.1.1", "draft.lingva", "--input", "missing"], "futureStep", ["step"]),
            (["run", "6.1.10", "draft.lingva"], "futureStep", ["step"]),
            (["run", "6.1.6", "draft.lingva"], "deferredStep", ["step"]),
            (["run", "1.0", "draft.lingva"], "unknownStep", ["step"]),
            (["decide", "draft.lingva", "--token", "token", "--input", "choice"], "unknownKey", ["0", "decision", "accept", "value"]),
            (["decide", "draft.lingva", "--token", "token", "--input", "duplicate-choice"], "duplicateChoice", ["1", "changeID"]),
            (["edit", "draft.lingva", "--input", "bad-edit-id"], "invalidValue", ["0", "removeLineage", "lineageID"]),
            (["accept", "draft.lingva", "--token", "--input"], "missingArgument", ["token"]),
            (["review", "draft.lingva", "--id", "invalid id"], "invalidValue", ["id"])
        ]
        for (args, code, path) in cases {
            let error = try failure(await app.run(args), status: 2)
            XCTAssertEqual(error.operation, args.first, "\(args)")
            XCTAssertEqual(error.code, code, "\(args)")
            XCTAssertEqual(error.path, path, "\(args)")
        }
        let received = await project.events
        XCTAssertEqual(received, [])
    }

    func testReadsRegularFileAndRejectsDirectoryAndOversizePayload() async throws {
        let project = try RecordingProject()
        let app = CLIApplication(dispatcher: CLIDispatcher(create: { await project.create($0, $1) },
                                                           open: { await project.open($0) }))
        let files = FileManager.default
        let scratch = files.temporaryDirectory.appendingPathComponent("G04-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: scratch, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: scratch) }

        let input = scratch.appendingPathComponent("sources.json")
        try Data("[{}]".utf8).write(to: input)
        let link = scratch.appendingPathComponent("link.json")
        try files.createSymbolicLink(at: link, withDestinationURL: input)
        let create = ["create", "draft.lingva", "--seed", "1", "--sources"]
        _ = try object(await app.run(create + [link.path]))
        let directory = await app.run(create + [scratch.path])
        XCTAssertEqual(try failure(directory, status: 2).code, "unreadableInput")

        let handle = try FileHandle(forWritingTo: input)
        try handle.truncate(atOffset: UInt64(GenerationLimits.payloadBytes) + 1)
        try handle.close()
        let oversize = await app.run(create + [input.path])
        XCTAssertEqual(try failure(oversize, status: 2).code, "payloadLimit")
        let received = await project.events
        XCTAssertEqual(received, [.create(1, [try SourceSpec()]), .inspect, .save(draftPath)])
    }

    func testReadOnlyAndClosingCommands() async throws {
        let recorder = try RecordingProject()
        let app = application(recorder)
        let list = await app.run(["list"])
        let steps = try XCTUnwrap(JSONSerialization.jsonObject(with: success(list)) as? [[String: String]])
        XCTAssertEqual(steps, GenerationStep.all.map { [
            "id": $0.id, "inputGuide": $0.inputGuide, "path": $0.path, "title": $0.title
        ] })
        let help = await app.run(["--help"])
        let lines = try JSONDecoder().decode([String].self, from: success(help))
        XCTAssertEqual(lines.count, 10)
        _ = try object(await app.run(["inspect", "draft.lingva"]))
        _ = try object(await app.run(["review", "draft.lingva", "--id", "review"]))
        let token = try ReviewToken(rawValue: "token")
        let accept = await app.run(["accept", "draft.lingva", "--token", token.rawValue])
        let apply = await app.run(["apply", "draft.lingva", "--token", token.rawValue])
        let discard = await app.run(["discard", "draft.lingva", "--token", token.rawValue])
        try [accept, apply, discard].forEach { response in
            XCTAssertEqual(try JSONDecoder().decode(Report.self, from: success(response)),
                           Report(affectedTargets: [], findings: []))
        }
        let received = await recorder.events
        XCTAssertEqual(received, [
            .open(draftPath), .inspect, .open(draftPath), .review(try ReviewID(rawValue: "review")),
            .open(draftPath), .accept(token), .save(draftPath),
            .open(draftPath), .apply(token), .save(draftPath),
            .open(draftPath), .discard(token), .save(draftPath)
        ])
    }

    func testRunUsesLibraryInputAndReportsPendingOnlyAfterSave() async throws {
        let recorder = try RecordingProject()
        let app = application(recorder, files: [
            "again.json": #"{"sourceID":"source-1","counts":{"exact":{"families":0,"isolates":1}},"variant":"18446744073709551615"}"#
        ])
        let result = try object(await app.run(["run", "1", "draft.lingva", "--input", "again.json"]))
        XCTAssertEqual(result["id"] as? String, "review")
        XCTAssertEqual(result["token"] as? String, "token")
        let changes = try XCTUnwrap(result["changes"] as? [[String: Any]])
        let content = try XCTUnwrap(changes.first?["content"] as? [String: [String: String]])
        XCTAssertEqual(content["variant"], ["before": "0", "after": String(UInt64.max), "source": "source-1"])
        _ = try object(await app.run(["run", "1", "draft.lingva"]))
        let received = await recorder.events
        let request = GenerationRequest.families(for: try SourceID(rawValue: "source-1"), counts: .exact(families: 0, isolates: 1))
        XCTAssertEqual(received, [
            .open(draftPath), .run(request, .alternative(.max)), .save(draftPath),
            .open(draftPath), .run(.families(), .current), .save(draftPath)
        ])
    }

    private var draftPath: String { URL(fileURLWithPath: "draft.lingva").path }

    private func application(_ recorder: RecordingProject, files: [String: String] = [:]) -> CLIApplication {
        CLIApplication(dispatcher: CLIDispatcher(create: { await recorder.create($0, $1) },
                                                open: { await recorder.open($0) })) { url in
            guard let text = files[url.lastPathComponent] else { throw CocoaError(.fileReadNoSuchFile) }
            return Data(text.utf8)
        }
    }

    private func failure(_ response: CLIResponse, status: Int32) throws -> GenerationError {
        XCTAssertEqual(response.status, status)
        XCTAssertTrue(response.stdout.isEmpty)
        XCTAssertEqual(response.stderr.filter { $0 == 10 }.count, 1)
        XCTAssertEqual(response.stderr.last, 10)
        let issue = try JSONDecoder().decode(GenerationError.self, from: response.stderr)
        XCTAssertEqual(issue.category.rawValue, Int(status))
        return issue
    }

    private func object(_ response: CLIResponse) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: success(response)) as? [String: Any])
    }

    private func success(_ response: CLIResponse) throws -> Data {
        XCTAssertEqual(response.status, 0)
        XCTAssertTrue(response.stderr.isEmpty)
        XCTAssertEqual(response.stdout.filter { $0 == 10 }.count, 1)
        XCTAssertEqual(response.stdout.last, 10)
        return response.stdout
    }
}
