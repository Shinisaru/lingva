# Project Manager handoff

The user is Product Manager and final decision-maker. You are Project Manager and technical lead. Read [status](status.md) first, then [the working agreement](../../AGENTS.md). Use the working tree, including uncommitted project documents. This handoff follows the 2026-12-29 morphology decision on `develop` at `8b668e8`.

## Where to resume

The user wants a Swift language modeling toolkit before generation. The eventual consumer is an English-to-fictional-language translator. Use [R29–R35](requirements.md#approved-scope-from-the-project-owner) for scope, [D22–D27](architecture.md#decision-register) for decisions and the [toolkit roadmap](roadmap.md#modeling-toolkit-roadmap) for the proposed order. The existing supplied-description work is accepted within its stated limits. The full toolkit still awaits acceptance.

**Current assignment.** The Product Manager authorized [batch 0](toolkit-implementation-roadmap.md#0-baseline-and-contracts). Run B01 and B02 independently. Start B03 after both reviews clear. The next product discussion is whether shared grammatical definitions should be optional, starting with [English and Lavukaleve](toolkit-implementation-roadmap.md#1-grammatical-categories). Category work, public API changes and file changes remain open.

## Starting points in the package

- [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift) currently stores category IDs and sets of local value IDs. The [grammar guide](../lingvakit/grammar.md) explains what callers can already validate.
- [WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) groups senses and forms. [WordForm](../../LingvaKit/Models/Grammar/WordForm.swift) permits unrecorded morpheme structure. [WordStructure](../../LingvaKit/Models/Grammar/WordStructure.swift) checks ordering and exceptions. Preserve this work when designing paradigms. D27 does not require renaming public types.
- [Prepared readings](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) currently need overt morpheme occurrences for validation and segment ownership for phonological projection. Decide how an unanalyzed whole form can be used without weakening checks on detailed readings. Keep the existing [English read regression](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift).
- The [M3 concept list](roadmap.md#m3-common-concepts) is separate from the per-language lexicon. Keep the [future translation design](roadmap.md#english-to-lingvakit-translation) available for later planning. Agent-led questionnaire authoring through MCP replaces the cancelled native app.

## Working arrangements

Keep `develop` for integration. Developer 1 owns B01 and the dependent B03 in `.worktrees/developer-1` on `dev/b01`. Developer 2 owns B02 in `.worktrees/developer-2` on `dev/b02`. Each uses its own checkout and build paths. Consult the linguist before model proposals. Each developer sends the independent reviewer the task, branch, revision, changed paths and verification evidence. The reviewer returns findings directly to the developer, who fixes and resubmits until cleared. Review clearance does not authorize a commit.

Keep edits and build outputs inside the project folder. Swift and Xcode builds there are allowed. Every Git commit needs explicit manual approval. Never push or reset. Preserve pending documentation edits. The latest test evidence is in [status](status.md). This handoff changed documentation only.
