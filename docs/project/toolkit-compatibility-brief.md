# B03 · LingvaKit compatibility brief

B01 and B02 cleared independent review at `548b106f729de29960e20385061fa3200fba5662`. This brief records the contracts at that revision and illustrates how an additive category change could preserve them. The Product Manager subsequently approved a built-in, extensible catalog in D28/R36. C01 covers the initial inventory. The Swift API and file format still need approval. The package remains a single Swift 6 library with a macOS 14 minimum and no package dependencies. [Batch 0](toolkit-implementation-roadmap.md#0-baseline-and-contracts) · [Decision register](architecture.md#decision-register) · [Requirements](requirements.md#approved-scope-from-the-project-owner) · [Manifest](../../Package.swift) · [B01 coverage](toolkit-baseline-coverage.md)

## Public entry points and ownership

| Owner | Public operations and scope |
| --- | --- |
| `Language` and `Grammar` | `Language` owns the phonological inventory, forms, phrases and variety relation links. `Grammar(languageID:categories:morphemes:)` supplies the variety’s local categories, value IDs and reusable morphemes. `Grammar.validate(_:)` checks the supplied reading’s IDs, expression links and compatible bundles. |
| `WordStructure` and `WordEntry` | `WordStructure(grammar:entries:patterns:exceptions:)` owns the variety’s entries and rules. Each entry owns its senses and forms. A form’s local part IDs address its stored morpheme evidence. `check(entryID:formID:patternID:)` returns the base outcome, effective outcome and exception IDs. |
| `PreparedGrammaticalReading` | Owns word and morpheme occurrences. A word’s lexical reference resolves through its selected entry. An overt expression addresses a morpheme occurrence on that word. Segment spans use positions in the spoken phrase, and hosts address the reading ID and spoken word position. `WordStructure.validate(_:)` checks lexical links and evidence. `project(_:in:)` also binds the reading to the spoken forms and checks ownership. `Language.trace(analyzedPhrase:)` exposes its realization evidence. |
| `ClauseReading` and `ClauseStructure` | A clause reading owns phrases, clauses, events and participants. Each clause owns its arguments. `ClauseStructure.validate(_:)` checks supplied relations, membership and evidence. `checkAgreement(in:clauseID:)` reports the result, expected values and controller or default. Different clause readings can use the same prepared reading with different analyses. |
| `WritingSystem` and `WritingDescription` | A system owns units and spellings. Writing links specify a system, spelling and optional speech or reading targets. `spellings(matching:in:)`, `links(for:in:)`, `links(toReadingID:)` and `links(toSpokenForms:)` expose authored alternatives. A spelling’s association with a feature passes through the chosen reading. |
| `LanguageDescription` and `LanguageConfiguration` | `LanguageDescription(language:words:clauses:readings:clauseReadings:writing:)` reconciles the supplied structures and reading references for one variety. `LanguageConfiguration(entries:)`, `save(to:)` and `load(from:)` retain full entries, including descriptions and family labels. `families` derives membership from nonempty family names. `Language.load(from:)` validates through the configuration loader and returns the sole language after requiring one entry. Use the configuration API to retain entry metadata. |

[Public grammar guide](../lingvakit/grammar.md) · [Writing guide](../lingvakit/README.md#describe-writing-alongside-speech) · [Configuration](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift)

### Trace one value through the saved description

Follow the invented guide example *sta ma*. Each step uses the owner in the preceding step or the enclosing variety.

1. In variety `example-grammar`, entry `cat` owns sense `cat-animal` and form `exceptional-plural`. The form records `number = plural` with overt realization by `plural-part`. That part points to the grammar’s `plural-affix`, whose licensed bundle includes `number = plural`. The form’s spoken IDs are `["sta"]`.
2. Prepared reading `cats-arrive` selects that entry, form and sense on word occurrence `cats`. Its plural expression points to reading-local `cats-plural`. This occurrence uses the same reusable `plural-affix`, belongs to `cats` and owns span `0..<1` of spoken word 0. Projection returns the occurrence correspondence for the trace. Form-part and reading-occurrence IDs are independent.
3. In `arrival-clause`, `subject-argument` points to word occurrence `cats`. The selected construction yields `.fits`, source `.argument("subject-argument")` and expected `["number": "plural"]`. The predicate’s plural expression is `.zero`. Event role `theme` ties the subject argument to participant `cat-group`.
4. The link `write-cats-arrive` connects `latin/sta-ma` to `cats-arrive` and the ordered spoken forms `["sta", "ma"]`. Retrieving the link takes the caller back to the same plural evidence. The spelling stores neither a number value nor a unique clause interpretation.
5. The v24 file stores `cats-arrive` once under `description.readings`. Clause records refer to it by `readingID`, and writing selects it through `readingIDs` and a link’s `grammaticalReadingID`. Decoding rebuilds the word and clause structures using the entry’s language, indexes the prepared readings locally, resolves both uses, then runs `LanguageDescription` validation. The reopened description retains the selected lexical form, agreement and writing association.

[GrammarConfiguration.swift](../lingvakit/examples/GrammarConfiguration.swift) · [Description reconstruction](../../LingvaKit/Models/Language/Configuration/LanguageDescriptionRecord.swift)

The B03 probe rebuilds that synthetic description for `fixture-a` and `fixture-b`. Both reuse the category ID `number`, value ID `plural`, entry, form, occurrence, reading, clause and spelling IDs. Only `fixture-a` declares `dual`. Both descriptions fit and re-save byte-for-byte at v24. Assigning `dual` to the second entry’s selected form fails for `fixture-b` at `data/1/description/words/entries/0/forms/1/features/number/value`. The current diagnostic ends at the feature value object. The stored scalar is one level deeper. B02 also confirmed that a real form ID belonging to the wrong entry fails at `data/description/readings/0/words/0/lexicalReference/formID`.

## Swift sketch for the first category change

The current initializer remains independently callable, including as a function value. Here `id` and `morphemes` are the variety ID and authored morpheme records. The B03 probe invokes this initializer reference against the baseline.

```swift
let makeGrammar = Grammar.init(languageID:categories:morphemes:)
let grammar = try makeGrammar(id, ["number": ["plural", "dual"]], morphemes)
```

If C01 establishes a need for authored category labels, one possible additive API is a named factory. This sketch uses an explicit public initializer on the proposed declaration struct. The same local category map feeds word and clause validation.

```swift
// Proposed call. These declarations are illustrative.
let grammar = try Grammar.withCategoryDeclarations(
    languageID: id,
    categories: ["number": ["plural", "dual"]],
    morphemes: morphemes,
    declarations: [.init(categoryID: "number", label: "Number")]
)
let numberValues = grammar.categories["number"]
let declaration = grammar.categoryDeclarations.first { $0.categoryID == "number" }
```

Here the declaration adds metadata to a local ID. Reject a duplicate declaration or an ID absent from the local map. The sketch illustrates compatibility for a local declaration. C02 will also need to represent catalog selections, local refinements, and documented extensions under D28/R36. A shared `number` label leaves the range of `plural` variety-specific. The existing roadmap profiles illustrate why. English *we* leaves listener inclusion open without requiring a clusivity assignment. Lavukaleve distinguishes inclusion within both dual and plural number. Where clusivity is required, dual alone leaves the result unresolved and an exclusive assertion on *mel* conflicts. The synthetic probe checks ownership only. [C01 examples and decision](toolkit-implementation-roadmap.md#1-grammatical-categories)

Maintain the exact existing initializer signatures and function reference types, including `Grammar.Morpheme.init`, `PreparedGrammaticalReading.Word.init`, `PhraseProsody.init`, `phrase.validate`, `LanguageConfiguration.Entry.init(language:familyName:)` and `LanguageConfiguration.init(entries:)`. B02 compiled and invoked all six externally. Keep existing exhaustive switches and `Sendable` contracts in the compatibility review. A defaulted extra initializer parameter can still change an initializer reference’s type.

## File sketch and version selection

Shown below is the grammar subtree at `data.description.words.grammar` in a single-variety file. The proposed key would follow the same path under `data[index]` in a collection. The rest of the entry, including forms, readings, and writing, uses the existing record shapes.

```json
{
  "categories": { "number": ["dual", "plural"] },
  "morphemes": []
}
```

```json
{
  "categories": { "number": ["dual", "plural"] },
  "categoryDeclarations": [{ "categoryID": "number", "label": "Number" }],
  "morphemes": []
}
```

The first subtree uses v24. The second illustrates a possible later version if this field is approved for persistence. The excerpt’s empty morpheme lists describe a minimal grammar subtree. They are independent of the guide’s detailed reading.

- **Current writer.** Take the maximum of the language’s phonology, stored form and stored phrase minima. An entry with a description also requires at least 24. Take the maximum entry minimum for the whole file and pass that version into every entry encoder. The writer selects the version from the content on each save and writes sorted JSON atomically. The reader accepts versions 1–24, including v1/v2 migration. An earlier input can re-save in a later writable schema.
- **Observed mixed file.** B02’s guide-derived `phrase-v23.json` needs v23 for connected speech. `grammar-v24.json` needs v24 for its description. `mixed-v24.json` uses v24 for both entries under one header. B02 reproduced identical bytes on re-save and recovered each original single file and minimum by splitting the entries. The v23 fixture was captured from the current guide.
- **Proposed writer.** Keep 24 as the description introduction version and track the reader’s maximum separately. A computed view or in-memory convenience adds no file requirement. If stored declarations need a new version, raise only the entry minima that carry the new field. An absent field reconstructs the existing grammar, and an unchanged v24 description still writes 24. If `fixture-a` gains the new field, a collection with unchanged `fixture-b` writes at the new minimum, while `fixture-b` alone still writes 24. Removing the last new field lets the writer recompute the lower version. An older reader rejects a header beyond its supported range.
- **Validation.** Preserve canonical keys and retain raw duplicate detection, including escaped duplicate keys. Extend strict record validation for a persisted field. Check key presence against the header before optional decoding so a v24 header rejects the new field even when null. Test single and mixed paths, including `data/1/description/words/grammar/categoryDeclarations` for an old header and the scalar `categoryID` for an unknown local target in a supported file. Keep bare `Entry` paired snake-case coding and literal IDs such as `a_b`, `aB` and `007`. Bare coding has no version header or raw JSON key scan. Rebuild through validated domain values and compare construction, decode, inspection and deterministic re-saving.

[Versioned writer and decoder](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift) · [Strict records](../../LingvaKit/Models/Language/Configuration/LanguageDescriptionRecord.swift) · [Duplicate-key scan](../../LingvaKit/Models/Language/Configuration/ConfigurationKeyValidator.swift)

## Evidence and decisions still open

B02’s cleared report indexes the external Swift 6 client, six guides, three valid files and eight malformed controls in Developer 2’s worktree. It records 90 focused and 548 full tests, successful Debug and Release builds, byte-stable round trips and exact diagnostic paths. Keep those frozen inputs, including the old-header null, escaped duplicate and converted-key cases, for later compatibility comparisons. [B02 report](../../.worktrees/developer-2/.build/toolkit-baseline/report.md)

B03 reran 90 focused and 548 full XCTest cases, the Release build and all six guide programs with Apple Swift 6.4.4. The additional Swift 6 client uses only public APIs and the existing guide’s synthetic builders. The replay script, logs and probe inputs are under `.build/b03-checks/` in Developer 1’s worktree.

Before C02, settle the initial inventory in C01 and decide how the public API will expose catalog selections, refinements and documented extensions while preserving local IDs. Before C04, decide which approved information needs storage and how an empty declaration collection or explicit null is treated. Rerun the frozen client, guides and corpus with the approved change, alongside tests for new fields and diagnostics. The sketches above have no observed post-change results.
