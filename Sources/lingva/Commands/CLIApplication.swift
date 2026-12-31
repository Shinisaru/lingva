import Foundation
import LingvaGenerator

struct CLIApplication: Sendable {
    private let dispatcher: CLIDispatcher
    private let read: @Sendable (URL) throws -> Data

    init(dispatcher: CLIDispatcher, read: @escaping @Sendable (URL) throws -> Data = CLICommand.readFile) {
        self.dispatcher = dispatcher
        self.read = read
    }

    func run(_ arguments: [String]) async -> CLIResponse {
        do {
            switch try CLICommand.parse(arguments, read: read) {
            case .help:
                return try .success(.help)
            case .list:
                return try .success(.catalogue(GenerationStep.all))
            case .create(let url, let seed, let sources):
                let project = try await dispatcher.create(seed, sources)
                return try await saved(.snapshot(await project.inspect()), project: project, to: url)
            case .project(let url, let operation):
                return try await execute(operation, at: url)
            }
        } catch let error as GenerationError {
            return .failure(error)
        } catch {
            return .failure(GenerationError(
                "commandFailed", category: .failure, operation: arguments.first ?? "command",
                reason: error.localizedDescription, action: "Check the project and any input files before retrying."
            ))
        }
    }
}

private extension CLIApplication {
    func execute(_ operation: CLICommand.ProjectOperation, at url: URL) async throws -> CLIResponse {
        let project = try await dispatcher.open(url)
        switch operation {
        case .accept(let token):
            return try await saved(.report(try await project.acceptProposal(token)), project: project, to: url)
        case .apply(let token):
            return try await saved(.report(try await project.apply(token)), project: project, to: url)
        case .decide(let choices, let token):
            return try await saved(.review(try await project.decide(choices, in: token)), project: project, to: url)
        case .discard(let token):
            return try await saved(.report(try await project.discard(token)), project: project, to: url)
        case .edit(let edits):
            return try await saved(.review(try await project.propose(edits: edits)), project: project, to: url)
        case .inspect:
            return try .success(.snapshot(await project.inspect()))
        case .review(let id):
            return try .success(.review(try await project.review(id)))
        case .run(.run(let request, let variation)):
            return try await saved(.review(try await project.run(request, variation: variation)), project: project, to: url)
        case .run(.save):
            throw GenerationError("unsupportedOperation", category: .failure, operation: "run", path: ["step"],
                                  reason: "This operation cannot return a review.",
                                  action: "Use lingva list to see available operations.")
        }
    }

    func saved(_ output: CLIOutput, project: any CLIProject, to url: URL) async throws -> CLIResponse {
        let response = try CLIResponse.success(output)
        try await project.save(to: url)
        return response
    }
}

struct CLIDispatcher: Sendable {
    let create: @Sendable (UInt64, [SourceSpec]) async throws -> any CLIProject
    let open: @Sendable (URL) async throws -> any CLIProject
}

protocol CLIProject: Sendable {
    func acceptProposal(_ token: ReviewToken) async throws -> Report
    func apply(_ token: ReviewToken) async throws -> Report
    func decide(_ choices: [ChangeID: Decision], in token: ReviewToken) async throws -> Review
    func discard(_ token: ReviewToken) async throws -> Report
    func inspect() async -> Snapshot
    func propose(edits: [Edit]) async throws -> Review
    func review(_ id: ReviewID) async throws -> Review
    func run(_ request: GenerationRequest, variation: Variation) async throws -> Review
    func save(to archive: URL) async throws
}
