# Generator delivery plan for four developers

Use the [roadmap](generator-implementation-roadmap.md) for prerequisites and acceptance, the [first handoff](generator-first-handoff.md) for G00–G05 and the [study inventory](generator-mechanism-coverage.md) for specific linguistic controls. This is a proposed allocation of the 41 packages. A package can require several reviewed changes.

## Parallel schedule

Each row shows work that can start together on one integrated revision. A row is a dependency checkpoint, with no implied duration. The lead can move a ready package forward when its prerequisites are integrated and its paths are free. The first six packages deliberately exercise a small but complete author workflow before introducing grammar.

| Round | Developer 1 | Developer 2 | Developer 3 | Developer 4 | Lead or independent | Result to inspect |
| --- | --- | --- | --- | --- | --- | --- |
| 00 | — | — | — | — | G00 | Shared contracts compile, test inputs are frozen and the ZIP dependency is isolated. |
| 01 | G01 | G02 | G03 | G04 | — | Project state, family generation, storage and CLI pass separately. |
| 02 | — | — | — | — | G05 | The executable and a Swift client reopen the same draft. |
| 03 | T01 | T02 | K01 | C01 | — | Branch and geographic models, boundary checks and data replay. |
| 04 | T03 | K02 | C02 | C03 | — | Complete taxonomy, compound model and sound and meaning data. |
| 05 | T04 | T05 | K03 | C04 | — | Contact and target planning, compound storage and grammar profiles. |
| 06 | T06 | — | K04 | — | — | Integrated targets and independent checks of grammar mechanisms. |
| 07 | A01 | A03 | K05 | E01 | — | Sound inventory, meaning selection, language data storage and change scheduling. |
| 08 | A02 | A05 | — | — | — | Legal words and pronunciation, plus sentence planning with supplied forms. |
| 09 | — | A04 | — | — | — | Generated lexical bases, word formation and grammatical marking. |
| 10 | A06 | — | — | — | — | Every applicable ancestral meaning has a demonstrated use. |
| 11 | E02 | E03 | E04 | E05 | — | Four kinds of historical change, each tested against a shared starting stage. |
| 12 | F01 | E06 | F02 | F03 | — | Writing, contact, names and social use on supplied histories. |
| 13 | — | E07 | — | — | — | One ordered history drives all kinds of change. |
| 14 | F04 | — | — | — | — | Historical onset, names and usage agree with the resulting forms. |
| 15 | — | — | — | F05 | — | Each validation pass can be reviewed, saved and resumed. |
| 16 | — | — | F06 | — | — | Accepted targets load by language and dialect from a compressed package. |
| 17 | — | — | — | — | V01 | Independent acceptance report and Product Manager decision. |

An empty developer cell means no additional whole package is assigned in this example. Do not have a second developer wait inside a task. Use independent slices below if their inputs are already present. The named owner integrates the slices for the package. An independent reviewer must still verify the result.

### Keeping large packages parallel

| Package | Prerequisite already present | Independent slices and ownership | Join |
| --- | --- | --- | --- |
| K04 | C04 profiles and an approved representation | Separate checks for word formation, clause dependencies, and agreement. Each owns a distinct validator and fixture suite. | K04 owner handles shared records, diagnostics and the only configuration routing edit. |
| A02 | A01 inventory, K01 boundary model, supplied syllables and words | Separate generators for syllables, stress and tone, and pronunciation on fixed inputs. | A02 owner verifies that accepted syllables feed prosody and pronunciation in that order. |
| A04 | A02, A03, C04, K03 and K04 with agreed fixture records | Independent root sampling, word formation, category selection and form realization using supplied input records. | A04 owner resolves real dependencies and rejects inconsistent combinations before A06. |
| E07 | Integrated E02–E06 | One replay owner. Other developers can independently prepare timing controls, donor-order controls and late-target regression clients against the stage contract. | Replay the public histories in both target orders and compare actual changes. |
| F05 | F04 and the G01 review contract | Separate checkers for vocabulary and form coverage, sentence evidence and writing or usage. Each emits findings against frozen examples. | Review owner composes findings and proposals, exercises review persistence and refuses automatic loops. |
| F06 | G03 archive interfaces, K05 agreed storage and finalized test fixtures | One publication owner. Independent clients verify extraction, combined family exports and failed-write recovery. | End-to-end publication depends on F05 and a distinct final approval. |

These splits are optional. If a necessary type, example or validator is still being designed, keep that part with one owner. Hold back the independent acceptance sample from the development fixtures.

## Implementation slices

For each ID, execute the listed steps in order unless the preceding table explicitly provides isolated inputs. The owning area identifies the proposed module or data directory. Each assignment also owns its namesake tests and a runnable public example. The exact paths are confirmed against the integrated base before handoff.

### G00–G05 · Foundation

Follow the [first milestone handoff](generator-first-handoff.md). Carry the project state, step registry, validation diagnostics, fixture conventions, archive version checks and CLI operation shape through subsequent milestones. Changes to shared declarations land once before any dependent parallel round. Each newly implemented step must be individually runnable through both interfaces.

### T01–T06 · Structure before content

| Package | Owning area | Implementation order and handoff |
| --- | --- | --- |
| T01 | Generator taxonomy | Define finite rooted trees, isolate and extinct status. Expand bounded branches, then add manual subdivisions and protected edits. Expose membership and parent checks for T03. |
| T02 | Generator geography | Compute exact relative shares from fixed and free weights. Place dialect groups and external neighbours independently of descent. Return proposals for the supplied G05 tree, with diagnostics for impossible totals. |
| T03 | Generator world map | Join T01 and T02 by stable IDs. Support rename, reclassification and scoped regeneration. Freeze a contact interface and two maps for the next round, one with an explicit empty contact set. |
| T04 | Generator contact network | Generate candidate pairs, directions and domains. Apply timing and author overrides. Record opportunities without creating donor forms or borrowing outcomes. |
| T05 | Generator target planning | On the T03 fixtures require explicit selections, identify common stages and retain minimal donor tasks. Handle adding an extinct target later. No automatic standard dialect. |
| T06 | Generator stage planning | Require the completed contact step, resolve historical ordering and produce the target and dependency graph. Save and reopen a project containing no language content. Supply a reusable starting-stage fixture. |

### C01–C04 and K01–K05 · Evidence and model support

| Package | Owning area | Implementation order and handoff |
| --- | --- | --- |
| C01 | Generator reference data tooling | Pin sources and attribution, normalize IDs and provenance, and publish versioned sample manifests. Separate empirical records, trial weights and author preferences. Reserve held-out seeds and examples before tuning. |
| C02 | Inventory and sound datasets | Curate group inventories and their dependencies. Build conditional syllable, stress, tone and pronunciation data. Report denominator, exclusions and unknown combinations. Compare frequencies against the [calibration plan](generator-calibration.md). |
| C03 | Vocabulary datasets | Rebuild the distinct comparison IDs. Curate applicable groups, author additions and exclusions. Record reviewed semantic connections and counterexamples. Publish the evidence needed to select meanings without prescribing a word count. |
| C04 | Grammar datasets | Enumerate all category profiles and studied formation and sentence mechanisms. Attach signed-off examples, negative controls and dependencies. Separate observed prevalence from generator preferences. |
| K01 | LingvaKit phonology | Specify word-position and vowel-boundary rules. Check supplied and discovered parses, then validation errors, persistence and compatibility. Use the same candidate sequence on both sides of the contrast. |
| K02 | Compound analysis | Specify reusable patterns and ordered occurrences. Implement grouping, repeated components, eligibility, meaning contributions and cycle checks across compound and derivation paths. Provide fixtures to K03. |
| K03 | Compound storage | Bind K02 to the selected storage owner. Verify nested compounds and reuse after reload. Test a malformed link in the later dialect with matching local IDs in both dialects. |
| K04 | Grammar validation | Compare the mechanisms in C04 with current public checks. Add the missing validators and storage under approved contracts. Document the precise evidence needed by A04, A05 and F03. |
| K05 | Language and package records | Confirm the storage boundary before changes. Specify transcription, primary system, omissions, name links and usage preferences. Validate cross-file references, decouple names from aliases and exercise extraction with a second language absent. |

K01, K03, K04 and K05 have different rounds to avoid concurrent edits to shared configuration decoding. The existing schema 33 remains the compatibility reference. Choose a new minimum version only for an approved representation that requires it. Project format versions are independent.

### A01–A06 · Ancestral material

| Package | Owning area | Implementation order and handoff |
| --- | --- | --- |
| A01 | Generator inventories | Implement count and selection separately for consonants and vowels, then length, nasality, diphthong counts, endpoints and sets. Exercise each novelty setting, exact edits and rerolls without adding an unwanted independent vowel. |
| A02 | Generator word sounds | Generate valid syllables and longer restrictions. Assign stress and tone. Build contextual pronunciation rules, trace alternatives and verify the recommendation separately from the allowed readings. |
| A03 | Generator meaning plan | Establish writing presence and relative onset for applicable stages. Apply the everyday profile and local overrides. Check equivalent additions, unresolved choices and expression obligations. Return stable meaning IDs and reasons. |
| A04 | Generator word formation | Select root profiles and compatible lexical strategies. Plan category values and morphology together. Build simple, derived and compound entries, then forms and exceptions. Preserve links to pending phrasal or grammatical uses. |
| A05 | Generator sentence plans | On supplied forms, generate phrase and sentence structures, bind roles and controllers, then license alternatives and complex sentences. Validate locked choices against incompatible controls. |
| A06 | Generator ancestor assembly | Resolve A04 and A05 uses, replay word and connected-speech rules, and reconcile every meaning. Permit partial ancestors only when R43 and R64 hold. Supply an immutable stage, proposed change and historical encounter fixture to the evolution and completion teams. |

### E01–E07 · Evolution

| Package | Owning area | Implementation order and handoff |
| --- | --- | --- |
| E01 | Generator chronology | Construct ordered events and optional dates. Sample independent frequency and scope controls. Preserve stable draw IDs and count blocked opportunities separately. Provide schedule and trace contracts. |
| E02 | Sound history | Implement conditioned regular changes and word-specific innovations. Replay inventories, forms and dependent pronunciations. Distinguish an earlier change from a later loan. |
| E03 | Vocabulary history | Separate active entries, senses and forms. Model retention, new local distinctions and meaning shifts. Recheck lost coverage and preserve earlier uses. |
| E04 | Morphology and category history | Implement productivity changes and reanalysis, then gains, splits and losses of values and functions. Check dependent realization, agreement and frozen exceptions. |
| E05 | Syntax history | Change order preferences and licensed constructions independently. Replay participant and clause relations. Flag any surviving meaning that lost its expression. |
| E06 | Contact outcomes | Check eligible donors at encounter time. Separate exposure from borrowing. Apply immediate-source adaptations for words, sounds and productive word-building patterns. Leave name and script consequences available to F04. |
| E07 | Historical replay | Apply E02–E06 changes in actual order. Propagate a later accepted ancestral addition, then repeat with propagation declined. Verify target order, edited dates, donor chronology, protected edits and deterministic replay. |

### F01–F06 and V01 · Completion and acceptance

| Package | Owning area | Implementation order and handoff |
| --- | --- | --- |
| F01 | Generator writing | Reuse A03 onset. Produce author transcription, local systems, primary designation, adoption and spelling evidence. Test intentional omission independently of missing analysis. |
| F02 | Generator names | Build name formation, borrowing, inflection and alternate forms. Bind conventional counterparts across varieties with distinct local identities. Keep character assignments outside the engine. |
| F03 | Generator usage | Build local preferences over licensed forms and constructions. Evaluate caller-supplied context, preserve valid alternatives and explain unresolved choices. |
| F04 | Historical completion | Join the three plans to E07. Revisit affected dependencies on writing onset or contact edits. Demonstrate the same family before a split and the separate target outcomes afterward. |
| F05 | Validation and review | Check all required coverage and representative uses. Generate repair previews, support partial review across reopen and revalidate the accepted subset. Require explicit closure even for a clean pass, then a separate approval to finalize. |
| F06 | Publication | Group finalized dialects by language, preserve earlier accepted sibling records, resolve package links and coordinate shared metadata edits. Validate the staged archive, extract one language and combine several using only accepted data. |
| V01 | Independent acceptance | Freeze the candidate revision. Independent linguistic and software reviewers replay withheld cases, unedited seed sets, failure paths and versioned clients. Report unresolved findings and measurements for Product Manager acceptance. |

## Requirements map

Each row names the principal implementation and verification packages. Cross-cutting requirements apply wherever the feature is used. Retain the [earlier core contracts](requirements.md#approved-scope-from-the-project-owner), especially R3–R5, R11 and R31–R37. R70 was withdrawn. It has no implementation task.

| Requirements | Packages | Evidence to retain |
| --- | --- | --- |
| R38 R40 R41 R45 R88 R90 | G02 G05 T01 T02 T03 T06 | Adjustable map, explicit sources, stable membership, geographical shares, optional extinct branches and repeatable overrides. |
| R39 R84 | G00 G01 G02 G03 G04 G05 V01 | Swift and CLI parity, protected edits, independent seeds, scoped reruns and consistent errors for every operation. |
| R42 R43 R65 | T05 T06 A06 E07 F04 | Explicit selection, shared stages, full ancestral vocabulary and later completion without silent changes. |
| R44 R77 R86 | T04 T06 E01 E06 E07 | Directed exposure, historical availability, local responses, diminishing returns and zero borrowing. |
| R46 R47 R48 R49 R50 R51 R52 R53 R54 R55 R56 R57 | C01 C02 A01 | Source and profile versions, group-level constraints, independent controls, manual edits and sample evidence. |
| R58 R59 R60 | K01 A02 A06 | Supplied and discovered parses, stress and tone, permitted readings and editorial recommendation. |
| R61 R62 R63 R64 R85 | C03 A03 A04 A06 | Catalogue reconciliation, shared meanings, legal roots, historical applicability and an expression for every required use. |
| R66 | C04 K02 K03 K04 A04 E04 | Productive compounds, nested structure, grouping, rejection and transfer to new inputs. |
| R67 | C04 K04 A05 E05 | Syntax control levels, per-construction locks, linked clauses and licensed alternatives. |
| R68 R69 R71 R72 | E01 E07 | Ordered changes, independent frequency and scope controls, dated replay and preserved conflicts. |
| R73 R74 | E02 E07 | Individual innovations, new contrasts and the ordering of regular sound changes. |
| R75 R76 | E01 E03 E07 | Sense changes, surviving uses and rates based on active lexical entries. |
| R78 R79 | K05 A03 F01 F04 | Writing onset, transfer, primary systems and readable transcription for unwritten targets. |
| R80 R81 | K04 K05 F02 F03 F04 | Name counterparts, register, politeness and retained alternatives without character identity. |
| R82 R92 | G01 F05 F06 | Complete required coverage, representative demonstrations, review of every pass and independent final approval. |
| R83 R87 R89 | G00 G01 G03 G05 K03 K05 F06 | Compressed package, upgrade on a copy, one file per language, distinct dialect records and coordinated family changes. |
| R91 | C01 A06 E07 F04 V01 | Reconcile every studied mechanism with generator, storage and validation evidence. Record any unmet row as a release gap. |

## Operations exposed to clients

The list below fixes responsibility for testing the numbered operations. It covers the individual steps and parent operations in the [generation roadmap](roadmap.md#language-generation). Parents compose their children, stop for prerequisites or mandatory review and retain progress. A requested substep cannot silently regenerate surrounding work. Path 6.1.6 is reserved for deferred three-way length. Treat paths as strings. Each owner adds public Swift and CLI examples, a rejected input and a check for unrelated state changes.

| Paths | Packages | Responsibility |
| --- | --- | --- |
| 1 | G02 G05 | Families and isolates |
| 2 | T01 | Branches |
| 3 | T02 T03 | Languages, dialects, population and geography |
| 4 | T04 | Contact opportunities |
| 5 | T05 T06 | Targets and ordered stages |
| 6 | A06 | Shared starting ancestors |
| 6.1 6.1.1 6.1.2 6.1.3 6.1.4 6.1.5 6.1.7 6.1.8 6.1.9 6.1.10 | A01 | Parent inventory operation and nine approved controls |
| 6.2 6.3 6.4 | A02 | Phonotactics, stress and tone, pronunciation |
| 6.5 | A03 A04 A06 | Select meanings, generate roots and verify expressions |
| 6.6 6.7 | A04 | Word formation and categories |
| 6.8 | A05 | Syntax |
| 7 | E07 | Historical replay |
| 7.1 7.2 7.3 | E01 | Chronology, changes and intensity |
| 7.4 | E02 | Sound |
| 7.5 | E03 | Vocabulary |
| 7.6 7.7 | E04 | Morphology and category changes |
| 7.8 | E05 | Syntax changes |
| 7.9 | E06 | Contact outcomes |
| 8 | F04 F05 F06 | Target completion up to the next review or explicit publication request |
| 8.1 | F01 | Writing |
| 8.2 | F02 | Personal names |
| 8.3 | F03 | Register, politeness and social usage |
| 8.4 | F05 | Validation and review |
| 8.5 | G03 F06 | Save drafts or export accepted data. Neither action finalizes a target. |

## Progress and review

Track work against the [main roadmap](generator-implementation-roadmap.md) in [project status](status.md). For each package record the assigned owner and revision, the next incomplete slice, submitted paths and manifest, independent verdict, integration revision and combined evidence. Preserve the existing [review queue](project-manager-handoff.md#shared-review-queue) for submissions. Count a package as delivered only after its integrated acceptance checks pass. The 41 packages differ in effort, so a count of packages is a scope measure.

Escalate a change in approved behavior, an external dependency, a consequential public model or a file format decision before that change. Confirm the [remaining storage location](generator-planning-decisions.md#package-and-language-boundaries) before K02 and K05. Keep technical calibration trials visible in the evidence. Report changes that would affect author choices before adopting them. Use a timing baseline and failure rates from actual integrated builds before making delivery estimates.
