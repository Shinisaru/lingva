public extension Orthography {
    struct Index {
        public let spellingToPhonemes: [String: MapElement]

        public init(rules: [Orthography.Rule]) {
            var map: [String: MapElement] = [:]
            rules.forEach { rule in
                rule.spellings.forEach { form in
                    var positionMap = map[form.spelling, default: [:]]
                    var phonemeList = positionMap[rule.position, default: []]
                    phonemeList.append(rule.phonemeID)
                    positionMap[rule.position] = phonemeList
                    map[form.spelling] = positionMap
                }
            }
            spellingToPhonemes = map
        }
    }
}

public extension Orthography.Index {
    typealias MapElement = [Orthography.Position: [String]]

    func allSpellings() -> [String] {
        Array(spellingToPhonemes.keys)
    }

    func phonemes(for spelling: String, position: Orthography.Position) -> [String] {
        spellingToPhonemes[spelling]?[position] ?? []
    }
}
