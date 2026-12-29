import LingvaKit

@main
struct DerivationsExample {
    static func main() throws {
        let grammar = try Grammar(languageID: "english-derivation-example", categories: ["tense": ["past"]], morphemes: [])
        let write = WordEntry.withParadigm(
            id: "write", senses: [.init(id: "main", gloss: "compose a text")],
            forms: [.init(id: "write"), .init(id: "wrote")],
            cells: [.init(id: "past", values: ["tense": "past"], formIDs: ["wrote"])]
        )
        let writer = WordEntry(id: "writer", senses: [.init(id: "main", gloss: "someone who writes")], forms: [.init(id: "writer")])
        let rewrite = WordEntry(id: "rewrite", senses: [.init(id: "main", gloss: "write again")], forms: [.init(id: "rewrite")])
        let rewriter = WordEntry(id: "rewriter", senses: [.init(id: "main", gloss: "someone who rewrites")], forms: [.init(id: "rewriter")])
        let original = try WordStructure(grammar: grammar, entries: [write, writer, rewrite, rewriter])
        let words = try original.replacingDerivations([
            .init(baseEntryID: "write", derivedEntryID: "writer"),
            .init(baseEntryID: "rewrite", derivedEntryID: "rewriter"),
            .init(baseEntryID: "write", derivedEntryID: "rewrite")
        ])

        let writerBase = try words.directBase(of: "writer")
        let rewriterBase = try words.directBase(of: "rewriter")
        let writeDerivatives = try words.directDerivatives(of: "write")
        let rewriteDerivatives = try words.directDerivatives(of: "rewrite")
        let originalWriteDerivatives = try original.directDerivatives(of: "write")
        precondition(writerBase == write && rewriterBase == rewrite)
        precondition(writeDerivatives == [rewrite, writer] && rewriteDerivatives == [rewriter])
        precondition(writerBase?.formState(for: ["tense": "past"]) == .knownForms(["wrote"]))
        precondition(words.entries == original.entries && original.derivations.isEmpty && originalWriteDerivatives.isEmpty)

        print("WRITE has past form wrote and direct derivatives REWRITE and WRITER.")
        print("REWRITER has direct base REWRITE. REWRITE has direct base WRITE.")
    }
}
