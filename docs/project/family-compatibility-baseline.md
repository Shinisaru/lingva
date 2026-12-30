# R5 · Flat family compatibility baseline

This note records the current behavior before nested family design. The starting revision is `2173766b552e5f6fe7c8b54dfb13359936180286` with package baseline `72fb313`. R5 allows nested families and keeps each variety's dictionary and rules separate. The current package groups varieties by their nonempty family labels. [R5](requirements.md#approved-scope-from-the-project-owner) · [D6](architecture.md#decision-register) · [Public configuration guide](../lingvakit/README.md#configuration-files)

## What the public API preserves

The synthetic fixtures reuse the same local `number` category, lexical entry, selected form and reading IDs. Both siblings supply the local plural value `pl`. The words and rules remain in each variety's own description. [Regression tests](../../Tests/LingvaKitTests/FamilyCompatibilityBaselineTests.swift)

| Variety | Direct family | Typed language relation | Saved local rule |
| --- | --- | --- | --- |
| `north` | `Sibling Family` | `descendsFrom` to `unloaded-ancestor` | `number-rule` allows `pl` and fits. It also declares `north-only-rule`. |
| `south` | `Sibling Family` | `dialectOf` to `north` | `number-rule` allows `sg` and conflicts with the same supplied `pl` value. |
| `control` | `Control Family` | `descendsFrom` to `north` | Its description has no named feature rules. |

- A collection in the order south, control, north derives family IDs `Control Family` and `Sibling Family`. Only south and north are direct members of the second family. The cross-family relation from control to north leaves both groups unchanged. The external ancestor stays a target ID.
- A collection writes a `languages` array under `data` at version 25. Each split writes one `language` object and derives one direct member under the same label. The siblings' named rules keep their files at version 25. The control's description writes version 24. The saved family label belongs to each entry. Typed links carry `kind` and `targetLanguageID`.
- After reopening the splits, reassembly in the original order reproduces the collection bytes. Reversing the entries changes their serialized order and the order of the siblings within the family. The direct member sets, family IDs, relations, local form IDs and rule outcomes survive both operations.
- A northern grammar rejects a southern reading at its variety ID. A southern reading that selects the northern-only lexical form fails at its form reference. The southern rule map lacks `north-only-rule`. An explicit ad hoc call can pass a rule value that is valid against the southern grammar. The saved rule remains unchanged. Only that call uses the supplied rule.

## Limits of this evidence

The family view uses the same label for `LanguageFamily.id` and `name`, and its members are `Language` values. It exposes direct groups derived from the entries in the current file. The configuration format stores no separate family record or parent family link. A split can represent the retained variety and its label, with the other family members absent from the file. The typed relations are links between variety IDs. The tested links neither resolve ancestor membership nor add forms or rules. [Family type](../../LingvaKit/Models/Language/LanguageFamily.swift) · [Relation type](../../LingvaKit/Models/Language/LanguageRelation.swift) · [Configuration](../../LingvaKit/Models/Language/Configuration/LanguageConfiguration.swift)

Before choosing a nested representation, obtain the following evidence.

- A documented grouping with at least two family levels and a dialect relation, reviewed by the linguistics specialist. Record the expected direct and ancestor memberships independently of the typed variety links.
- Examples that expose family identity across renamed labels, repeated labels and merged or split files. Agree on which identity and memberships an author expects to recover.
- Examples with missing family references and conflicting or cyclic links, together with the intended diagnostic or tolerated state. Keep those decisions separate from the current behavior for external variety targets.
- Compatibility checks for reopening existing flat files and retaining variety-local forms and rule outcomes. Reuse the collection, split and reassembly controls when a future file contract is approved.

## Verification

Apple Swift 6.4.4 passed 34 focused and 678 full XCTest cases. The Release build, all eleven guide programs and the frozen compatibility checks passed. The commands and hashes are under `.build/family-compatibility/` in Developer 2's worktree.

```sh
bash .build/family-compatibility/verify.sh repeat
shasum -a 256 -c .build/family-compatibility/submission1.sha256
```
