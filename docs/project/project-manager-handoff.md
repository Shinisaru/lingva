# Project Manager handoff

The user is Product Manager and final decision-maker. You are Project Manager and technical lead. Read [status](status.md) first, then [the working agreement](../../AGENTS.md). Use the working tree, including uncommitted project documents. The B-tasks use planning baseline `548b106`. The catalog decision follows that baseline.

## Where to resume

The user wants a Swift language modeling toolkit before generation. The eventual consumer is an English-to-fictional-language translator. Use [R29–R36](requirements.md#approved-scope-from-the-project-owner) for scope, [D22–D31](architecture.md#decision-register) for decisions and the [toolkit roadmap](roadmap.md#modeling-toolkit-roadmap) for the proposed order. The existing supplied-description work is accepted within its stated limits. The full toolkit still awaits acceptance.

**Where to resume.** Batch 0 cleared review. The Product Manager approved the [C01b inventory](catalog-research.md) and [C01a design decisions](toolkit-implementation-roadmap.md#c01a-design-briefs). Both [C02 tasks](catalog-swift-proposal.md#developer-handoff) cleared independent review and are integrated. The Product Manager approved [C03 scoped feature checks](feature-checks-proposal.md) for one developer. C04 covers persistence.

## Starting points in the package

- [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift) stores local categories and optional catalog usage. The [catalog example](../lingvakit/examples/CatalogUsage.swift) demonstrates two independent uses of number. The [grammar guide](../lingvakit/grammar.md) explains what callers can already validate.
- [WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) groups senses and forms. [WordForm](../../LingvaKit/Models/Grammar/WordForm.swift) permits unrecorded morpheme structure. [WordStructure](../../LingvaKit/Models/Grammar/WordStructure.swift) checks ordering and exceptions. Preserve this work when designing paradigms. D27 does not require renaming public types.
- [Prepared readings](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) currently need overt morpheme occurrences for validation and segment ownership for phonological projection. Decide how an unanalyzed whole form can be used without weakening checks on detailed readings. Keep the existing [English read regression](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift).
- The [M3 concept list](roadmap.md#m3-common-concepts) is separate from the per-language lexicon. Keep the [future translation design](roadmap.md#english-to-lingvakit-translation) available for later planning. Agent-led questionnaire authoring through MCP replaces the cancelled native app.

## Working arrangements

Keep `develop` for integration. Developer 1 owns C03 in `.worktrees/developer-1` on `dev/c03-feature-checks`. The reviewed C02.1 copies are preserved under `.build/c02-reviewed/developer-1/` in the integration checkout. Developer 2 completed C02.2 in `.worktrees/developer-2` on `dev/c02-usage`. The two independent C01a drafts are preserved in the integration checkout under `.build/c01a-reviewed/`. Preserve the uncommitted C02.2 copies before reusing Developer 2’s worktree. Each developer uses separate build paths. Only split work when each developer can implement and test independently against the starting revision. C02.2 had to wait for C02.1. Assign dependent work to one developer and look for a separate, ready task for the other.

Consult the linguist before model proposals. Developers coordinate review directly. The lead intervenes only when needed. Each developer sends the independent reviewer the task, branch, revision, changed paths and verification evidence. The reviewer returns findings directly to the developer, who fixes and resubmits until cleared. Review clearance does not authorize a commit.

Keep edits and build outputs inside the project folder. Swift and Xcode builds there are allowed. Every Git commit needs explicit manual approval. Never push or reset. Preserve pending documentation edits. The latest test evidence is in [status](status.md).
