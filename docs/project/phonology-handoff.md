# LingvaKit phonology handoff

## Start here

Work as the project's Swift engineer. Read the [working agreement](../../AGENTS.md), [project status](status.md), and architecture decisions D2 and D3 in the [decision register](architecture.md#decision-register). Use the existing Lingva workspace so the Product Manager’s uncommitted source moves are visible.

The work is at a design checkpoint. Discuss one type at a time, starting with `Phone`. Wait for the Product Manager to approve the design before changing package code. The Product Manager asked to defer running tests until there are more types to test together. Keep the app out of scope. Follow the project’s Git rules and preserve the current working tree changes.

## Current code

- [Phone.swift](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phone.swift) is the user’s split-out implementation. In the latest working copy, `Phone("pʰ")` stores `symbol = "pʰ"` and computes `id = "[pʰ]"`. Synthesized Codable works with the stored symbol. A prior two-field draft could decode mismatched values, and the current shape removes that duplication. The current edit was reviewed by inspection under the test pause.
- [Phoneme.swift](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phoneme.swift) currently stores only a string ID and compares phonemes by that string, with no inventory context. Replacing the class or changing equality is an open public API decision.
- [Language.swift](../../LingvaKit/Sources/LingvaKit/Models/Language/Language.swift) describes one variety. [LanguageConfiguration](../../LingvaKit/Sources/LingvaKit/LanguageConfiguration.swift) loads and saves one or more language entries. Family names are configuration data. New phonology data should fit that root without requiring it in existing language files.

## Agreed direction and open decisions

- A phone represents a speech sound. A phoneme represents a contrastive category in a language. IPA notation can be shared across inventories. Pronunciation, phonemic labels, and spelling have separate meanings.
- The working inventory design is `Phonology.phonemes: [Phoneme]`. Keep keys unique within the inventory. There is no separate inventory wrapper in the first design. A local key only identifies a phoneme within that inventory.
- The current `Phone` code uses the bracketed transcription as identity and the unbracketed symbol as its stored data. Confirm whether the Product Manager wants to keep this shape before proposing a different identity or a separate display property.
- The working `Phoneme` proposal is a local ID and an optional phonemic display label. Confirm this separately after `Phone`. Defer pronunciation mappings, features, syllables, and rules until their own design steps.
- The Product Manager asked for placeholders for the other domains. The proposed placeholders are `Grammar` and `Lexicon`, with the existing `Orthography` namespace serving that role for spelling. Keep this separate from the `Phone` decision and leave empty placeholders out of saved files.
