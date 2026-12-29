# Project Manager handoff

The user is Product Manager and final decision-maker. You are Project Manager and technical lead. Read [status](status.md) first, then [the working agreement](../../AGENTS.md). Use the working tree, including uncommitted project documents. The B-tasks use planning baseline `548b106`. The catalog decision follows that baseline.

## Where to resume

The user wants a Swift language modeling toolkit before generation. The eventual consumer is an English-to-fictional-language translator. Use [R29–R36](requirements.md#approved-scope-from-the-project-owner) for scope, [D22–D32](architecture.md#decision-register) for decisions and the [toolkit roadmap](roadmap.md#modeling-toolkit-roadmap) for the proposed order. The existing supplied-description work is accepted within its stated limits. The full toolkit still awaits acceptance.

**Where to resume.** C03 landed at `b7717a6` and the compatibility tests at `7548d4e`. The Product Manager approved [C04 persistence](catalog-persistence-proposal.md) including named feature rules. See the [four independent assignments](toolkit-implementation-roadmap.md#independent-assignments-during-c04).

## Starting points in the package

- [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift) stores local categories and optional catalog usage. The [catalog example](../lingvakit/examples/CatalogUsage.swift) demonstrates two independent uses of number. The [grammar guide](../lingvakit/grammar.md) explains what callers can already validate.
- [WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) groups senses and forms. [WordForm](../../LingvaKit/Models/Grammar/WordForm.swift) permits unrecorded morpheme structure. [WordStructure](../../LingvaKit/Models/Grammar/WordStructure.swift) checks ordering and exceptions. Preserve this work when designing paradigms. D27 does not require renaming public types.
- [Prepared readings](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) currently need overt morpheme occurrences for validation and segment ownership for phonological projection. Decide how an unanalyzed whole form can be used without weakening checks on detailed readings. Keep the existing [English read regression](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift).
- The [M3 concept list](roadmap.md#m3-common-concepts) is separate from the per-language lexicon. Keep the [future translation design](roadmap.md#english-to-lingvakit-translation) available for later planning. Agent-led questionnaire authoring through MCP replaces the cancelled native app.

## Working arrangements

Keep `develop` for integration. Each standalone developer uses `.worktrees/developer-N` and its own build paths. Developer 1 uses `dev/m01-baseline`, Developer 2 uses `dev/c04-persistence`, Developer 3 uses `dev/catalog-revision-1` and Developer 4 uses `dev/w01-baseline`. Preserve pending files before reusing a worktree. Only split work when each developer can implement and test independently against the starting revision. Assign dependent work to one developer and look for another ready task for the others.

Consult the linguist before model proposals. Developers coordinate review directly. The lead intervenes only when needed. Each developer sends the independent reviewer the task, branch, revision, changed paths and verification evidence. The reviewer returns findings directly to the developer, who fixes and resubmits until cleared. Review clearance does not authorize a commit.

**Automatic developer reports.** The Product Manager asked each developer to message the Project Manager thread directly when implementation is ready, when independent review clears and when the cleared change is committed to `develop`. Identify the task, branch, paths, verification and outstanding issues. Keep review and integration status distinct. After explicit manual authorization, whoever integrates sends the resulting revision to the originating developer if that developer did not perform the integration. The developer then verifies the revision on `develop` against the reviewed files and reports the commit hash and any differences. Do not rely on an idle thread noticing Git changes.

Keep edits and build outputs inside the project folder. Swift and Xcode builds there are allowed. Every Git commit needs explicit manual approval. Never push or reset. Preserve pending documentation edits. The latest test evidence is in [status](status.md).
