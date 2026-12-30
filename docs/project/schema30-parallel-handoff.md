# Schema 30, mixed scope, speech acts and dictionary spelling evidence

**Approved by the Product Manager on 2026-12-30.** Option A for meaning storage keeps each selection with the interpretation that supplies its words and roles. Option A for speech acts allows one primary intention per clause in each interpretation. All four developers start from the same planning commit on package baseline `f8dacbd`. Each can finish and test independently. Only Developer 1 changes storage.

[Decisions D56–D59](architecture.md#decision-register) · [Roadmap](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-30) · [Review and reporting](project-manager-handoff.md#review-and-reporting)

## Developer 1 · E04 meaning storage

Own [ClauseStructure](../../LingvaKit/Models/Grammar/ClauseStructure.swift), [ClauseReading](../../LingvaKit/Models/Grammar/ClauseReading.swift), dedicated storage helpers and [configuration](../../LingvaKit/Models/Language/Configuration/). Use the existing [expression](../lingvakit/mixed-expressions.md) and [event](../lingvakit/mixed-events.md) resolvers. Keep their public signatures and all existing construction factories usable.

- Save reusable expression declarations once per variety on the clause structure. Nest explicit expression uses and event predicate bindings in the owning clause reading. Keep existing event, argument, participant, construction and coverage records as the source of their evidence. Recompute the resolved meanings on inspection. An interpretation has no need for a new global identifier while its selections stay nested.
- Validate declarations even without uses. Validate uses even without event bindings. Allow absent selections. Resolve a use ID within its clause and an event ID within its interpretation. On construction and reload, reject a foreign sense, component, argument, predicate or event with the owning variety and indexed field. Test damaged references that would succeed in a neighboring interpretation.
- Reopen *she gave it up* with both detailed and whole *gave*. Follow GIVE UP to its selected sense, the past cell of GIVE and the separate object *it*. Reorder interpretations sharing a prepared reading and local IDs but selecting different meanings. Also test a word predicate, active and passive roles and an unspecified actor. Keep a known participant without an argument distinguishable.
- Require schema 30 only for new records. Verify deterministic resaves, v23–29 bytes, mixed collections and splits, duplicate and unknown keys, earlier headers even with null fields, previous reader refusal, direct entry coding and failed-write safety. Preserve existing ad hoc calls. Scope storage follows mixed scope support in a later round. Leave the inherited fractional header issue separate.

## Developer 2 · E03 mixed scope

Own [scope resolution](../../LingvaKit/Models/Grammar/ClauseStructure+MeaningScope.swift) and dedicated scope helpers. Use [mixed event resolution](../../LingvaKit/Models/Grammar/ClauseStructure+EventMeaning.swift) as it stands. Preserve the [detailed scope API](../lingvakit/meaning-scope.md).

- Check explicit whole-form coverage before resolving predicates and scope, including empty selections. Share the existing scope validation. Preserve authored order, local operator IDs, alternatives and indexed failures. Test a word predicate and an expression predicate on equivalent detailed and mixed readings.
- In the supplied examples, *you must not leave* prohibits leaving and *you don’t have to leave* removes the stated requirement to leave. Show both nesting orders, a bare event, unspecified scope and alternatives. Preserve roles and expression arguments. Reject invalid coverage, foreign events, missing operands, cycles and disconnected operators. Retain the deep-chain control.
- Use explicitly supplied bindings, including after a schema 29 reload. Keep scope in memory and leave event and configuration files to their existing owners.

## Developer 3 · P02 speech acts

Own new dedicated speech act types and extensions under [grammar](../../LingvaKit/Models/Grammar/). Use the existing clause reading, construction evidence, coverage checks and [P01 usage API](../lingvakit/register-politeness.md) unchanged.

- Associate at most one explicitly supplied primary act with each clause in a supplied interpretation. Preserve the clause’s grammatical form. Keep omitted intent open. Represent competing interpretations separately. Reject duplicate assignments to one clause and unknown clause references at the authored field.
- For *Could you close the door?*, keep the same interrogative form in an ability assessment and a request. Supply a third interpretation without an act. Changing register or politeness alone must leave the act unchanged. Test separate clauses, reused local IDs, reversed interpretations, detailed and whole-word coverage and malformed readings. Preserve the existing grammatical and usage results.
- Keep acts in memory. Do not infer intent from wording, punctuation or politeness. Saving acts, usage conditions and target links comes later. Leave the shared clause model and configuration files to Developer 1.

## Developer 4 · L01–L02 dictionary spelling evidence

Own [dictionary lookup and records](../../LingvaKit/Models/Dictionary/). Extend [dictionary inspection](../lingvakit/dictionary-lookup.md) through [saved spelling evidence](../lingvakit/saved-spelling.md) already available in schema 29. Keep existing public calls and result construction source compatible.

- Trace entry, spelling and spoken matches to the relevant link, direct or reading target, selected word, unit positions, segment ranges, conventions and scoped exceptions. Distinguish authored restrictions from the result of checking a context. Retain ordered alternatives and partial evidence. A link can have two targets or cover several words. Keep each occurrence separate.
- Compare a direct scan with lookup before and after reload. Keep all three uses of *read*, both readings of /rɛd/ and the past exception on its own link. In *knee*, distinguish explicitly silent ⟨k⟩ from missing alignment. Preserve the synthetic *catx* exception on its CAT link. A speech-only link supplies no selected lexical sense.
- Keep the [Arabic alternatives](../../Tests/LingvaKitTests/DictionaryLookupTests.swift) for كتب and the [logical mark positions](../../Tests/LingvaKitTests/SavedSpellingTests.swift). Check repeated local IDs across varieties and writing systems. Keep whole-sentence spelling evidence separate from a word’s spelling. Use existing records without changing writing, grammar or configuration. Expression and usage lookup follow their storage work.

## Verification and integration

Each developer owns dedicated tests and a guide with one public Swift program. Use `SavedMeanings`, `MixedScope`, `SpeechActs` and `DictionarySpelling`, respectively. Keep the package manifest, shared guide indexes and project records with the lead. Follow the [completion checks](toolkit-implementation-roadmap.md#completion-checks) with all builds and evidence under the assigned worktree.

Submit directly to the shared reviewer, address findings and report once after clearance. The lead will compare hashes and run combined checks on a reopened interpretation, including its stored expression sense, supplied scope and intention, and spelling evidence. Implementation integration and each commit require separate manual approval.
