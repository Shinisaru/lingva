extension Grammar {
    static func validateBundles(in morphemes: [Morpheme], categories: [String: Set<String>]) throws {
        try morphemes.enumerated().forEach { index, morpheme in
            try morpheme.licensedBundles.enumerated().forEach { bundleIndex, bundle in
                let path = ["morphemes", String(index), "licensedBundles", String(bundleIndex)]
                try bundle.sorted(by: { $0.key < $1.key }).forEach { category, value in
                    try validateFeature(category, value: value, in: categories, path: path + [category])
                }
            }
        }
    }

    func validateExpressions(in reading: PreparedGrammaticalReading) throws {
        let wordIDs = Dictionary(uniqueKeysWithValues: reading.morphemes.map { ($0.id, $0.grammaticalWordID) })
        let byWord = Dictionary(grouping: reading.morphemes, by: \.grammaticalWordID)
        try reading.words.enumerated().forEach { index, word in
            let path = ["words", String(index), "features"]
            let occurrences = byWord[word.id, default: []].map { ($0.id, $0.morphemeID) }
            let expressed = try expressedValues(word.features, wordID: word.id, occurrenceWordIDs: wordIDs, path: path)
            try validateLicensedExpressions(occurrences, expressed: expressed, features: word.features, path: path,
                                            allowsIncomplete: false)
        }
    }

    func validateExpressions(in form: WordForm, path: [String], allowsIncomplete: Bool = true) throws {
        let occurrences = (form.morphemes ?? []).map { ($0.id, $0.morphemeID) }
        let owners = Dictionary(uniqueKeysWithValues: occurrences.map { ($0.0, form.id) })
        let expressed = try expressedValues(form.features, wordID: form.id, occurrenceWordIDs: owners, path: path)
        try validateLicensedExpressions(occurrences, expressed: expressed, features: form.features, path: path,
                                        allowsIncomplete: allowsIncomplete)
    }
}

private extension Grammar {
    struct AssignmentFrame {
        let addedOptions: Set<Int>
        let retiredOptions: Set<Int>
        var candidates: [Int].Iterator
    }

    struct AssignmentIndex {
        let categoriesByOption: [Set<String>]
        let choiceIDs: [[Int]]
        let lastUse: [Int]
        let optionIDsByCategory: [String: [Int]]
        let retiring: [[Int]]

        init(choices: [Set<Set<String>>]) {
            var categoriesByOption: [Set<String>] = []
            var lastUse: [Int] = []
            var optionIDs: [Set<String>: Int] = [:]
            var optionIDsByCategory: [String: [Int]] = [:]
            choiceIDs = choices.enumerated().map { depth, group in
                group.map { option in
                    if let id = optionIDs[option] {
                        lastUse[id] = depth
                        return id
                    }
                    let id = categoriesByOption.count
                    optionIDs[option] = id
                    categoriesByOption.append(option)
                    lastUse.append(depth)
                    option.forEach { optionIDsByCategory[$0, default: []].append(id) }
                    return id
                }
            }
            self.categoriesByOption = categoriesByOption
            self.lastUse = lastUse
            self.optionIDsByCategory = optionIDsByCategory
            retiring = lastUse.enumerated().reduce(into: [[Int]](repeating: [], count: choices.count)) { retiring, use in
                retiring[use.element].append(use.offset)
            }
        }
    }

    struct BundleCompletion {
        let occurrenceID: String
        let options: Set<Set<String>>
    }

    static func choiceComponents(_ choices: [Set<Set<String>>]) -> [[Set<Set<String>>]] {
        var parents = Array(choices.indices)
        var sizes = Array(repeating: 1, count: choices.count)
        var firstGroupByCategory: [String: Int] = [:]

        func representative(of group: Int) -> Int {
            var index = group
            while parents[index] != index {
                index = parents[index]
            }
            return index
        }

        choices.enumerated().forEach { index, group in
            group.forEach { option in
                option.forEach { category in
                    guard let prior = firstGroupByCategory[category] else {
                        firstGroupByCategory[category] = index
                        return
                    }
                    let current = representative(of: index)
                    let other = representative(of: prior)
                    if current == other { return }
                    let (larger, smaller) = sizes[current] >= sizes[other] ? (current, other) : (other, current)
                    parents[smaller] = larger
                    sizes[larger] += sizes[smaller]
                }
            }
        }

        let groups = Dictionary(grouping: choices.indices) { representative(of: $0) }
        return groups.values.sorted { $0[0] < $1[0] }.map { $0.map { choices[$0] } }
    }

    static func completableOptions(
        _ firstOptions: Set<Set<String>>, choices: [Set<Set<String>>]
    ) -> Set<Set<String>> {
        let index = AssignmentIndex(choices: choices)
        guard let firstChoice = index.choiceIDs.first else { return firstOptions }
        var failed = choices.map { _ in Set<Set<Int>>() }
        var successfulInitialStates: Set<Set<Int>> = []

        func blockedOptions(by categories: Set<String>, after depth: Int, excluding blocked: Set<Int> = []) -> Set<Int> {
            categories.reduce(into: []) { options, category in
                index.optionIDsByCategory[category]?.forEach { id in
                    if index.lastUse[id] > depth && !blocked.contains(id) { options.insert(id) }
                }
            }
        }

        func canComplete(using initial: Set<Int>) -> Bool {
            if failed[0].contains(initial) { return false }
            var blocked = initial
            var stack = [AssignmentFrame(addedOptions: [], retiredOptions: [], candidates: firstChoice.makeIterator())]
            while !stack.isEmpty {
                let depth = stack.count - 1
                guard let candidate = stack[depth].candidates.next() else {
                    failed[depth].insert(blocked)
                    let frame = stack.removeLast()
                    blocked.subtract(frame.addedOptions)
                    blocked.formUnion(frame.retiredOptions)
                    continue
                }
                if blocked.contains(candidate) { continue }
                let next = depth + 1
                if next == choices.count { return true }

                // Memoize the alternatives a prefix rules out, irrespective of which categories blocked them.
                let retired = Set(index.retiring[depth].filter { blocked.contains($0) })
                let added = blockedOptions(by: index.categoriesByOption[candidate], after: depth, excluding: blocked)
                blocked.subtract(retired)
                blocked.formUnion(added)
                if failed[next].contains(blocked) {
                    blocked.subtract(added)
                    blocked.formUnion(retired)
                } else {
                    stack.append(AssignmentFrame(addedOptions: added, retiredOptions: retired, candidates: index.choiceIDs[next].makeIterator()))
                }
            }
            return false
        }

        return firstOptions.filter { option in
            let initial = blockedOptions(by: option, after: -1)
            if successfulInitialStates.contains(initial) { return true }
            guard canComplete(using: initial) else { return false }
            successfulInitialStates.insert(initial)
            return true
        }
    }

    static func completionOptions(
        _ expressed: [String: String], for occurrenceID: String, licensed: [[String: String]],
        features: [String: PreparedGrammaticalReading.Feature], path: [String]
    ) throws -> BundleCompletion? {
        if licensed.contains(expressed) { return nil }
        let compatible = try expressed.sorted(by: { $0.key < $1.key }).reduce(licensed) { candidates, assignment in
            let matches = candidates.filter { $0[assignment.key] == assignment.value }
            if matches.isEmpty {
                let field = licensed.contains { $0[assignment.key] != nil } ? "value" : "realization"
                throw ValidationError(path: path + [assignment.key, field],
                                      reason: "feature combination is incompatible with the licensed bundles for `\(occurrenceID)`")
            }
            return matches
        }
        let candidates = compatible.map { bundle in
            (bundle: bundle, conflict: conflict(in: bundle, features: features, occurrenceID: occurrenceID))
        }
        let viable = candidates.filter { $0.conflict == nil }
        if viable.isEmpty {
            let conflicts = Set(candidates.compactMap(\.conflict))
            let location = conflicts.count == 1 ? conflicts.first ?? [] : []
            throw ValidationError(path: path + location,
                                  reason: "asserted values or expressions are incompatible with the licensed bundles for `\(occurrenceID)`")
        }
        let expressedCategories = Set(expressed.keys)
        let options = Set(viable.map { Set($0.bundle.keys).subtracting(expressedCategories) })
        return BundleCompletion(occurrenceID: occurrenceID, options: options)
    }

    static func conflict(
        in bundle: [String: String], features: [String: PreparedGrammaticalReading.Feature], occurrenceID: String
    ) -> [String]? {
        bundle.sorted(by: { $0.key < $1.key }).lazy.compactMap { category, licensedValue -> [String]? in
            guard let feature = features[category] else { return nil }
            switch feature.value {
            case .inapplicable: return [category, "value"]
            case .unknown: return nil
            case let .specified(value):
                if value != licensedValue { return [category, "value"] }
            }
            switch feature.realization {
            case .morpheme(occurrenceID), .unasserted: return nil
            case .morpheme, .zero: return [category, "realization"]
            }
        }.first
    }

    static func validateCompletions(
        _ pending: [BundleCompletion], features: [String: PreparedGrammaticalReading.Feature], path: [String],
        allowsIncomplete: Bool
    ) throws {
        guard let first = pending.first else { return }
        let missing = viableOptions(for: first, remaining: pending.dropFirst())
        guard let firstOption = missing.first else {
            let ids = pending.map(\.occurrenceID).sorted().map { "`\($0)`" }.joined(separator: ", ")
            throw ValidationError(path: path, reason: "licensed bundles are incompatible across morpheme occurrences \(ids)")
        }
        if allowsIncomplete { return }
        let required = missing.reduce(firstOption) { $0.intersection($1) }
        if let category = required.min() {
            let field: String
            switch features[category]?.value {
            case .specified: field = "realization"
            case .inapplicable, .unknown, nil: field = "value"
            }
            throw ValidationError(path: path + [category, field],
                                  reason: "incomplete bundle for `\(first.occurrenceID)`. Supply and link a value for `\(category)`")
        }
        let alternatives = Set(missing.map { $0.sorted().map { "`\($0)`" }.joined(separator: ", ") }).sorted()
        throw ValidationError(path: path,
                              reason: "incomplete bundle for `\(first.occurrenceID)`. Supply and link " + alternatives.joined(separator: " or "))
    }

    static func validateFeature(
        _ category: String, value: String?, in categories: [String: Set<String>], path: [String]
    ) throws {
        guard let values = categories[category] else {
            throw ValidationError(path: path, reason: "unknown grammatical category `\(category)`")
        }
        if let value, !values.contains(value) {
            throw ValidationError(path: path + ["value"], reason: "unknown value `\(value)` for category `\(category)`")
        }
    }

    /// Each category on a word has one assignment and one expression link. After checking known values,
    /// a joint completion exists exactly when the missing category sets can be chosen disjointly.
    static func viableOptions(for first: BundleCompletion, remaining: ArraySlice<BundleCompletion>) -> Set<Set<String>> {
        var fixed: Set<String> = []
        let optionsByOccurrence = remaining.map(\.options)
        let mandatory = optionsByOccurrence.compactMap { $0.count == 1 ? $0.first : nil }
        if !mandatory.allSatisfy({ categories in
            guard fixed.isDisjoint(with: categories) else { return false }
            fixed.formUnion(categories)
            return true
        }) { return [] }
        let choices = optionsByOccurrence.filter { $0.count > 1 }.map { options in
            options.filter { $0.isDisjoint(with: fixed) }
        }.sorted { $0.count < $1.count }
        let firstOptions = first.options.filter { $0.isDisjoint(with: fixed) }
        let groups = [firstOptions] + choices
        let minimumCounts = groups.compactMap { $0.lazy.map(\.count).min() }
        if minimumCounts.count != groups.count { return [] }
        let available = groups.reduce(into: Set<String>()) { union, group in
            group.forEach { union.formUnion($0) }
        }
        if minimumCounts.reduce(0, +) > available.count { return [] }
        // Separate groups that share no categories. Each component can choose independently once the first bundle is fixed.
        return choiceComponents(choices).reduce(firstOptions) { viable, component in
            viable.isEmpty ? viable : completableOptions(viable, choices: component)
        }
    }

    func expressedValues(
        _ features: [String: PreparedGrammaticalReading.Feature], wordID: String, occurrenceWordIDs: [String: String], path: [String]
    ) throws -> [String: [String: String]] {
        try features.sorted(by: { $0.key < $1.key }).reduce(into: [:]) { result, assignment in
            let (category, feature) = assignment
            let field = path + [category]
            let value: String?
            switch feature.value {
            case let .specified(id): value = id
            case .unknown, .inapplicable: value = nil
            }
            try Self.validateFeature(category, value: value, in: categories, path: field)
            switch feature.realization {
            case let .morpheme(id):
                guard let value else {
                    throw ValidationError(path: field + ["realization"], reason: "overt expression requires a specified value")
                }
                guard let owner = occurrenceWordIDs[id] else {
                    throw ValidationError(path: field + ["realization"], reason: "unknown morpheme occurrence `\(id)`")
                }
                if owner != wordID {
                    throw ValidationError(path: field + ["realization"], reason: "occurrence belongs to another grammatical word")
                }
                result[id, default: [:]][category] = value
            case .zero:
                if value == nil {
                    throw ValidationError(path: field + ["realization"], reason: "zero expression requires a specified value")
                }
            case .unasserted:
                break
            }
        }
    }

    func validateLicensedExpressions(
        _ occurrences: [(id: String, morphemeID: String)], expressed: [String: [String: String]],
        features: [String: PreparedGrammaticalReading.Feature], path: [String], allowsIncomplete: Bool
    ) throws {
        let pending = try occurrences.compactMap { occurrence -> BundleCompletion? in
            guard let morpheme = morphemes[occurrence.morphemeID], !morpheme.licensedBundles.isEmpty else { return nil }
            return try Self.completionOptions(
                expressed[occurrence.id, default: [:]], for: occurrence.id,
                licensed: morpheme.licensedBundles, features: features, path: path
            )
        }
        try Self.validateCompletions(pending, features: features, path: path, allowsIncomplete: allowsIncomplete)
    }
}
