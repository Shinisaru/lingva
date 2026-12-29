# Project Manager handoff

The user is Product Manager and final decision-maker. You are Project Manager and technical lead. Read [status](status.md) first, then [the working agreement](../../AGENTS.md). Use the working tree, including uncommitted project documents. The B-tasks use planning baseline `548b106`. The catalog decision follows that baseline.

## Where to resume

The user wants a Swift language modeling toolkit before generation. The eventual consumer is an English-to-fictional-language translator. Use [R29–R36](requirements.md#approved-scope-from-the-project-owner) for scope, [D22–D47](architecture.md#decision-register) for decisions and the [toolkit roadmap](roadmap.md#modeling-toolkit-roadmap) for the proposed order. The existing supplied-description work is accepted within its stated limits. The full toolkit still awaits acceptance.

**Where to resume.** All [four assignments under D40–D43](toolkit-implementation-roadmap.md#independent-assignments-during-m05) are integrated. The Product Manager approved the [next four assignments](schema27-parallel-handoff.md) under D44–D47 on package baseline `5ef61ce`. Only Developer 1 changes storage. Collect the four cleared submissions and validate them together before requesting integration commit approval. The [status report](status.md) tracks an inherited fractional version issue.

## Starting points in the package

- [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift) stores local categories and optional catalog usage. The [catalog example](../lingvakit/examples/CatalogUsage.swift) demonstrates two independent uses of number. The [grammar guide](../lingvakit/grammar.md) explains what callers can already validate.
- [WordEntry](../../LingvaKit/Models/Grammar/WordEntry.swift) groups senses, forms and optional [paradigm cells](../lingvakit/examples/ParadigmCells.swift). [WordForm](../../LingvaKit/Models/Grammar/WordForm.swift) permits unrecorded morpheme structure. [WordStructure](../../LingvaKit/Models/Grammar/WordStructure.swift) checks order, order exceptions, [realization rules](../lingvakit/examples/RealizationRules.swift) and [additional and replacement forms](../lingvakit/examples/RealizationExceptions.swift). [Version 26](../lingvakit/saved-morphology.md) saves paradigms, cell selections, realization rules, exceptions and [derivations](../lingvakit/derivations.md). D27 does not require renaming public types.
- [Prepared readings](../../LingvaKit/Models/Grammar/PreparedGrammaticalReading.swift) can now use [explicit whole-form coverage](../lingvakit/whole-form-coverage.md). Detailed projection still needs segmentation. The [whole-form clause and writing checks](../lingvakit/whole-form-readings.md), [detailed construction checks](../lingvakit/construction-checks.md) and [direct spelling conventions](../lingvakit/spelling-conventions.md) take separate inputs in memory. Keep the existing [English read regression](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift).
- The [M3 concept list](roadmap.md#m3-common-concepts) is separate from the per-language lexicon. Keep the [future translation design](roadmap.md#english-to-lingvakit-translation) available for later planning. Agent-led questionnaire authoring through MCP replaces the cancelled native app.

## Working arrangements

Keep `develop` for integration. Each standalone developer uses `.worktrees/developer-N` and its own build paths. Developer 1 uses `dev/f03-coverage-storage`, Developer 2 uses `dev/s03-mixed-agreement`, Developer 3 uses `dev/e01-expressions` and Developer 4 uses `dev/w03-reading-links`. The reviewed copies from the preceding assignments are archived under `.build/m05-integrated/reviewed-copies/`. Preserve pending files before reusing a worktree. Only split work when each developer can implement and test independently against the starting revision. Assign dependent work to one developer and look for another ready task for the others.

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
