# Lingva onboarding report and project status

**2026-12-16 · Native Mac shell built and package macros removed.** The Product Manager approved replacing the legacy app from scratch, retaining package sources, and dropping the custom macro exports and SwiftSyntax dependency.

- Replaced the active iOS project with a SwiftUI macOS app and shared Xcode scheme. The unsigned Debug build succeeded with `xcodebuild -project Lingva.xcodeproj -scheme Lingva -destination 'generic/platform=macOS' -derivedDataPath .build/macos-bootstrap/DerivedData CODE_SIGNING_ALLOWED=NO build`. The built app declares a provisional macOS 14 minimum, matching the package. Launch and engine integration remain pending.
- Moved the old app sources, project, and Aldisch umbrella header to the workspace-local `.build/retired-ios/` recovery copy. Preserved both Git directories and all package sources. The workspace now has its own Git root with an unborn branch, alongside the nested historical worktree. No Git history was changed.
- Replaced the macro call sites with ordinary Swift declarations and moved the retired package and lockfile into the workspace recovery copy. The orthography rule initializer retains its argument labels. The package now explicitly compares phonemes by their existing ID field.
- The active Swift package now lives at the workspace root under `LingvaKit/`, with its existing Swift package and module names.
- `swift test --package-path LingvaKit` passed using workspace-local caches and scratch paths and `--disable-sandbox` inside the managed outer sandbox. Two XCTest cases passed, covering public orthography rule construction and position-aware multigraph lookup, and equality of distinct phoneme instances by ID.
- The Product Manager clarified the framework-first direction and rejected the early word-generation proposal. The roadmap now puts linguistic representation before grammar, common-word data, inheritance and dialect transformations, generation, and the Mac configuration UI. The framework design is pending. [Roadmap](roadmap.md)

## Product and delivery assessment

LingvaKit is intended as a general-purpose Swift framework for linguistic modeling. Fictional language generation and the native configuration UI build on it in later milestones. Historical Aldisch and translation proposals remain open. [Approved requirements and open questions](requirements.md)

The working project is a prototype. LingvaKit contains partial sound models, an orthographic reverse lookup, and regression tests for the initializer and lookup and for phoneme equality. It has no word or sentence generator or approved language profile. The native SwiftUI shell builds and awaits package integration. The working models diverge from historical proposals around phoneme identity, transcription, and public orthography details. [Architecture, discrepancies, and decision register](architecture.md)

The immediate design work is to map the framework’s linguistic coverage and compare proposed Swift abstractions against attested examples. Package tests will provide evidence for representational coverage. [Roadmap, acceptance criteria, and prioritized backlog](roadmap.md)

## Agent organization

The root Codex agent is the Project Manager and technical lead. It assigns independent work, reconciles findings, validates integration, and reports to the Product Manager. Four project-scoped roles are available on demand. The onboarding audit used three read-only native subagents on the engine, app, and historical/linguistic review. The lead ran the toolchain checks and integrated their evidence. [Working agreement](../../AGENTS.md) · [Codex project agent format](https://learn.chatgpt.com/docs/agent-configuration/subagents)

| Role | Scope |
| --- | --- |
| [Linguistics](../../.codex/agents/linguistics.toml) | Linguistic contracts, profile rules and acceptance fixtures. |
| [Swift engine](../../.codex/agents/swift_engine.toml) | SwiftPM library, algorithms, models, API and package validation. |
| [macOS app](../../.codex/agents/macos_app.toml) | Native UX, app integration, target and launch validation. |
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

Start the foundation design review with the linguistic coverage map and test examples. Review the model and consequential public API decisions before implementation. Record accepted decisions in the owning document and operational progress and validation here.
