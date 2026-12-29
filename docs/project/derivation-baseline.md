# M04 derivation baseline

The public APIs at `2173766` distinguish the lexeme WRITE, its past form *wrote*, and the separate lexeme WRITER. The fixture extends the [lexeme and form baseline](lexeme-form-baseline.md) with repeated sense, form and cell IDs, distinct lexical selections and writing links in a saved description. [D27](architecture.md#decision-register) · [M04 roadmap](toolkit-implementation-roadmap.md#2-lexemes-and-word-forms) · [Executable tests](../../Tests/LingvaKitTests/DerivationBaselineTests.swift)

## Entry identity and local references

| Supplied word | Entry | Form | Sense | Cell in the in-memory fixture |
| --- | --- | --- | --- | --- |
| *write* | `write` | `base` | `main`, make written marks | `base` |
| *wrote* | `write` | `past` | `compose`, compose a text | `past` |
| *writer* | `writer` | `base` | `main`, person who writes | `base` |

The IDs, glosses and local grammatical values are fixture data. The two WRITE readings select different senses to exercise lookup. The table gives the selections made by these readings. Both entries reuse `main` and `base`. Inspection identifies the owning entry and addresses the form and cell evidence under that entry. A named check on *wrote* obtains past from the selected form and cell. The form leaves its expression unasserted. A whole-word contribution gives each projected reading complete segment coverage while the stored forms leave their internal structure unrecorded.

| Invalid reference or evidence | Field reported |
| --- | --- |
| Unknown entry | `words/0/lexicalReference/entryID` |
| Absent sense ID or WRITE-only `compose` requested under WRITER | `words/0/lexicalReference/senseID` |
| Absent form ID or WRITE-only `past` requested under WRITER | `words/0/lexicalReference/formID` |
| Absent cell ID or WRITE-only `past` requested under WRITER | `words/0/lexicalReference/cellID` |
| Valid WRITER IDs supplied with the spoken form for *write* | `words/0/lexicalReference/formID`, reporting a conflict with the selected form's phonological forms |

Reused IDs resolve within the named entry. A genuine missing or foreign sense, form, or cell ID produces the same ownership diagnostic for its field. When the IDs all resolve under WRITER, conflicting speech is detected separately.

## Similarity and reopening

The authored spelling for *writer* starts with *write*. In the illustrative spoken forms, the flattened segment IDs of *write* also form a prefix of those of *writer*. `WritingDescription.spellings(matching:in:)` and `links(toSpokenForms:)` retrieve exact matches and their authored associations. Even an authored link from the exact spelling and spoken form for *writer* to a reading leaves entry, form and cell unselected when the word in that reading has no lexical reference.

The eligible copy omits paradigms and explicit cell selections. Saving and reopening the schema 24 description preserves both entries, their senses and forms, explicit lexical references, and the authored writing links to the corresponding speech and readings. Projection still resolves all three readings. The past value on *wrote* survives with unasserted expression and unrecorded morpheme structure. Existing save protection handles descriptions with paradigms or cell selections. [Paradigm save protection](../../Tests/LingvaKitTests/ParadigmSaveProtectionTests.swift)

## Remaining M04 gap

The current records can express inflection through a form's membership in WRITE and can record WRITER as a separate entry. The observed spelling and segment overlap is evidence about the supplied representations. The model leaves any derivational relationship between those entries unspecified. There is no derivational relationship to query or reopen, and the foreign-ID diagnostics above concern lexical references within an entry. Derivational endpoints and self-derivation remain M04 work.
