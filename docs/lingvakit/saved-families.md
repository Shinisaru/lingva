# Save language family hierarchies

Attach a hierarchy to a configuration to save family IDs, display names, ordered parent links and legacy label associations in the same file as the varieties. A full save includes unused families and associations.

```swift
let configured = try configuration.withFamilyHierarchy(families: [
    .init(id: "root", name: "Common family"),
    .init(id: "east", name: "Eastern group", parentIDs: ["root"]),
    .init(id: "west", name: "Western group", parentIDs: ["root"]),
    .init(id: "coast", name: "Coastal group", parentIDs: ["west", "east"])
], legacyGroups: [
    .init(familyName: "Legacy Coast", familyID: "coast")
])
try configured.save(to: destination)
```

This example assumes `Legacy Coast` is the configuration’s only populated family label. Supply one association for every populated label. Varieties with empty labels stay unassigned. Family names and variety aliases can repeat. The IDs and explicit links determine membership. [Language family hierarchy](family-hierarchy.md)

## Reopen and inspect

```swift
let reopened = try LanguageConfiguration.load(from: destination)
if let hierarchy = reopened.familyHierarchy {
    let parents = hierarchy.family(id: "coast")?.parentIDs
    let members = hierarchy.members(of: "root")
    let renamed = try hierarchy.renamingFamily("root", to: "Revised common family")
    try renamed.configuration.save(to: revisedDestination)
}
```

A rename preserves the family ID, ancestry and membership. The ancestor and member queries count each result once even when two paths reach it. The flat `families` property still groups entries by their legacy labels.

## Save and combine splits

A split of a saved hierarchy includes only the selected entries, their direct label associations and every ancestor path. A single-variety file can carry the full ancestry of that variety. A split containing only unassigned varieties has an empty hierarchy. Typed relations stay with the entry, even when their targets are outside the file.

```swift
if let hierarchy = reopened.familyHierarchy {
    try hierarchy.selectingVarieties(["north"]).configuration.save(to: northFile)
    try hierarchy.selectingVarieties(["south"]).configuration.save(to: southFile)

    let north = try LanguageConfiguration.load(from: northFile)
    let south = try LanguageConfiguration.load(from: southFile)
    if let northern = north.familyHierarchy, let southern = south.familyHierarchy {
        let combined = try LanguageFamilyHierarchy.reassembling([northern, southern])
        try combined.configuration.save(to: combinedFile)
    }
}
```

Reassembly uses the saved definitions and associations from each split. Entries follow the order of the supplied splits. Identical declarations are reused. Conflicting names, ordered parent lists or label associations produce a validation error that identifies the disputed field. Each input remains available after a conflict. [Split and reassemble language families](family-splits.md)

## Configuration versions

Schema 33 stores the optional `familyHierarchy` record once at the top level of the versioned configuration. The existing `data` value carries the entries. Configurations without attached metadata retain their previous minimum schema version and return nil from `familyHierarchy`. The in-memory initializer on a flat configuration still supports inspection and flat saves. Use `withFamilyHierarchy(families:legacyGroups:)` to opt into persistence.

## Run the example

Set `example=SavedFamilies` in the [example build commands](README.md#run-the-examples). The synthetic families include a shared ancestor reached through two paths, an independent root, an unassigned variety and an unused association. The example verifies byte-stable full saves, reopens single-variety splits, reassembles them and checks a conflict after renaming a family. Pass an output path to keep the full file. [SavedFamilies.swift](examples/SavedFamilies.swift)

```sh
.build/guide-examples/SavedFamilies .build/saved-families.json
```
