import Foundation
import LingvaGenerator

@main
struct G04Client {
    static func main() {
        do {
            try run()
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            exit(1)
        }
    }

    private static func fixture(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else {
            throw ClientError("Missing fixture \(name).")
        }
        return try Data(contentsOf: url)
    }

    private static func requireRejection(_ snapshot: Snapshot, against expectation: FamilyExpectation) throws {
        do {
            _ = try expectation.check(snapshot)
        } catch is ClientError {
            return
        }
        throw ClientError("A negative fixture passed the family comparison.")
    }

    private static func run() throws {
        let sources = try JSONDecoder().decode([SourceSpec].self, from: fixture("sources"))
        let sourceID = try SourceID(rawValue: "fixture-source-2")
        let step = try GenerationStep(path: "1")
        switch try StepOperation(step: step, input: fixture("again")) {
        case .run(let request, let variation):
            guard request == .families(for: sourceID), variation == .alternative(1) else {
                throw ClientError("Unexpected numbered input.")
            }
        case .save:
            throw ClientError("Expected a generation request.")
        }

        let args = Array(CommandLine.arguments.dropFirst())
        let snapshot: Snapshot
        if args.isEmpty {
            snapshot = try FamilyFixture.snapshot(sources)
        } else {
            guard args.count == 2, args[0] == "--snapshot" else {
                throw ClientError("Usage: G04Client [--snapshot FILE]")
            }
            snapshot = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
        }

        let expected = FamilyExpectation(seed: 42, sources: sources, variants: [0, 0, 0], kinds: ["FIFI", "FFF", "IFF"])
        let actual = try expected.check(snapshot)
        if args.isEmpty {
            let swappedKinds = FamilyExpectation(seed: 42, sources: sources, variants: [0, 0, 0], kinds: ["IFFI", "FFF", "IFF"])
            try requireRejection(snapshot, against: swappedKinds)
            try [[2, 1, 3, 4], [1, 2, 3, 7]].forEach { slots in
                try requireRejection(FamilyFixture.snapshot(sources, firstSourceSlots: slots), against: expected)
            }
        }
        print(actual.joined(separator: " / "))
    }
}

struct FamilyExpectation {
    let kinds: [String]
    let seed: UInt64
    let sources: [SourceSpec]
    let variants: [UInt64]

    init(seed: UInt64, sources: [SourceSpec], variants: [UInt64], kinds: [String]) {
        self.kinds = kinds
        self.seed = seed
        self.sources = sources
        self.variants = variants
    }

    func check(_ snapshot: Snapshot) throws -> [String] {
        let returned = snapshot.sources
        if snapshot.seed != seed || returned.map(\.specification) != sources || returned.map(\.variant) != variants {
            throw ClientError("Seed, ordered source specifications or variants differ.")
        }
        let ordinals = sources.indices.map { UInt64($0) + 1 }
        if returned.map(\.creationOrdinal) != ordinals ||
            returned.contains(where: { source in source.lineages.contains(where: { $0.source != source.id }) }) {
            throw ClientError("Source order or lineage ownership differs.")
        }
        let expectedSlots = kinds.map { kindSequence in (0..<kindSequence.count).map { UInt64($0) + 1 } }
        let actualSlots = returned.map { $0.lineages.map(\.slot) }
        if actualSlots != expectedSlots {
            throw ClientError("Sampling slots differ. Expected \(expectedSlots), received \(actualSlots).")
        }
        let actual = returned.map { source in
            source.lineages.map { $0.kind == .family ? "F" : "I" }.joined()
        }
        if actual != kinds {
            throw ClientError("Ordered lineage kinds differ. Expected \(kinds), received \(actual).")
        }
        return actual
    }
}

struct ClientError: Error, LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}

private enum FamilyFixture {
    static func snapshot(_ specifications: [SourceSpec], firstSourceSlots: [UInt64]? = nil) throws -> Snapshot {
        let authored: [[LineageKind]] = [
            [.family, .isolate, .family, .isolate],
            [.family, .family, .family],
            [.isolate, .family, .family]
        ]
        if specifications.count != authored.count {
            throw ClientError("Expected three source specifications.")
        }
        if let firstSourceSlots, firstSourceSlots.count != authored[0].count {
            throw ClientError("Supply one slot per lineage for the first source.")
        }
        let sources = try specifications.enumerated().map { index, specification in
            let ordinal = index + 1
            let id = try SourceID(rawValue: "fixture-source-\(ordinal)")
            let lineages = try authored[index].enumerated().map { position, kind in
                let number = position + 1
                let slot = index == 0 ? firstSourceSlots?[position] ?? UInt64(number) : UInt64(number)
                return try Lineage(
                    hasManualEdits: false, id: LineageID(rawValue: "fixture-lineage-\(ordinal)-\(number)"),
                    isProtected: false, kind: kind, label: "Lineage \(number)", origin: .generated,
                    slot: slot, source: id
                )
            }
            return try SourceSnapshot(creationOrdinal: UInt64(ordinal), id: id, lineages: lineages,
                                      specification: specification, variant: 0)
        }
        return Snapshot(
            pending: [], pins: VersionPins(algorithms: [:], dataDigests: [:], engine: "fixture",
                                         format: 1, profiles: [:], seedEncoding: "fixture"),
            projectID: try ProjectID(rawValue: "fixture-project"), revision: 1, seed: 42, sources: sources,
            stages: [], targets: []
        )
    }
}
