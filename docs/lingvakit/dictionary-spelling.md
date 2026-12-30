# Inspect saved spelling evidence in the dictionary

The existing entry, spelling and speech lookup calls expose schema 29 spelling evidence on each `DictionarySpellingLink`. Results keep the variety, writing system, spelling and link IDs. The spelling carries its written unit IDs. The link still carries any explicit spoken sequence and selected reading. [Dictionary lookup](dictionary-lookup.md) · [Saved spelling](saved-spelling.md)

```swift
let matches = description.lookupDictionarySpelling("knee", in: "latin")
if let link = matches.first?.links.first {
    let direct = link.alignment(for: .direct)
    let selected = link.alignment(for: .reading(readingID: "reading-knee", grammaticalWordID: "noun"))
    let onset = selected?.groups.first { $0.unitPositions.contains(0) }
    // onset?.target == .silent in the worked example
}
```

## Read link and occurrence evidence

The `alignments` array keeps stored targets and groups in declaration order. Choose `.direct` for the link's explicit spoken sequence. Choose `.reading(readingID:grammaticalWordID:)` for a word in the linked reading. A joint link can retain both alignments, and one reading link can carry different alignments for several words. A segment span's `formIndex` addresses the target's spoken sequence. For a reading target this is the full reading's sequence, including repeated occurrences of the same form ID.

An explicit `.silent` group records silence at its written positions. An omitted unit has no group on that target. The worked *knee* fixture records silence at ⟨k⟩ in the reading while its direct alignment covers only the final ⟨e⟩. The two ⟨e⟩ positions are distinct. A reading can carry alignment evidence even for a word with no lexical reference.

Entry inspection shows links reached through the entry's explicit reading uses. It retains joint direct alignments and narrows reading alignments to the matching occurrences. The full sentence spelling stays attached to its reading. Text and speech lookup show every stored alignment for a matching link. A speech-only link leaves lexical selection absent, even when a separate dictionary form has the same speech.

The Arabic controls retain the active, passive and noun readings of كتب and their vocalized spellings. Positions in a marked spelling use the authored logical unit sequence. Display direction and combining marks leave those indices intact.

## Read the convention declarations

Each link's `conventions` lists the stored declarations in its writing system. Each declaration retains its entry restrictions, feature conditions, and ordered regular alternatives. Its exception list contains only declarations naming the link. Each exception still names its entry and retains its alternative order. For example, the synthetic *catx* spelling carries an exception for CAT. The exception records a restriction on a future check, and the speech-only link still carries no selected sense or reading. Entry inspection follows lexical references, so that exception alone adds no spelling to CAT.

The three uses of *read* remain distinct. The shared pronunciation /rɛd/ finds past and participle, and only the authored past link carries its exception. Lookup reports the declarations without selecting an alternative or deciding whether a context meets a restriction. Use `checkStoredSpellingConvention` or `checkStoredReadingSpellingConvention` for a specific check. [Spelling conventions](spelling-conventions.md) · [Reading spelling](reading-spelling.md)

Run [DictionarySpelling.swift](examples/DictionarySpelling.swift) with the [public example instructions](README.md#run-the-examples). It saves and reopens the fixture and compares lookup by spelling, entry and speech with the stored alignments. Dedicated tests compare lookup with direct scans before and after reload. [Tests](../../Tests/LingvaKitTests/DictionarySpellingTests.swift)
