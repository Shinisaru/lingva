# LingvaGenerator implementation roadmap

**Developer handoff plan · 41 work packages · 8 milestones.** The current implementation baseline is `develop` at `9a956b2`. Start future assignments from the integrated revision containing their prerequisites. This plan covers the generator through release acceptance. No coding, worktree setup or commit is authorized by the roadmap.

**Start here.** Review [G00 and the first four assignments](generator-first-handoff.md) with the [Swift contracts](generator-api-plan.md#smallest-shared-interface). The first decision point is approval to implement G00. The [remaining storage detail](generator-planning-decisions.md#package-and-language-boundaries) belongs before K02 and K05. It does not delay the first milestone.

[Requirements](requirements.md#approved-scope-from-the-project-owner) · [Approved decisions](architecture.md#decision-register) · [Calibration](generator-calibration.md) · [LingvaKit audit](generator-capability-audit.md) · [Mechanisms and linguistic checks](generator-mechanism-coverage.md) · [Parallel schedule and task breakdown](generator-delivery-plan.md)

## Delivery milestones

| Milestone | Work packages | What the Product Manager can verify |
| --- | --- | --- |
| 1 · First runnable project | G00–G05 | Reproduce family generation through Swift and the CLI, reopen a compressed draft and regenerate only one source. |
| 2 · World map and targets | T01–T06 | Inspect a complete abstract map, edit contacts and select related, unrelated or historical targets without generating every language. |
| 3 · Calibrated data and core extensions | C01–C04, K01–K05 | Audit the data used by the generator and verify the new linguistic distinctions in public Swift examples, including save and reload. These tracks start alongside milestone 2. |
| 4 · Starting ancestors | A01–A06 | Inspect shared sound systems, words, morphology and syntax. Every applicable meaning has evidence before descent. |
| 5 · Historical evolution | E01–E07 | Reopen a history and trace the effect of inherited changes, new meanings and loans on separate branches. |
| 6 · Completed targets | F01–F04 | Inspect writing, personal names and style choices at the correct historical stages. Work on these features can overlap milestone 5. |
| 7 · Validation and publication | F05–F06 | Review repairs, finalize one dialect and extract a language file containing its accepted dialects. Reopen linked languages together. |
| 8 · Independent acceptance | V01 | Review withheld examples, statistical evidence, performance, compatibility and the complete mechanism inventory. The Product Manager accepts the release. |

Milestone numbers describe deliverables. The Needs column below governs when implementation can start. The [schedule](generator-delivery-plan.md#parallel-schedule) shows one feasible allocation to the four developers. Independent packages can finish in any order. No calendar estimate assumes that packages of different sizes take equal time.

## First useful delivery

An author can generate families and isolates, inspect the result, save an unfinished project and retry one source without changing the others. Swift and the minimal CLI agree. This demonstrates Step 1. Complete world taxonomy still requires Steps 2 and 3. No language file is due until a target has passed final review.

**Before parallel development.** Confirm the detailed public contracts and authorize the first development milestone. The lead then supplies G00 as one small reviewed foundation change. The four worktrees start from that same approved revision. The interfaces belong to the generator package. Keep LingvaKit independently importable. No Swift code has been added by this planning exercise.

| ID | Needs | Owner and deliverable | Acceptance evidence |
| --- | --- | --- | --- |
| G00 | — | Lead. Verify and pin ZIPFoundation for the generator target. Add the package products and test targets, shared request, result, change, error and archive interfaces, injectable dependencies and fixtures. Agree on the concrete seed and input vectors before separate implementations. | Import both libraries independently from a Swift 6 client. Compile a test double for each dependency. Exercise one named source, one unnamed source, an explicit isolate and invalid input. No pretend success in the shipped CLI. |
| G01 | G00 | Developer 1. Own generator project state, identifiers, deterministic random streams, preview, scoped application and inspection. | Same accepted inputs and version reproduce a result despite scheduling changes. Rename without changing identity. Reject foreign and stale decisions. Preserve a disjoint edit. |
| G02 | G00 | Developer 2. Own Step 1 and its calibration tests. Work against fixed random inputs and the shared value types. | Verify Compact, intermediate and Wider settings, default and named sources, explicit counts, multiple unrelated families and isolated languages. Preserve protected items when retrying one source. Compare observed counts to the agreed distribution. |
| G03 | G00 | Developer 3. Own ZIPFoundation compression, bounded decoding, project version checks and replacement using the shared project fixture. | Reopen a draft with zero final files and a pending proposal. Reject duplicates, unsafe names, corrupt data and unsupported versions. Simulate two writers and an interrupted replacement. Under R89 test version mismatches, blocked replay, upgrade preview and refusal, and explicit migration to a separate copy with a fixture converter. Preserve the original. Ship a real migrator with the first incompatible change. |
| G04 | G00 | Developer 4. Own CLI argument handling, library dispatch, result formatting and an external client. Exercise a fixture implementation of the shared contract. | Test successful operations, bad arguments, unknown paths, absent prerequisites and failure to save. Keep linguistic logic in the library. One invocation performs only its requested operation. |
| G05 | G01 G02 G03 G04 | Lead. Wire production dependencies and replay the author workflow with the real executable and a separate Swift package. | Reopen in a fresh process. Reroll one of three sources and compare the other two. Rename, protect, repeat, reopen and inspect. Include explicit one-isolate and no-source cases. Match semantic outputs, diagnostics and the versioned replay vectors. Freeze the shared map fixture for T01 and T02, and the schema 33 compatibility baseline for K01. |

G00 owns the manifest, shared contracts and fixture directory. G01–G04 own separate source groups, test files, examples and build directories. Keep composition, shared documentation indexes and integration changes with the lead. A mock may exercise a boundary in a worktree. Only G05 can certify the assembled result.

## Sequencing rules

The Needs column lists direct prerequisites. Within a group, start independent rows together when file ownership permits. Use the [implementation slices](generator-delivery-plan.md#implementation-slices) to issue smaller, independently reviewable changes within broad packages. The responsible lead supplies the API contract, affected paths, earlier fixture and review controls. Reserve shared configuration records and version routing for one owner per integration round. Never require a developer to copy a concurrent developer's unfinished code to begin work.

For example, after G05 a team can start T01, T02, K01 and C01 together. The calibration and core teams can continue while taxonomy progresses. Do not start a later linguistic feature on an unverified representation. For each mechanism in the studies, demonstrate any limitation using a public client and obtain approval for consequential API, persistence or scope changes. If the existing model passes, preserve it and keep the example as a regression test.

## Map and history

| ID | Needs | Work | Acceptance evidence |
| --- | --- | --- | --- |
| T01 | G05 | Step 2. Expand [branches](roadmap.md#world-taxonomy), variable depths and isolates. Keep extra extinct branches author-selectable and off by default. | Finish a finite map, distinguish isolates from unfinished nodes, preserve identity under relabeling and protect unrelated branches during a retry. |
| T02 | G05 | Step 3 calculations on a supplied tree. Allocate speaker shares, suggest geography, neighbours and subdivisions. | Verify nested totals, invalid overrides and the effects of isolation and population across seeds. Neighbours may be unrelated. No census is required. |
| T03 | T01 T02 | Complete Step 3 and selective regeneration across the actual map. | Generate Steps 1–3 together and separately. Reproduce the simplified German example with geographic groups cutting across ancestry. No target has been chosen yet. Freeze the directed contact interface and example for T04 and T05. |
| T04 | T03 | [Step 4 contacts](roadmap.md#step-4--language-contact). Generate and edit directed opportunities with domains and relative timing. | Permit no contact, a distant donor, asymmetric influence and a pre-split contact. Keep this map independent of actual borrowings. |
| T05 | T03 | Step 5 target and history planner. Test with supplied contacts. Track shared stages, partial donors, one or several targets, including past stages. | Selecting a language with multiple dialects requires a choice. Adding a sibling reuses the established ancestor. A historical change can occur without a split. |
| T06 | T04 T05 | Integrate Steps 1–5 and resolve the ordered historical dependencies used by Steps 6–8. | Require the contact map before selecting actual targets, including an explicit empty contact set. Reopen without dates. Respect split order and source availability. Identify contradictory ordering and circular prerequisites. Only selected branches and necessary donor material receive linguistic work. |

## Release coverage

Under R91 the first complete release must support all studied mechanisms within the approved scope. Incremental deliveries remain useful for integration. Use the [mechanism inventory](generator-mechanism-coverage.md) as the starting checklist. Before assigning an area, reconcile its rows with the study sections and capture the applicability, task, positive example, contrasting control and replay evidence. Track implementation, storage and validation separately. A rare mechanism needs an explicit test even if random trials never select it.

- C02, K01 and A01–A02 own inventory formation, constituent and junction rules, lexical prosody, contextual pronunciation and licensed variation.
- C03–C04, K02–K04 and A03–A06 own expression formation, compounding, affix placement, copying, root and stem changes, prosodic marking, clitic hosts, grammatical categories, all studied clause links, ordering and agreement patterns.
- E01–E07 own historical processes, including local exceptions, reorganizations, contact effects, loss and surviving uses. K05 and F01–F04 own writing, name and social-use mechanisms.
- V01 reconciles the study inventory against the evidence. Unimplemented in-scope mechanisms block release. Existing deferrals such as automatic pitch accent, three-way vowel length generation and non-letter writing systems remain outside this inventory.

R92 applies to a single target. Validate all required distinctions and demonstrate representative uses for that target. Requiring all mechanisms in the product does not require all of them to occur in a single language.

## Calibration and LingvaKit foundations

| ID | Needs | Work | Acceptance evidence |
| --- | --- | --- | --- |
| C01 | G05 | Version the sampling datasets, generator settings, fixture seeds and independent reference checks. | Reproduce the [calibration experiments](generator-calibration.md). Record source, sample, missingness, editorial decisions and attribution for each shipped resource. Keep unsupported patterns explicit. |
| C02 | C01 | Prepare reviewed sound inventory, sequence, stress, tone and pronunciation data. | Compare counts, within-group combinations and cross-group dependencies. Show examples and sample size. Keep absences distinct from missing evidence. |
| C03 | C01 | Build the 1,317-ID catalogue, everyday applicability groups and reviewed semantic links. | Reproduce the [applicability audit](vocabulary-applicability-research.md). Cover overlaps, group exceptions and later additions. No silent merging by English label. |
| C04 | C01 | Prepare morphology, grammatical category and syntax profiles with positive and contrasting examples. | Check attested combinations and actual dependencies across the 34 categories. Record coverage and limitations for each profile. |
| K01 | G05 | Design and implement R58 under the [approved boundary scope](phonotactics-generation.md#approved-boundary-scope). Review API, diagnostics and storage before implementation. | Distinguish word edges and internal junctures. Contrast the same two vowel IDs across a boundary and in a single nucleus, then test a separate diphthong ID. Supplied and discovered parses agree after reload. Preserve prior unrestricted behavior. |
| K02 | G05 | Prepare R66 [compound](morphology-generation.md#package-boundary) model and public checks. Start independently of K01 with core fixtures. | Verify ordered components, nesting, shared bases, inflection and productivity. Reject cycles and malformed links. Preserve single-base derivation and expression uses. |
| K03 | K02 K01 | Verify persistent compound patterns, grouped analyses and contributions at the agreed storage boundary after K01. Round-trip a multi-dialect language with overlapping local IDs. | Reopen nested analyses, compare public queries and malformed paths, verify earlier minimum versions and bytes. Check that regular patterns work on a fresh form. |
| K04 | C04 | Close required morphology, syntax and usage validation gaps found by the [capability audit](generator-capability-audit.md). | Supply one accepted and one rejected public example per required relation, including participant identity and clause scope. Obtain design approval for any new representation and verify reload. |
| K05 | G05 | Establish and verify the agreed storage for author transcription, writing evidence, personal names and usage preferences. Keep pronunciation recommendations in generation state under D96. | Test the agreed standalone behavior with only LingvaKit. Check any project-only choices through the generator after reopen. Specify how unresolved external links work, avoid invented character records, and show that a missing reading cannot claim coverage. |

## Building the starting ancestors

| ID | Needs | Work | Acceptance evidence |
| --- | --- | --- | --- |
| A01 | T06 C02 | Step 6.1. Expose each approved consonant, vowel and diphthong operation separately. | Reproduce the same starting ancestor for two targets. Respect manual edits, separate unseen-pattern controls, size ranges and within-inventory relationships. Skip deferred three-way length. |
| A02 | A01 K01 | Steps 6.2–6.4. Construct legal sequences, stress and tone, then pronunciation rules. | Verify hard rules and preferences, licensed variants and stable recommendations. Replay on words and phrases as they become available. |
| A03 | T06 C03 | Establish writing presence and relative onset before Step 6.5 meaning selection. Leave script conventions to F01. | Reconcile every ID and addition. Test reports about absent animals, clay writing without paper and explicit exclusions. Unresolved cases block affected descent. |
| A04 | A02 A03 C04 K03 K04 | Steps 6.5–6.7. Jointly plan root shapes, productive word formation, category values and marking. | Contrast shared words, derived forms, compounds and phrases. Reproduce each root in a legal form and a productive pattern on new material. Reject impossible combinations with the conflicting constraints. |
| A05 | T06 C04 K04 | Step 6.8 syntax planning on supplied vocabulary and marking. | Compare automatic, guided and detailed choices with locks. Test accepted and failed word orders, clause dependencies, agreement and independent roles. |
| A06 | A04 A05 | Resolve the outstanding expression, grammar, pronunciation and sentence dependencies. | Demonstrate an expression for every required use before descent. Use supplied histories to test saving a partial ancestor and promoting it to a target without rewriting siblings. Preserve IDs for future translation. Declining to propagate a new ancestral entry must leave existing descendants unchanged. Freeze the shared stage, event and change fixtures for E02–E06 and F01–F03. |

A03 decides which situations need coverage. A04 and A05 can produce evidence independently. A06 checks that evidence together. If an expression requires a rule that does not yet exist, keep its dependency visible until the plan supplies one. This avoids requiring a complete vocabulary before any word formation or syntax can be tried.

## Historical and final generation

| ID | Needs | Work | Acceptance evidence |
| --- | --- | --- | --- |
| E01 | T06 C01 | Steps 7.1–7.3. Implement ordered change opportunities, intensity controls, eligibility and trace. | Reproduce provisional R72 scope weights before eligibility. Check independent schedules, active lexeme counts, unused draws and optional dates. No divergence score or duration. |
| E02 | E01 A06 | Step 7.4. Sound changes, individual innovations and regular effects. | Reversing two dependent rules changes the outcome. A later loan escapes an expired rule. Protect earlier and sibling forms. |
| E03 | E01 A06 | Step 7.5. Vocabulary innovation, semantic change, retention and loss. | Follow an inherited sense into two distinct outcomes. Keep active lexemes separate from the number of senses. Preserve prior usage evidence. |
| E04 | E01 A06 | Steps 7.6–7.7. Morphological change and category evolution. | Distinguish a productive change from an isolated survival, including partial case loss. Check every affected form and surviving function. |
| E05 | E01 A06 | Step 7.8. Syntactic change and construction preferences. | Distinguish a new preference from a ban, verify new participant bindings and protect unrelated constructions. |
| E06 | E01 A06 | Step 7.9. Contact, new topics, loan routes and adaptations. | Allow contact without uptake and exposure without borrowing. Test a new topic with both routine changes and loans disabled. Verify a local description. Test the loan route separately. Reject future donor forms, duplicate opportunities and blocked directions. |
| E07 | E02 E03 E04 E05 E06 | Replay all changes in historical order across related and unrelated targets. | Compare adding a later target with generating both together. Apply shared changes once. Test late ancestor completion with inheritance accepted and declined. Supply compatible dates to some events after generation, then a conflicting date. Preserve prior history and protected edits. |
| F01 | K05 A06 | Step 8.1. Reuse A03 onset for transcription, writing transfer, spelling conventions and alignments. | Test unwritten, one written system and parallel systems. Preserve the primary system and distinguish silence, omission and unknown evidence. |
| F02 | K05 A06 | Step 8.2. Name formation, borrowing and conventional counterparts. | Test an unrelated lookalike, a conventional counterpart and multiple forms without assigning names to characters. |
| F03 | K04 K05 A06 | Step 8.3. Style preferences and register restrictions. | Recommend an expression for supplied context, retain alternatives, preserve role distinctions and report missing input. |
| F04 | E07 F01 F02 F03 | Integrate stage-specific writing, names and social use into ordered history. | Adopt a script independently of spoken borrowing. A name acquired pre-split can pass to both daughters. Verify identities and forms at every affected stage. Changing writing onset reopens only affected vocabulary and later dependencies. |
| F05 | F04 | Step 8.4. Validate complete required coverage and representative examples for each required function under R92, prepare repair proposals and pause for author review. | Resume a partial review and reject a stale choice. Even an empty pass requires review. Block ordinary accept/discard shortcuts. Recheck reviewed edits. Require a distinct final approval and zero blocking gaps. |
| F06 | F05 G03 | Step 8.5. Finalize by target and group accepted dialects into one file per language. Resolve supported links across files within the package. | Reopen two dialects in one file and a linked second language. Verify unchanged sibling records, R87 approval and refusal, a failed replacement and a combined R5 export. |
| V01 | F06 | Independent linguistic, statistical, software and author workflow review. | Verify coverage of the full study inventory. Repeat withheld seeds and examples in Swift and the CLI, including an invalid edit, cancellation, save failure, historical completion and reuse by a core-only client. Report scope, limits, performance and unresolved defects to the Product Manager for acceptance. |

E02–E06 operate on a common stage fixture and return scoped changes. E07 applies them in the actual order. F01–F03 can begin on supplied histories once their foundations exist. The final replay in F04 must respect onset, inheritance and contact even though these features appear later in the author workflow.

## Handoff and acceptance

- For each row, provide the reviewed contract, a successful example, an invalid or unresolved control, dependency revision, file ownership and reproduction commands. Include a short explanation for authors and a separately runnable operation where applicable under R84. Verify support for every implemented numbered step and substep. Keep 6.1.6 explicitly deferred.
- Use the [shared review workflow](project-manager-handoff.md#review-and-reporting). Keep one branch and build tree per developer. Verify cleared manifests, run combined tests and get explicit manual authorization for each commit. Reserve independent examples and seed sets before implementing the corresponding feature.
- Replay prior public clients and ordinary standalone files when extending core behavior. Compare persisted evidence, minimum versions, owner diagnostics and output after reopen. Record performance with the same workloads before and after each material change.
- Keep optional LLM support, translation implementation, character or world simulation and a native authoring app out of this plan. Review the future [translation profile](roadmap.md#later-generation-and-translation) before fixing generated meaning and construction links. An agent-led questionnaire remains its own delivery under R11.

## Evidence and readiness

The [requirements map](generator-delivery-plan.md#requirements-map) connects every active generator requirement to deliverables. Run the [roadmap checker](check-generator-roadmap.py) with `python3 -B docs/project/check-generator-roadmap.py` from the workspace to verify dependencies, scheduling, release reachability, requirement assignments and coverage of the planned step paths. This checks planning consistency only.

The first development batch needs a reviewed and integrated G00 revision. Each follow-on batch starts with all its declared dependencies present. Keep the existing [review queue](project-manager-handoff.md#shared-review-queue) for developer submissions. Every acceptance record should identify the revision, supported operations, example inputs, observed outputs, failing controls, replay instructions and remaining limitations.
