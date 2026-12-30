# Split and reassemble language families

Use `LanguageFamilyHierarchy.selectingVarieties` to take a subset of a flat configuration and the family evidence that goes with it. The result is a separate hierarchy that preserves the source’s choice of flat or attached metadata. Its `configuration` carries the selected entries in source order, including their descriptions and typed relations. A relation may still target a variety outside the selection.

```swift
let north = try hierarchy.selectingVarieties(["north"])
let south = try hierarchy.selectingVarieties(["south"])
let combined = try LanguageFamilyHierarchy.reassembling([north, south])
```

A split retains the directly linked family and every ancestor along all parent paths. In a diamond, both parent links survive in their authored order and the shared ancestor appears once. Only the legacy labels used by selected entries carry over. An unassigned variety keeps its entry and stays unassigned. The source retains its unrelated branches and unused associations.

## Reassemble compatible selections

Reassembly appends entries in the order you supply the selections and preserves each selection’s entry order. Family declarations and legacy associations are reused when they agree and appear in stable ID and label order respectively. Shared display names and language aliases leave identity to the existing IDs. Reassembling the same disjoint selections in another order changes entry order while preserving family membership.

A conflicting display name, parent list or label association rejects the combination and identifies the field in the incoming selection. For example, `selections/1/families/2/name` names a conflicting family at its position in that selection’s stable-ID family list. Parent order is part of the declaration. Resolve disagreements explicitly and submit compatible inputs again. Duplicate variety IDs and an empty collection use the existing configuration errors. The input selections remain available after an error.

## Save a selection

Call `selection.configuration.save(to:)` to save a split. If the source has [attached ancestry](saved-families.md), the reopened configuration’s `familyHierarchy` supplies the selection for reassembly. Even a selection of unassigned varieties retains an explicit empty hierarchy. If any selection has attached metadata, the combined configuration also retains the merged hierarchy.

For a flat source with a separately constructed hierarchy, the file carries each entry’s family label. Keep the declarations and label associations to reattach the ancestry after loading.

To reproduce the original flat bytes, reassemble all original entries in their original order. If slices interleave in that order, use smaller selections to place the entries correctly. A partial reassembly contains the supplied entries and their carried family evidence.

The [runnable example](examples/FamilySplits.swift) uses a synthetic diamond and an independent branch. It compares original and reassembled flat bytes and shows an indexed naming conflict. See [language family hierarchy](family-hierarchy.md) for family IDs, direct and inherited membership, and display-name edits.
