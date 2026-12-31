import Foundation
import LingvaGenerator

@main
struct Lingva {
    static func main() throws {
        switch Array(CommandLine.arguments.dropFirst()) {
        case [], ["help"], ["--help"], ["-h"]:
            print("Usage: lingva list\nList generation operations available in this build.")
        case ["list"]:
            print(String(decoding: try JSONEncoder().encode(GenerationStep.all), as: UTF8.self))
        default:
            let issue = GenerationError(
                "unknownCommand", operation: "command", reason: "Command unavailable.",
                action: "Run lingva --help."
            )
            FileHandle.standardError.write(try JSONEncoder().encode(issue) + Data([10]))
            exit(2)
        }
    }
}
