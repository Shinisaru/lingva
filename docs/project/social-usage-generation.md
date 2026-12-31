# Step 8.3 · Generating registers, politeness and social usage

**Direction approved, 31 December 2026.** The detailed procedure remains a proposal under [R34, R36, R39, R69, R80 and R81](requirements.md#approved-scope-from-the-project-owner). A variety describes how people speak or write in different situations. The caller supplies the relevant situation for each use. Character identity, social hierarchies and relationships remain outside LingvaKit. The [research](social-usage-research.md) compares pronouns, agreement, honorifics, vocabulary and request strategies.

## Approved direction

Under [R81](requirements.md#approved-scope-from-the-project-owner) and [D118](architecture.md#decision-register), the Product Manager chose **B · Preferences for a supplied style**. The caller specifies the intended register and politeness. The language can recommend a locally preferred expression and explain why other valid expressions remain available.

For example, a fictional variety permits two requests illustrated in English by “Pass the salt, please” and “Could you pass the salt?” For respectful address in an everyday setting, this variety might prefer the question. The imperative remains valid. Other varieties can prefer a different strategy.

Leave unknown required evidence unresolved. A preference cannot supply a missing fact for an explicit usage check. Choosing the appropriate tone for a stranger or a friend stays with the caller. D61 checks remain explicit. Conversation interpretation and translation remain outside this step.

## What to generate

1. **Start from the historical stage.** Inspect the inherited vocabulary, forms, agreement, constructions, [name conventions](personal-name-generation.md) and writing. Record only the ancestral usage required to explain later choices. Apply already established shifts once, including a former plural becoming a respectful singular or a form surviving in ceremonies. A shared innovation before a split can serve both descendants. A register change alone creates no new variety. Use the existing evolution controls and leave unrelated branches alone.
2. **Choose situations and contrasts.** Start with ordinary interaction. Propose additional uses where the language has a meaningful contrast, such as private conversation, formal speech or an official written message. Show the difference in a paired example. Do not force a formal and informal pair, writing for an unwritten community or a single scale from casual to respectful. Leave specialized social institutions and avoidance customs to explicit author input. A language with little marking still needs examples of how it handles reference and requests.
3. **Choose address resources separately from usage.** Consider existing pronouns, newly established distinctions, titles, kin terms, names and licensed omission. A variety can combine several. Prefer inherited resources and compatible patterns from the [address comparison](social-usage-research.md#does-a-language-need-a-special-polite-pronoun). Treat rare patterns as available. Automatic drafts should sample coherent attested strategies within the supported grammar. Calibrate weights on reviewed examples before setting rates. Where the required grammar is absent, offer a compatible construction or propose an explicit upstream edit with its consequences.
4. **Identify the target of respect.** Keep speaker, addressee and person discussed separate. For a visit the honored person may be the one visited. Identify that role in the supplied event before using it. Preserve role distinctions even if one participant fills both. Reversing speaker and listener need not reverse a convention symmetrically. A form without overt respect marking expresses no automatic judgment of rudeness.
5. **Realize the choices.** Use forms and constructions licensed for that stage, including different words, affixes, agreement patterns, pronunciation and forms of address. Keep actual addressee count independent of grammatical number. Check each agreement target. If a distinction is grammatical, consider the documented catalogue values and separate local roles under [D29](architecture.md#decision-register). Do not assign multiple competing values to a single feature. Use the variety’s ordinary spelling and transcription rules.
6. **Describe where forms fit.** Reuse named restrictions for matching entries or exact forms. Show which requirement fits, conflicts or lacks evidence. Keep a grammatical error distinct from a social mismatch. A grammatically valid but deliberately inappropriate example can illustrate the effect of breaking a convention. Preserve all explicit results. Never infer that all linked restrictions must be combined or that any one passing result suffices.
7. **Separate intention from sentence form.** Generate examples for locally supported acts. Keep one primary act per clause per interpretation. Demonstrate a question used to request an action alongside a genuine question and unspecified intent where the same construction allows all three. No automatic universal preference for indirect requests follows from their grammatical form.

## Applying preferences

For a supplied style and intended use, compare only local alternatives serving that purpose. Apply explicit grammatical and usage checks independently. Exclude known conflicts from recommendations while keeping the diagnostic visible. Show options with missing prerequisites as conditional. A restriction that does not apply supplies no preference. A preference cannot make a prohibited form acceptable.

Give a qualitative reason for a preferred choice. For example, “Speakers commonly use this question to make a respectful request. The direct request is possible but sounds more abrupt here.” Preserve ties, including the case where no preference is recorded. Do not rank conflicting preferences silently. Show their conditions side by side. A seed may select one illustration without making it the only valid choice.

## Author controls and verification

Offer an automatic draft with optional preferences and detailed edits under R39. Show matched examples before asking for specialist terms. Allow authors to lock a form or convention, change one setting and see which dictionary links, agreement rules and examples would change. Preserve seeds, alternatives and edits under D72. Replay saved examples after reopening and when adding a sibling variety.

* Change register with address held fixed, then change address with register held fixed. Include a setting with no special pronoun and a setting where a title is preferred despite available pronouns. Reject an unlicensed omission.
* Check German *Sie* with one and several addressees. Test French plural verb agreement alongside a singular predicate adjective. Preserve an unknown count when no explicit evidence resolves it.
* Cross listener and referent honorifics in all four combinations. Test identical and different participants, an honored non-actor, a missing role and conflicting evidence on one role while another remains unknown.
* Vary a particular request across an imperative and question. Change only intent on the same question. Verify that changing the count, register or respect label cannot silently change the intended act.
* Try a restricted vocabulary where one word covers two everyday meanings. Keep both readings available when context cannot disambiguate. Use an explicitly supplied setting. Generate no kinship graph.
* Compare a less usual form with an explicitly excluded one. Remove the relevant context, then protect a less usual but permitted alternative. Verify that a relationship label alone cannot determine a style. Reopen the example and repeat with different caller-supplied preferences.

## Current toolkit and later design

[Register and politeness](../lingvakit/register-politeness.md) check a supplied occurrence. [Shared restrictions](../lingvakit/shared-usage-restrictions.md) and [saved usage](../lingvakit/saved-usage.md) preserve separate checks. [Speech acts](../lingvakit/speech-acts.md) keep form and intent independent. The [current context](../../LingvaKit/Models/Grammar/UsageContext.swift) accepts one local register label, a count label, participant IDs and politeness labels by role. [Grammar](../../LingvaKit/Models/Grammar/Grammar.swift) supports distinct local roles for a shared category.

Existing checks do not select expressions, rank alternatives or verify an honorific’s intended event role. Design preference storage separately before implementation. Restrictions on senses or whole constructions and consistency across an utterance would require a further scope review. The proposal authorizes no schema, API or implementation changes.
