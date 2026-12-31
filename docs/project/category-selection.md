# Step 6.7 · Select grammatical categories

**Design proposal, 31 December 2026.** [R36 and R43](requirements.md#approved-scope-from-the-project-owner) set the scope. The [research](category-selection-research.md) tests which choices help predict others. This proposal covers selection for a historical stage. It grants no implementation approval.

## What the author sees

Generate a draft automatically. Explain consequential distinctions through short examples in the generated language, with a gloss, the reason for the choice and the effects of changing it. For example, “There are two ways to say *we*. One includes the listener. Verbs use the same ending for both.” Offer to distinguish them on verbs too, keep the difference only in pronouns or remove it. Show which forms, rules and examples would change before applying an edit. Leave specialist terminology and survey frequencies available on demand.

Use the same approach for an absence. A language without grammatical future tense can still express *tomorrow*. Let the author ask for a different way of expressing time without working through a checklist of 34 categories.

## Selection procedure

1. **Establish the setting.** For a starting ancestor, coordinate the [vocabulary](ancestral-roots-generation.md), [morphology](morphology-generation.md) and basic syntax before fixing forms. Identify local classes, participants and constructions, including possession, predication, reference, questions and commands. Treat an unresolved construction as a dependency. A descendant starts with the ancestor's choices and changes them through ordered historical events.
2. **Choose related systems.** Begin with participant reference and noun phrases, then predicate arguments and event marking, then clause and discourse relations. Revisit earlier choices when a construction needs them. Use the catalog as a set of documented possibilities. Let the total number of categories follow from the systems selected. No fixed count or universal list of required inflections.
3. **Choose where a contrast occurs.** For each candidate, identify what varies, who or what controls it and which words or constructions show it. Allow absence, limited use and use across several classes. Sample related survey observations together only under the [evidence rules](category-selection-research.md#how-to-use-the-evidence). Separate the presence of a marking site from the distinctions it supports.
4. **Choose local values together.** Select an attested pattern with a compatible distribution, then adjust it to the local classes and contexts. For example, a two-way tense system might distinguish past from nonpast or future from nonfuture. A count of two cannot choose between them. Check that the values make sense as alternatives in this system. Allow overlapping distinctions on separate dimensions. A single marked value can be licensed against an unmarked construction.
5. **Specify use.** Record conditions for required, optional and prohibited marking, compatible combinations, default behavior and positions where distinctions disappear. Give morphology the meanings that must be realized and syntax the agreement and argument constraints. Permit separate words, combined endings, identical forms for different cells and licensed zero marking. If only a lexical expression conveys a meaning, keep its evidence in the vocabulary.
6. **Verify and retain.** Build a positive example and a contrasting control for each choice. Check all required combinations have a licensed expression or an explicit restriction. Preserve the seed, evidence version, choices, dependencies and edits under R39. Redraw only affected, unlocked dependencies. If protected choices conflict, show the smallest conflicting example and possible repairs. Never discard an accepted edit to make a draw fit.

## What to check for each category

These are selection tests. The [catalog review](catalog-research.md) documents the definitions and sources. Each row applies only where the relevant system exists.

| Catalog ID | Local choice and control |
| --- | --- |
| `person` | Compare speaker, listener and others in pronouns and separately at each agreement position. Allow shared forms. |
| `number` | Compare one, two and larger groups across nouns, pronouns and agreement. Test whether a neutral form leaves quantity open. |
| `clusivity` | Hold group size fixed and change whether the listener belongs to the speaker's group. Check pronouns and verbs separately. |
| `group-composition` | Distinguish several people called Mira from Mira and her companions. Check which names or nouns allow either use. |
| `gender` | Require an agreement contrast with a target. Specify class assignment and agreement separately, including numbered classes. |
| `animacy` | Keep grammatical role constant and vary the referent. Identify which grammatical behavior changes. |
| `case` | Compare the sole participant, actor and affected participant, then possession and other relations. Check names and pronouns separately. |
| `nominal-state` | Compare a head noun alone and in a possessive construction. Identify any required change on the head. |
| `definiteness` | Vary whether the listener can identify the referent. Check the whole phrase and any agreement. |
| `specificity` | Hold identifiability fixed and contrast a particular individual with any suitable one. |
| `adjective-inflection` | Test adjective series in different determiner environments with the same noun. |
| `degree` | Test comparison, equality and extremes independently. Allow a construction or a separate word. |
| `deictic-anchor` | Move the listener while keeping the speaker and object fixed. Check whose location matters. |
| `deictic-distance` | Vary distance from the same reference point. Three demonstratives need not encode three distances. |
| `deictic-elevation` | Vary height at a comparable distance. Require grammatical evidence for a height contrast. |
| `anaphor-type` | Compare participants acting on themselves and on each other. Check pronouns separately from voice. |
| `transitivity` | Establish the argument pattern of the selected predicate use, including uses with an unspoken argument. |
| `valency-change` | Compare a base with a causative or applicative and track the added or promoted participant. |
| `voice` | Follow the same event roles through changes to their grammatical expression. Check which constructions permit each change. |
| `direction` | Reverse actor and affected participant against an explicit local ranking. Require evidence for the direct or inverse contrast. |
| `verb-form` | Compare independent, dependent and modifying uses. Record what each form can mark. |
| `tense` | Move an event relative to its time anchor. Check whether remoteness matters in a restricted part of the system. |
| `aspect` | Change the view of the event while holding time fixed. Test perfect, perfective and progressive separately. |
| `mood` | Contrast grammatical treatments of assertions, possibilities, wishes and directives. Identify compatible tense and person values. |
| `reality-status` | Determine which constructions share a realis or irrealis distinction. Test an unfulfilled past alongside a future event. |
| `polarity` | Compare affirmative and negative statements, then commands. Allow a special prohibition construction. |
| `evidentiality` | Keep the event fixed and vary how the speaker learned of it. Record obligations and permitted omissions. |
| `mirativity` | Hold evidence source fixed and test unexpected discovery. Allow a marked construction without inventing a second catalog value. |
| `clause-type` | Compare clause forms, including intonation. A question used as a request can retain interrogative form. |
| `honorific-marking` | Vary respect toward the listener and toward a referent independently. Keep contextual usage restrictions separate. |
| `obviation` | Track two third persons and vary their discourse prominence. Check the span over which the distinction applies. |
| `logophoricity` | Change whose perspective a report represents while holding the reported event constant. |
| `switch-reference` | Link two clauses and vary whether designated arguments refer to the same participant. Specify which arguments count. |
| `relative-time` | On the same clause pair vary overlap versus succession independently of participant identity. |

## Boundaries and acceptance

Use [local category IDs and mappings](catalog-usage-contract.md) and [documented extensions](catalog-definitions-contract.md). A catalog value can cover more than one local distinction. Preserve the local distinction when a precise shared value is unavailable. Any new category needs real-language evidence under R36. Do not equate omission, unknown information, a number-neutral value, a zero marker or an unavailable form.

* In *their dog*, change the number of owners, then the number of dogs. Give the two uses separate local keys. Compare only the intended controller and target. Repeat with independent subject and object agreement.
* Generate pronoun dual without noun dual. Change one noun class to mark dual. Verify that unrelated classes, pronouns and accepted roots stay fixed. Test a new noun and a [borrowed personal name](roadmap.md#personal-names) against their own class rules.
* Compare “I saw it happen” and “I heard it happened” with identical tense. Vary surprise independently. Check both cases where speakers must identify their source and cases where they can leave it out.
* Change participant identity and timing independently in linked clauses. If the required relationship cannot be expressed by the current toolkit, record the missing capability before implementation. A label alone cannot validate a relationship.
* Reopen the same seeded stage, generate a sibling later and complete a partial ancestor. Preserve previously established choices and histories. Check a deliberate loss on one branch without transferring it to its sibling.

Before implementation, curate concrete inventories and examples for each supported system, check the necessary toolkit relationships and calibrate the sampling procedure. Keep unsupported analyses visible. The research tests selection evidence and does not demonstrate a working generator.
