# Project Manager handoff

The user is Product Manager and final decision-maker. You are Project Manager and technical lead. Read [status](status.md) first, then [the working agreement](../../AGENTS.md). Use the working tree, including uncommitted project documents. The B-tasks use planning baseline `548b106`. The catalog decision follows that baseline.

## Where to resume

The user wants a Swift language modeling toolkit before generation. The eventual consumer is an English-to-fictional-language translator. Use [R29–R37](requirements.md#approved-scope-from-the-project-owner) for scope, [D22–D71](architecture.md#decision-register) for decisions and the [toolkit roadmap](roadmap.md#modeling-toolkit-roadmap) for the proposed order. The Product Manager accepted the [Swift modeling toolkit under R29](toolkit-acceptance.md) on 30 December 2026.

**Where to resume.** I02 and I03 independently cleared `2784d49`. All 33 tasks are complete. The Product Manager accepted the measured 3.3-second reload and requested release advice and next steps. Package versioning and publication remain undecided. Keep the original B01 record intact. Guided authoring and finalization remain separate. Discuss generation and translation with the Product Manager before implementing them.

For future discussions, separate product choices from technical defaults and deferred issues. Show each option’s benefit and downside briefly. Mark the recommended option with ⭐ and give its reason alongside it. Cover all open decisions without a fixed count.

## Starting points in the package

- [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift) stores local categories and optional catalog usage. The [catalog example](../lingvakit/examples/CatalogUsage.swift) demonstrates two independent uses of number. The [grammar guide](../lingvakit/grammar.md) explains what callers can already validate.
- [WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) groups senses, forms and optional [paradigm cells](../lingvakit/examples/ParadigmCells.swift). [WordForm](../../LingvaKit/Models/Grammar/WordForm.swift) permits unrecorded morpheme structure. [WordStructure](../../LingvaKit/Models/Grammar/WordStructure.swift) checks order, order exceptions, [realization rules](../lingvakit/examples/RealizationRules.swift) and [additional and replacement forms](../lingvakit/examples/RealizationExceptions.swift). [Version 26](../lingvakit/saved-morphology.md) saves paradigms, cell selections, realization rules, exceptions and [derivations](../lingvakit/derivations.md). D27 does not require renaming public types.
- [Prepared readings](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) share [saved whole-form coverage](../lingvakit/saved-whole-forms.md) across clauses and writing in version 27. Use that coverage for [pattern and agreement checks](../lingvakit/mixed-agreement.md) and [reading-based spelling](../lingvakit/reading-spelling.md). Detailed projection still needs segmentation. [Schema 28](../lingvakit/saved-constructions.md) saves patterns and selections per interpretation. [Mixed expression uses](../lingvakit/mixed-expressions.md) work with whole words. [Event meanings](../lingvakit/event-meaning.md) also support [mixed readings](../lingvakit/mixed-events.md). [Negation and obligation](../lingvakit/meaning-scope.md) support [mixed readings](../lingvakit/mixed-scope.md). [Usage checks](../lingvakit/register-politeness.md) and [primary speech acts](../lingvakit/speech-acts.md) work independently on both kinds of reading. [Schema 29](../lingvakit/saved-spelling.md) saves spelling conventions, exceptions and alignments. [Dictionary queries](../lingvakit/dictionary-lookup.md) expose [spelling evidence](../lingvakit/dictionary-spelling.md). [Schema 30](../lingvakit/saved-meanings.md) saves expression declarations, uses and event predicate bindings. [Schema 31](../lingvakit/saved-scope-and-acts.md) saves scope and primary acts. The dictionary exposes [expression declarations and uses](../lingvakit/dictionary-expressions.md). [Schema 32](../lingvakit/saved-usage.md) saves usage restrictions, links and example context. [Dictionary queries](../lingvakit/saved-dictionary-usage.md) include saved links automatically. [Schema 33](../lingvakit/saved-families.md) retains attached family hierarchies across splits and reassembly. The [two-variety client](../lingvakit/integrated-saved-usage.md) demonstrates usage revisions under v32. Keep the [English read regression](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift).
- The [M3 concept list](roadmap.md#m3-common-concepts) is separate from the per-language lexicon. Keep the [future translation design](roadmap.md#english-to-lingvakit-translation) available for later planning. Agent-led questionnaire authoring through MCP replaces the cancelled native app.

## Working arrangements

Keep `develop` for integration. Each standalone developer uses `.worktrees/developer-N` and its own build paths. Start new assignment branches from the same approved planning commit. Previous reviewed copies are archived under `.build/schema33-integrated/reviewed-copies/` and `.build/stabilization-integrated/reviewed-copies/`. After integration, verify the committed blobs, preserve developer files and remove stale local assignment branches once their work is safely included in `develop`. Preserve pending files before reusing a worktree. Only split work when each developer can implement and test independently against the starting revision. Assign dependent work to one developer and look for another ready task for the others.

Consult the linguist before model proposals. Keep edits and build outputs inside the project folder. Swift and Xcode builds there are allowed. Every Git commit needs explicit manual approval. Never push or reset. Preserve pending documentation edits. The latest test evidence is in [status](status.md).

## Review and reporting

Keep four standalone developer threads and one shared **[LNG] Independent Reviewer**. The [working agreement](../../AGENTS.md#delegation) records the Product Manager’s authorization. The [project setting](../../.codex/config.toml) enables automatic approval of `send_message_to_thread` in this project. The tool setting cannot restrict destinations. Use it here only for authorized team exchanges.

### Assignment and delivery

1. The lead gives the developer the task, acceptance criteria, worktree, branch, starting revision and the lead and reviewer thread IDs. Include a reference to the Product Manager’s authorization in the originating thread so participants can verify it directly. Include this workflow if the checkout predates it.
2. After implementation and testing, the developer sends the shared reviewer the task, submission number, return thread, absolute worktree, branch, base revision, changed paths, SHA-256 manifest and verification commands. Freeze the submission during review. No readiness message goes to the lead.
3. The reviewer sends findings or clearance directly to the submitting developer. For requested changes, the developer fixes the issues, reruns the checks and submits the next numbered revision with updated evidence. Repeat until cleared. A timeout, an interrupted run or silence never counts as clearance.
4. Once cleared, the developer verifies the reviewed hashes, preserves the files and sends **one completion report** directly to the Project Manager before integration. Include the task, submission number, checkout and base revision, manifest, verification results, verdict and residual risks. Escalate an unresolved blocker separately to the lead. The Product Manager need not relay messages or request a status refresh.
5. The lead verifies the files, runs combined validation, obtains manual approval for each commit and compares the committed blobs with the manifests. No post-commit developer report is required.

### Shared review queue

Only the shared reviewer writes `.build/reviews/queue.md` in the **integration checkout**, even when reviewing a developer worktree. The lead may read it. Keep the queue outside Git and submitted files unchanged. Each row represents one submission in arrival order.

| Task | Developer | Submission | Status | Return thread | Checkout and base | Manifest and digest | Verdict delivery |
| --- | --- | --- | --- | --- | --- | --- | --- |

- Register each request as **Pending** as soon as received, including requests arriving during an active review. Keep earlier rows. Match duplicate requests by task, developer, submission and digest. Require a new submission number for changed content.
- Take the oldest pending submission and mark it **Reviewing**. Verify the manifest and independently check the behavior in isolation. Record **Changes requested** or **Cleared** and the findings or evidence reference. Mark delivery pending until the verdict reaches the correct developer thread, then record its receipt or turn ID.
- A correction enters at the end as a new numbered row. Continue other reviews while the developer works. If blocked, record the reason, notify the developer and continue with the next pending item.
- Before going idle and when resuming, reconcile incoming requests and sent verdicts with the queue. Resume interrupted reviews, reconcile undelivered results and drain all pending rows. If a build cleanup removed the queue, reconstruct outstanding submissions from the reviewer thread and manifests. Confirm ambiguous state with the developer before resuming.
