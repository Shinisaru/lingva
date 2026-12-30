public extension LanguageFamilyHierarchy {
    /// Combines compatible selections, retaining entries in selection order.
    static func reassembling(_ selections: [Self]) throws -> Self {
        let configuration = try LanguageConfiguration(entries: selections.flatMap { $0.configuration.entries })
        let merged = try Self(configuration: configuration, families: mergedFamilies(from: selections),
                              legacyGroups: mergedLegacyGroups(from: selections))
        return selections.contains { $0.configuration.familyHierarchyStorage != nil } ? merged.persisting() : merged
    }
}

private extension LanguageFamilyHierarchy {
    static func mergedFamilies(from selections: [Self]) throws -> [Family] {
        let merged = try selections.enumerated().reduce(into: [String: Family]()) { families, selection in
            try selection.element.families.enumerated().forEach { row in
                let incoming = row.element
                let path = ["selections", String(selection.offset), "families", String(row.offset)]
                if let prior = families[incoming.id] {
                    if prior.name != incoming.name {
                        throw ValidationError(path: path + ["name"], reason: "conflicting name for family `\(incoming.id)`")
                    }
                    if prior.parentIDs != incoming.parentIDs {
                        throw ValidationError(path: path + ["parentIDs"], reason: "conflicting parent list for family `\(incoming.id)`")
                    }
                } else {
                    families[incoming.id] = incoming
                }
            }
        }
        return merged.values.sorted { $0.id < $1.id }
    }

    static func mergedLegacyGroups(from selections: [Self]) throws -> [LegacyGroup] {
        let merged = try selections.enumerated().reduce(into: [String: LegacyGroup]()) { groups, selection in
            try selection.element.legacyGroups.enumerated().forEach { row in
                let incoming = row.element
                if let prior = groups[incoming.familyName] {
                    if prior.familyID != incoming.familyID {
                        let path = ["selections", String(selection.offset), "legacyGroups", String(row.offset), "familyID"]
                        throw ValidationError(path: path, reason: "conflicting family ID for legacy label `\(incoming.familyName)`")
                    }
                } else {
                    groups[incoming.familyName] = incoming
                }
            }
        }
        return merged.values.sorted { $0.familyName < $1.familyName }
    }
}
