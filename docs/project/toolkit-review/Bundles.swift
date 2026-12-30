import Foundation
import LingvaKit

@main
struct Bundles {
    static func main() throws {
        let p = Phoneme(id: "a", kind: .vowel(.init(initialQuality: .init(
            height: .open, backness: .front, rounding: .unrounded, tongueRoot: .unmarked
        ))), phonation: .modal, nasality: .oral, quantity: .unmarked)
        let language = Language(id: "toy", name: "Synthetic", phonology: try Phonology(phonemes: ["a": p]))
        try Array([0,4,7,9,11,13,15].filter { $0 <= (Int(CommandLine.arguments.dropFirst().first ?? "15") ?? 15) }).forEach { n in
            let categories = ["a","b","c","d"] + (0..<n).flatMap { ["u\($0)", "v\($0)"] }
            let values = Dictionary(uniqueKeysWithValues: categories.map { ($0, Set(["on"])) })
            let later = Grammar.Morpheme.withLicensedBundles(id: "later", licensedBundles: [["a":"on"],["b":"on"],["c":"on"]])
            let independent = (0..<n).map { i in
                Grammar.Morpheme.withLicensedBundles(id: "extra\(i)", licensedBundles: [["u\(i)":"on"],["v\(i)":"on"]])
            }
            try [false,true].forEach { control in
                let alternatives = control ? [["d":"on"]] : [["a":"on"],["d":"on"]]
                let first = Grammar.Morpheme.withLicensedBundles(id: "first", licensedBundles: alternatives)
                let grammar = try Grammar(languageID: language.id, categories: values, morphemes: [first,later]+independent)
                let identifiers = ["first"] + independent.map(\.id) + ["later", "later", "later"]
                let form = WordForm(id: "form", morphemes: identifiers.enumerated().map {
                    .init(id: "p\($0.offset)", morphemeID: $0.element)
                })
                let constructionStart = DispatchTime.now().uptimeNanoseconds
                let words = try WordStructure(grammar: grammar, entries: [.init(id: "word", senses: [], forms: [form])])
                let construction = DispatchTime.now().uptimeNanoseconds - constructionStart
                let description = try LanguageDescription(language: language, words: words)
                let entry = try LanguageConfiguration.Entry(language: language, description: description)
                let url = URL(fileURLWithPath: "bundles-\(n)-\(control).json")
                try LanguageConfiguration(entries: [entry]).save(to: url)
                let bytes = try Data(contentsOf: url)
                let elapsed = try (0..<3).map { _ in
                    let start = DispatchTime.now().uptimeNanoseconds
                    let reopened = try LanguageConfiguration.load(from: url)
                    let took = DispatchTime.now().uptimeNanoseconds - start
                    precondition(reopened.entries == [entry])
                    return Double(took)/1e6
                }
                print("independent", n, "control", control, "bytes", bytes.count, "construct ms", Double(construction)/1e6, "load median ms", elapsed.sorted()[1], "all", elapsed)
            }
        }
    }
}
