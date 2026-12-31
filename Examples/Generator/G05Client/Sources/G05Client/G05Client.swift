import Foundation
import LingvaGenerator

/// Exercise the public project API without importing the executable or test support.
@main
struct G05Client {
    static func main() async throws {
        guard CommandLine.arguments.count == 2 else {
            throw ClientError("Supply a new archive path.")
        }
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let project = try GenerationProject(seed: 42, sources: [
            SourceSpec(name: "Humans"), SourceSpec(name: "Elves"), SourceSpec()
        ])
        let first = try await project.run(.families())
        _ = try await project.acceptProposal(first.token)
        let baseline = await project.inspect()
        try check(baseline, ["FIFI", "FFF", "IFF"])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let bytes = try encoder.encode(baseline)
        let id = baseline.sources[1].id
        let retry = try await project.run(.families(for: id), variation: .alternative(1))
        try await project.save(to: url)
        let reopened = try await GenerationProject.open(from: url)
        let pending = try await reopened.review(retry.id)
        guard pending == retry else { throw ClientError("Pending proposal changed on disk.") }
        _ = try await reopened.acceptProposal(pending.token)
        try await reopened.save(to: url)
        let result = try await GenerationProject.open(from: url).inspect()
        try check(result, ["FIFI", "FFI", "IFF"])
        guard result.sources[0] == baseline.sources[0], result.sources[2] == baseline.sources[2],
              result.sources[1].variant == 1, result.sources[1].id == id else {
            throw ClientError("The retry changed an unrelated source or lost the selected variant.")
        }
        // G04Client consumes the original Swift snapshot, before the second source changed.
        try FileHandle.standardOutput.write(contentsOf: bytes + Data([10]))
    }

    private static func check(_ snapshot: Snapshot, _ expected: [String]) throws {
        let observed = snapshot.sources.map {
            $0.lineages.sorted { $0.slot < $1.slot }.map { $0.kind == .family ? "F" : "I" }.joined()
        }
        guard snapshot.pending.isEmpty, observed == expected else {
            throw ClientError("Unexpected results: \(observed)")
        }
    }
}

private struct ClientError: Error {
    let message: String

    init(_ message: String) {
        self.message = message
    }
}
