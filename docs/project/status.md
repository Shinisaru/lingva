# Lingva onboarding report and project status

**Phonology batch 5 reviewed, 2026-12-26.** Independent review found no actionable defects. [Review and verification](phonology-v10-review.md) All 142 LingvaKit XCTest cases passed on macOS with Apple Swift 6.4.4. The Fijian form *vudi* reopens with a single medial stop that realizes as [ⁿd]. Synthetic fixtures distinguish initial from sustained nasal airflow and initial from final glottal constriction. Configuration tests exercise every authored location for a timing predicate, including a class rule with no target members, and check schema selection, deterministic saves and error paths. [Model and fixtures](swift-model-proposal.md#consonant-gesture-timing-in-version-10) · [Acceptance tests](../../Tests/LingvaKitTests/GestureTimingTests.swift)

**Swift 6 verified, 2026-12-24.** The workspace-root package uses Swift 6 language mode. All 136 XCTest cases in the refactored suite passed with Apple Swift 6.4.4. A separate Swift 6 client imported LingvaKit and type-checked a `T: Sendable` constraint for `Syllable.Constituent`, `Syllable.Stress`, `MoraAddress`, `LanguageConfigurationError.MoraToneIssue`, `PhonotacticError.Reason`, `AllophonicRule`, and `Phoneme`.

**Phonology batch 4 verified, 2026-12-24.** All 137 LingvaKit XCTest cases passed on macOS. The maximal-onset search now stops at the first qualifying split. On the reviewer’s 128,000-segment cluster, the second result took a median of 3.095 ms in an optimized build. [Review and measurements](phonology-v9-review.md#resolution) The English teaching profile returns both *past.ry* and *pas.try*. Its optional maximal-onset preference selects *pas.try*. An independent enumeration of partitions for 30 short sequences under three profiles checked the full set of legal analyses, duplicate suppression, occurrence order, and preferred analyses. The configuration tests cover a mixed-variety v9 round trip and located errors for missing, unknown, null and out-of-version preferences. [Model and fixtures](swift-model-proposal.md#syllabification-and-preference-in-version-9) · [Enumeration tests](../../LingvaKit/Tests/LingvaKitTests/SyllabificationTests.swift)

**Linguistic check of batches 1–3.** The linguist confirmed the planned Yoruba lexical-tone contrasts, Darai constituent restrictions, Hopi weight and stress cases, and Luganda mora associations. A new synthetic round trip attaches a declared contour category to one of two repeated syllables. Cross-constituent and syllable-contact restrictions remain outside the current model and now have an explicit backlog entry. [Further phonotactic constraints](phonology-roadmap.md#further-phonotactic-constraints)

**Phonology batch 3 verified, 2026-12-24.** All 126 LingvaKit XCTest cases passed on macOS. Three regression tests reproduced the identifier collisions and the altered diagnostic path before the fixes. Under Foundation’s snake-case strategies, form encoding now preserves both literal IDs, mora-count decoding preserves both authored values, and the diagnostic path retains the unknown nucleus ID. The Hopi fixture checks regular primary stress on authored parses and compares two weight criteria on the same closed syllable. The Luganda fixture round-trips H and explicit tonelessness on the two moras of one long vowel. Tests also cover lexical overrides and conflicts, exact allophonic stress conditions, mixed-variety v8 files, earlier schema guards, and realization after assigning stress to a reopened form. [Review findings](phonology-v8-review.md) · [Swift model and fixtures](swift-model-proposal.md#weight-stress-and-mora-tone-in-version-8)

**Package review fixes verified, 2026-12-24.** All 106 LingvaKit XCTest cases passed on macOS, up from 95 at the reviewed revision `e03ddea`. The loader locates conflicting v1 fields and duplicate language or inventory IDs. In-memory form errors identify the offending occurrence. Isolated realization and elsewhere coverage now use the variety’s licensed syllable patterns. All six accepted findings have regression coverage. [Review findings and verification](lingvakit-package-review.md)

**Current delivery target.** The Product Manager cancelled the native macOS app and selected agent-led configuration authoring through a predefined questionnaire over MCP. Users answer questions and correct invalid answers in the conversation. Manual JSON edits are exceptional. [Decision D7](architecture.md#decision-register)

**MCP readiness.** LingvaKit supplies programmatic model construction, versioned configuration loading, atomic saves, stable IDs and field paths for validation failures. The project still needs questionnaire definitions, an MCP adapter and an end-to-end agent session that creates, corrects and reopens a language. Package test results below cover the framework. [Authoring integration backlog](roadmap.md#agent-authoring-through-mcp)

**Phonotactics verified.** On 2026-12-24 all 95 LingvaKit XCTest cases passed, including six new phonotactics cases. The WALS-based Darai fixture accepts /bwak/ and rejects synthetic /bpak/ at onset position 1. Tests cover a second profile that licenses /bp/, inventory-reference precedence, consonantal nuclei, exact field paths for invalid forms and declarations, and deterministic version 7 round trips. [File format](swift-model-proposal.md#phonotactic-validation-in-version-7) · [Acceptance tests](../../LingvaKit/Tests/LingvaKitTests/SyllablePatternTests.swift)

**Lexical tone verified.** On 2026-12-24 the full LingvaKit suite passed all 89 XCTest cases, including seven lexical-tone tests. The Yoruba fixture round-trips /bí/, /bī/ and /bì/ with the same /b/ and /i/ inventory IDs. Configuration tests verify version 6 embedded forms, validation paths, isolated inventories within a collection, and migration from versions 1–5. [File format](swift-model-proposal.md#lexical-tone-in-version-6) · [Acceptance tests](../../LingvaKit/Tests/LingvaKitTests/LexicalToneTests.swift)

## Historical onboarding milestones

**2026-12-16 · Native Mac shell built and package macros removed.** The Product Manager approved replacing the legacy app from scratch, retaining package sources, and dropping the custom macro exports and SwiftSyntax dependency.

- Replaced the active iOS project with a SwiftUI macOS app and shared Xcode scheme. The unsigned Debug build succeeded with `xcodebuild -project Lingva.xcodeproj -scheme Lingva -destination 'generic/platform=macOS' -derivedDataPath .build/macos-bootstrap/DerivedData CODE_SIGNING_ALLOWED=NO build`. The prototype used a provisional macOS 14 minimum matching the package. App launch and engine integration were still pending when the workstream was cancelled.
- Moved the old app sources, project, and Aldisch umbrella header to the workspace-local `.build/retired-ios/` recovery copy. Preserved both Git directories and all package sources. The workspace now has its own Git root with an unborn branch, alongside the nested historical worktree. No Git history was changed.
- Replaced the macro call sites with ordinary Swift declarations and moved the retired package and lockfile into the workspace recovery copy. The orthography rule initializer retains its argument labels. The package now explicitly compares phonemes by their existing ID field.
- The active Swift package now lives at the workspace root under `LingvaKit/`, with its existing Swift package and module names.
- `swift test --package-path LingvaKit` passed using workspace-local caches and scratch paths and `--disable-sandbox` inside the managed outer sandbox. Two XCTest cases passed, covering public orthography rule construction and position-aware multigraph lookup, and equality of distinct phoneme instances by ID.
- The original roadmap put linguistic representation before grammar, common-word data, inheritance and dialect transformations, generation, and the Mac configuration UI. The Product Manager narrowed the first Swift step to the identifiable, configuration-backed language and family roots, with optional relations between languages. [Roadmap](roadmap.md) · [Decision D6](architecture.md#decision-register)
- **2026-12-22 · Root and file configuration implemented.** `swift test --package-path LingvaKit` passed on Swift 6.4.4 with workspace-local scratch and cache paths. All eight XCTest cases passed, including six new configuration tests for round trips, string IDs, omitted and empty optional fields, replacing a saved file, and rejecting a mismatched kind or unsupported version. [Root and file format](swift-model-proposal.md#implemented-root-and-file-format)
- The Product Manager chose `Language` for the Swift root type. The rename preserves the version 1 JSON format. All eight package tests passed after the rename.
- The Product Manager updated `LanguageFamily` to contain members and requested one-or-many language files. `LanguageConfiguration` loads and saves both forms and derives families from `familyName`. All 9 XCTest cases passed, including collection round trips, shared and one-member families, and defaults for omitted fields. [Current JSON format](swift-model-proposal.md#implemented-root-and-file-format)
- Family names now live in configuration entries. All 9 XCTest cases passed after the move, including a round trip that preserves family membership and drops a redundant `familyID` key.
- Each `Language` originally stored its inventory in a `Set<Phoneme>`. The original loader rejected repeated IDs within one language and defaulted an omitted inventory to empty. LingvaKit sources passed Swift type checking. The updated round-trip and duplicate-loading tests passed in the full package run below.
- Implemented annotated syllables and ID-keyed phoneme lookup. Existing configuration files retain the sorted inventory array. On 2026-12-24, all 21 LingvaKit XCTest cases passed, including the six syllable tests.

## Product and delivery assessment

On 2026-12-24, all 82 LingvaKit XCTest cases passed. One class-target rule produces the aspirated stops in stressed *pin*, *top* and *kin*, with individual elsewhere phones in *spin*, *stop* and *skin*. Tests cover overlapping class and individual rules, unknown stress, vowel trajectory endpoints, source locations for invalid class references and member tables, and a mixed-language version 5 round trip. Linguistic review identified an empty target class as an unreachable rule group. Editors now receive a diagnostic naming that class. [Version 5 configuration](swift-model-proposal.md#reusable-phoneme-classes-in-version-5)

On 2026-12-24, all 70 LingvaKit XCTest cases passed. The English /p/ inventory entry uses unspecified aspiration and its rules produce [pʰ] in *pin* and [p] in *spin*. Configuration tests verify the required field, preservation of explicit unaspirated values, and version 4 round trips for unspecified aspiration in both single-language and collection files.

On 2026-12-24, all 68 LingvaKit XCTest cases passed. Authoring diagnostics now detect an unreachable elsewhere phone when several rules jointly cover the target’s possible contexts. Regression tests exercise incomplete partitions, unstressed nuclei, cross-syllable neighbours and one-segment words. The Hindi aspiration fixture complements English *pin/spin*. The [inventory treatment of aspiration](swift-model-proposal.md#inventory-treatment-of-aspiration) was proposed for review.

On 2026-12-24, all 63 LingvaKit XCTest cases passed after the correctness and authoring changes. Isolated realization agreed with concrete word completions across 252 small rule configurations. A synthetic three-word variety retained every phone through save/reload, and editing a conditioning phoneme's place changed both language equality and the nasal output. Further tests cover malformed transcriptions, configuration field locations and unreachable-rule diagnostics.

On 2026-12-24, all 52 LingvaKit XCTest cases passed with phonological word-edge conditions. The word-final nasal rule gives [ŋ] in *pan* and [n] in *panes*. Isolated /pan/ leaves the nasal undetermined. Tests also cover both edges of a one-segment word, interactions with neighbour rules, and strict configuration round trips.

On 2026-12-24, all 48 LingvaKit XCTest cases passed with target constituent matching. The nasal rule gives [ŋ] for coda /n/ in /an.ka/ and [n] for onset /n/ in the synthetic /a.nka/. Tests also cover repeated target IDs across all three constituents and strict configuration round trips.

On 2026-12-24, all 46 LingvaKit XCTest cases passed with primary-place matching. One word-scoped rule gives [ŋ] in *banco* and *manga* and the elsewhere [n] in *mano*. Additional checks cover simultaneous primary places, secondary velarization, and configuration decoding.

On 2026-12-24, all 45 LingvaKit XCTest cases passed with phonological-word realization. The *banco* and *mano* fixtures exercise word-scoped neighbour matching. Additional checks cover known word boundaries, missing context around an isolated syllable, local stress and constituent boundaries, and a configuration round trip.

On 2026-12-24, all 41 LingvaKit XCTest cases passed with nonempty per-phoneme rule sets and optional elsewhere phones. Coverage includes [ɛ̃] in *bent* and [ɛ] in *bet*, missing stress, ambiguous outputs, strict version 3 loading and deterministic saves, and migration from versions 1 and 2.

On 2026-12-24, all 35 LingvaKit XCTest cases passed after adding neighbour conditions. Coverage includes *pin/spin*, *bent/bet*, onset and syllable boundaries, strict condition decoding, and loading and re-saving the earlier onset condition.

`Language.phonology` owns the phoneme dictionary and allophonic rules. Every language requires explicit phonology with at least one phoneme. Version 2 introduced this nested structure. The version 1 reader preserves local inventory entries and family membership. On 2026-12-24, all 32 LingvaKit XCTest cases passed with zero failures, including whole-syllable realization, strict inventory validation, and version 1 migration.

The segmental phoneme model in [D2](architecture.md#decision-register) is implemented. Both kinds have immutable payloads, and decoding validates the required fields, feature values, kind and inventory uniqueness. On 2026-12-23, the full LingvaKit package suite passed with 15 XCTest cases and zero failures, including strict phoneme decoding and preservation of vowel target order.

LingvaKit is intended as a general-purpose Swift framework for linguistic modeling. Fictional language generation and agent-led configuration authoring build on it. Historical Aldisch and translation proposals remain open. [Approved requirements and open questions](requirements.md)

The working project is a prototype. LingvaKit contains partial sound models, an orthographic reverse lookup, and regression tests for the initializer and lookup and for phoneme equality. It has no word or sentence generator or approved language profile. The working models diverge from historical proposals around phoneme identity, transcription, and public orthography details. [Architecture, discrepancies, and decision register](architecture.md)

Linguistics, Swift, and independent acceptance reviews produced the representational foundation and compared external models and runtimes. The lead and linguistics specialist then fixed the core conceptual contract before seeing the reviewer’s independently selected Chintang example. The example exposed a missing prosodic hosting relationship. With that refinement, six checks on an in-memory representation passed, and all six corresponding mutations were detected. No Swift types or package code changed. [Foundation review](framework-design.md) · [Core contract and independent test](core-linguistic-model.md)

## Agent organization

The root Codex agent is the Project Manager and technical lead. It assigns independent work, reconciles findings, validates integration, and reports to the Product Manager. The onboarding audit used three read-only native subagents on the engine, app, and historical/linguistic review. The lead ran the toolchain checks and integrated their evidence. [Working agreement](../../AGENTS.md) · [Codex project agent format](https://learn.chatgpt.com/docs/agent-configuration/subagents)

| Role | Scope |
| --- | --- |
| [Linguistics](../../.codex/agents/linguistics.toml) | Linguistic contracts, profile rules and acceptance fixtures. |
| [Swift engine](../../.codex/agents/swift_engine.toml) | SwiftPM library, algorithms, models, API and package validation. |
| [macOS app](../../.codex/agents/macos_app.toml) | Retired workstream. Its role definition records the prototype's scope. |
| [Independent reviewer](../../.codex/agents/independent_reviewer.toml) | Read-only software, linguistic and test review. |

## Onboarding workspace observations

- The working baseline is the supplied top-level directory, containing `Lingva.xcodeproj`, `Lingva/`, `Packages/`, and `migration/`. Git does not recognize this top level. `git -C Lingva status --short --branch` identifies an existing nested worktree on `develop`, at `41d45d8` (2025-04-22, Initial Commit). Its tracked layout expects a project and source folders underneath that root. It shows tracked deletions and untracked app files at different paths. The current packages, project and handover are outside that worktree. The older test files visible in its HEAD are template scaffolding and are absent from the live target.
- Onboarding audited the live project and handover, established management documents and agent definitions, and attempted package and app verification using the installed tools. It made no changes to product sources, project settings, or dependency pins, and made no commits.

## Historical onboarding validation

The selected developer directory is `/Applications/Xcode.app/Contents/Developer`. `xcodebuild -version` reports Xcode 27.2 (27B52). `swift --version` reports Apple Swift 6.4.2 (swiftlang-6.4.2.1.9) on arm64 macOS 27.2. Xcode’s release documentation confirms the Swift 6.4 toolchain family. [Xcode release](https://developer.apple.com/news/releases/?id=10292026a) · [Release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes)

| Check from workspace root | Result |
| --- | --- |
| `swift test --package-path Packages/LingvaKit` | Exit 1. Compilation reached LingvaKit and rejected the equality macro’s missing member expansion entry point. `Phoneme` consequently failed `Equatable` conformance. The package’s single empty XCTest method did not run. |
| `swift test --package-path Packages/Macro` | Exit 1. The demo library’s `TestClass` hit the same macro and conformance diagnostics. The manifest declares a demo executable and no test target. |
| `xcodebuild -project Lingva.xcodeproj -scheme Lingva -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build` | Exit 65. Build planning reported missing `LingvaKit` twice and missing `ExposeMemberwiseInit`. No app launch was verified. The project still declares iOS settings. |
| `xcodebuild -project Lingva.xcodeproj -scheme Lingva -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build-for-testing` | Exit 65. Test build reported the same missing products. The current UI test target has no sources and no app test ran. |
| Management artifacts | Parsed all four TOML definitions and checked local Markdown targets. The current session used native subagents with role instructions supplied at spawn. Auto-discovery of the newly written definitions in a fresh Codex session has not been exercised. |

The table gives the entry commands. Initial attempts encountered writes to default cache locations, a nested SwiftPM sandbox error, and blocked remote resolution. The successful diagnostic runs used workspace-local caches and scratch paths under `.build/onboarding/`, with a process-scoped Git URL mapping to an existing local repository for the exact lockfile revision. SwiftPM used `--force-resolved-versions --disable-sandbox` inside the managed outer sandbox, whose write restrictions remained in effect. Xcode used the existing pins, `-disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile -skipPackageUpdates`, and workspace-local DerivedData, package cache and source packages. SwiftPM emitted a credentials diagnostic for `download.swift.org` and proceeded to the source failures above. Xcode also reported unavailable simulator services. These environment diagnostics are separate from the confirmed source and project failures.

## Next handoff

Review the one-or-many language configuration and derived families as the first discrete package slice. Review each further model concept on its own. The earlier type sketches for units and rules remain exploratory. [Root API and JSON format](swift-model-proposal.md#implemented-root-and-file-format)

Phonology design continues in its own thread. The [phonology handoff](phonology-handoff.md) records the current `Phone` implementation, inventory decisions, and model coverage.
