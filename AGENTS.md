# Lingva working agreement

Start at the workspace root, the directory containing `LingvaKit/` and `docs/project/`. Read [project status](docs/project/status.md) first. It links the current requirements, architecture, backlog, and validation evidence.

## Authority and scope

- The Product Manager owns vision, requirements, priorities, consequential architecture, and milestone acceptance. Escalate conflicts, breaking public API changes, and irreversible operations.
- The lead Codex agent acts as Project Manager and technical lead. It owns planning, delegation, integration, validation, and reporting. Resolve routine reversible decisions within approved scope.
- Check the approval state in project status before assigning implementation. The Product Manager cancelled the native macOS app and selected agent-led authoring through a predefined questionnaire over MCP. Confirm consequential package decisions before feature work.
- Run Swift builds from the workspace. Keep edits and build outputs inside it. The Product Manager authorizes the lead to commit each completed task on `develop` after applicable review and validation. Use one commit per task whenever possible. Leave unrelated and unfinished changes out. Git push and Git reset are prohibited. Read the recorded workspace topology before any Git recovery activity.

## Engineering

- Target stable Swift. Prefer native Apple frameworks and structured concurrency where appropriate. Keep LingvaKit independent of the authoring client and MCP transport. Justify significant architecture and dependency changes.
- Keep generic linguistic models separate from language-specific data. Use established terminology and distinguish identity, phonemic labels, phonetic realization, and spelling.
- Preserve existing behavior unless an approved requirement changes it. Use deterministic fixtures, invariants, and seeded property checks for applicable generation behavior. Require linguistic and software acceptance evidence.
- Record decisions once in the architecture record, approved scope in requirements, proposed work in the roadmap, and completed work and verification in status.

## Swift declaration order

- Within a type, place nested type declarations first, followed by stored properties, initializers, then methods and computed properties.
- Give every public struct an explicit public initializer for callers outside its module, including structs nested in public types or declared in public extensions.
- Order members within each group by access (public, internal, private), then by scope (static before instance), then by mutability where applicable (`let` before `var`). Sort alphabetically by name within each resulting group. Apply the same ordering to methods and computed properties below the initializers.
- Keep each nested type's body to its declaration, stored properties, enum cases, and any needed initializers. Implement its methods and computed properties in an extension.
- Start the file with the main type declaration, followed by its extensions. Below those, place supporting non-nested type declarations, then the remaining extensions. Within each group, place public declarations before internal declarations and private declarations last.
- Group private helpers and private nested types in a private extension when a public extension would otherwise contain several of them.
- Avoid `if case`. Use `switch` for enum pattern matching and associated values, or equality when comparing complete enum values.
- Avoid single-case enums. Use a struct for a single value with associated data.
- Write throwing validation checks as `if invalidCondition { throw ... }` when the error condition can be stated directly.
- Prefer collection operations such as `map`, `first(where:)`, and `reduce(into:)`. Avoid explicit `for` and `while` loops in Swift sources and tests whenever a readable collection operation fits.

## Delegation

Before proposing or revising a linguistic model, give the project's linguistics specialist the design goal and relevant language examples. The specialist independently identifies the distinctions the model needs, omissions in the proposed scope, counterexamples, and unresolved analyses. The lead reconciles those findings with the design before presenting it to the Product Manager and explains any consequential tradeoffs that need a product decision.

Delegate substantive independent investigations or scoped work to native Codex subagents when there are separable tasks. Use the role instructions in [the project agent definitions](.codex/agents/). In clients that expose only built-in workers, pass the matching role instructions in the assignment. The lead supplies scope, ownership, approval state, and expected evidence, then reconciles findings and runs final validation. Keep reviews independent of implementation and use only the workers the task warrants.

The Product Manager authorizes routine assignment, review, correction, resubmission and completion messages among the LingvaKit Project Manager, the four standalone developers and the shared Independent Reviewer. Follow the [review and reporting workflow](docs/project/project-manager-handoff.md#review-and-reporting). Developers send submissions directly to the shared reviewer, who alone maintains the review queue and replies to the submitting developer. After clearance, the developer sends one completion report to the lead. Do not involve the Product Manager in routine exchanges. Developers leave submissions unstaged for the lead to integrate and commit. The Product Manager retains product decisions and milestone acceptance.
