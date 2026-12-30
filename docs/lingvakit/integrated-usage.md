# Reopen and revise an interpreted example

The schema 31 client saves *Could you give it up?* with three interpretations of the same prepared reading. They preserve the interrogative form, the selected bare form of GIVE and the relinquishment sense of GIVE UP. The question asks about the listener’s ability, the request asks the listener to act, and the third interpretation leaves intent open. The example supplies no scope binding, so the event’s scope stays unspecified. [Saved scope and acts](saved-scope-and-acts.md) · [Runnable Swift client](examples/IntegratedUsage.swift)

## Inspect the reopened evidence

The selection specifies a lexical entry, paradigm cell and form. A whole-form claim places *give* at zero-based spoken position 2. Detailed spans cover the other words. The construction places the modal before its subject and the object before the particle. In the expression use, *give* and *up* are components and *it* fills the separate object. The bound event associates *you* with the actor and *it* with the affected possession. The phonological segment IDs are placeholders for testing those links. [Whole-form coverage](whole-form-coverage.md) · [Saved meanings](saved-meanings.md)

Reopen with `LanguageConfiguration.load(from:)`. Use `resolveSavedSpeechActs` and `resolveSavedScopes` on each stored interpretation. The dictionary entry shows the lexical selection and the exact spoken sequence retrieves the prepared reading. Looking up the complete sentence spelling returns a reading link with the same expression evidence. [Dictionary expressions](dictionary-expressions.md) · [Spelling evidence](dictionary-spelling.md)

The second entry is an independent English variety with its own reading of *Give it.* It reuses IDs including `give`, `base` and `utterance` and retains its own lexical record and spelling. Both varieties share the descriptive alias *English* and a family label. After reopening, the client checks their distinct IDs, direct family membership and typed relation targets. The configuration metadata is illustrative.

## Supply context independently

On schema 31, the client supplies the restriction, links and context after each reload. A sample policy links the restriction to the exact GIVE form. With each of the three intents, the accepted register yields `.fits`, another supplied register yields `.conflicts`, and omitted register yields `.insufficientInformation`. The register labels illustrate the caller’s policy for this occurrence. The act stays fixed as the context changes. [Shared usage restrictions](shared-usage-restrictions.md)

## Validate a revision before saving

The client changes the third interpretation to a request. It reconstructs the description from the reopened evidence, validates it and saves the revised collection. The other interpretations and the neighboring variety keep their saved records.

A second revision refers to a clause ID from the neighboring variety. Construction reports the owning variety `en-us-i01` and the path `description/clauseReadings/2/speechActs/0/clauseID`. The invalid candidate fails before the save call. The client checks that the bytes still match the revised file and reopens it to repeat inspection and the supplied usage checks. The tests also load a malformed candidate from a separate file and check the same field with its collection index. [Public API tests](../../Tests/LingvaKitTests/IntegratedUsageTests.swift)

## Run the client

Set `example=IntegratedUsage` in the [public example instructions](README.md#run-the-examples). The client uses and removes a temporary file by default. Give it a new path in the workspace to keep the valid revised collection.

```sh
.build/guide-examples/IntegratedUsage .build/integrated-usage-v31.json
```

This client prepares I01 on schema 31. Integrated verification with reopened usage records is a separate step. [Integration scope](../project/schema32-parallel-handoff.md#developer-2--i01-public-client-preparation)
