import LingvaKit

@main
struct CatalogUsageExample {
    static func main() throws {
        let number = GrammaticalCatalog.CategoryKey.builtIn("number")
        let values: [Grammar.ValueSelection] = [
            .init(localID: "sg", shared: number.builtInValue("singular")),
            .init(localID: "pl", shared: number.builtInValue("plural"))
        ]
        let grammar = try Grammar.withCatalog(
            languageID: "hu-example",
            categories: ["possessed-number": ["sg", "pl"], "possessor-number": ["sg", "pl"]],
            morphemes: [],
            catalog: .builtIn,
            selections: [
                .init(localID: "possessed-number", shared: number, role: "possessed",
                      scope: "possession", values: values),
                .init(localID: "possessor-number", shared: number, role: "possessor",
                      scope: "possession", values: values)
            ]
        )
        let ownerNumber = grammar.catalogUsage?.selections["possessor-number"]

        let form = WordForm(id: "their-dog", features: [
            "possessed-number": .init(value: .specified("sg")),
            "possessor-number": .init(value: .specified("pl"))
        ])
        _ = try WordStructure(grammar: grammar, entries: [.init(id: "dog", senses: [], forms: [form])])
        precondition(ownerNumber?.role == "possessor")
        precondition(form.features["possessed-number"]?.value == .specified("sg"))
        precondition(form.features["possessor-number"]?.value == .specified("pl"))
        print("Hungarian kutyájuk (‘their dog’) describes one dog and multiple owners.")
    }
}
