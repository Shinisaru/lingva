import Foundation
import LingvaGenerator

@main
struct Lingva {
    static func main() async {
        let dispatcher = CLIDispatcher(
            create: { try GenerationProject(seed: $0, sources: $1) },
            open: { try await GenerationProject.open(from: $0) }
        )
        let response = await CLIApplication(dispatcher: dispatcher).run(Array(CommandLine.arguments.dropFirst()))
        if !response.stdout.isEmpty { FileHandle.standardOutput.write(response.stdout) }
        if !response.stderr.isEmpty { FileHandle.standardError.write(response.stderr) }
        exit(response.status)
    }
}

extension GenerationProject: CLIProject {}
