# Project Manager handoff

The user is Product Manager and final decision-maker. You are Project Manager and technical lead. Read [status](status.md) first, then [the working agreement](../../AGENTS.md). Use the working tree, including uncommitted project documents. The B-tasks use planning baseline `548b106`. The catalog decision follows that baseline.

## Where to resume

The user wants a Swift language modeling toolkit before generation. The eventual consumer is an English-to-fictional-language translator. Use [R29–R36](requirements.md#approved-scope-from-the-project-owner) for scope, [D22–D30](architecture.md#decision-register) for decisions and the [toolkit roadmap](roadmap.md#modeling-toolkit-roadmap) for the proposed order. The existing supplied-description work is accepted within its stated limits. The full toolkit still awaits acceptance.

**Where to resume.** Batch 0 cleared review. The Product Manager approved the [C01b inventory](catalog-research.md) and [C01a design decisions](toolkit-implementation-roadmap.md#c01a-design-briefs). The [C02 Swift contract and both implementation tasks](catalog-swift-proposal.md#developer-handoff) are approved. Review C02.1 before C02.2 uses its catalog source files for integration tests. C03 covers checks and C04 covers persistence.

## Starting points in the package

- [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift) currently stores category IDs and sets of local value IDs. The [grammar guide](../lingvakit/grammar.md) explains what callers can already validate.
- [WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) groups senses and forms. [WordForm](../../LingvaKit/Models/Grammar/WordForm.swift) permits unrecorded morpheme structure. [WordStructure](../../LingvaKit/Models/Grammar/WordStructure.swift) checks ordering and exceptions. Preserve this work when designing paradigms. D27 does not require renaming public types.
- [Prepared readings](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) currently need overt morpheme occurrences for validation and segment ownership for phonological projection. Decide how an unanalyzed whole form can be used without weakening checks on detailed readings. Keep the existing [English read regression](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift).
- The [M3 concept list](roadmap.md#m3-common-concepts) is separate from the per-language lexicon. Keep the [future translation design](roadmap.md#english-to-lingvakit-translation) available for later planning. Agent-led questionnaire authoring through MCP replaces the cancelled native app.

## Working arrangements

Keep `develop` for integration. Developer 1 owns C02.1 in `.worktrees/developer-1` on `dev/c02-catalog`. Developer 2 owns C02.2 in `.worktrees/developer-2` on `dev/c02-usage`. The two independent C01a drafts are preserved in the integration checkout under `.build/c01a-reviewed/`. Each uses its own checkout and build paths. Consult the linguist before model proposals. Each developer sends the independent reviewer the task, branch, revision, changed paths and verification evidence. The reviewer returns findings directly to the developer, who fixes and resubmits until cleared. Review clearance does not authorize a commit.

Keep edits and build outputs inside the project folder. Swift and Xcode builds there are allowed. Every Git commit needs explicit manual approval. Never push or reset. Preserve pending documentation edits. The latest test evidence is in [status](status.md). This handoff changed documentation only.
