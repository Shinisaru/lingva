# Step 6.8 · Generate syntax

**Author controls approved, 31 December 2026.** [R67](requirements.md#approved-scope-from-the-project-owner) and [D103](architecture.md#decision-register) cover author controls. The generation procedure remains a proposal. [R11, R27, R33–R36, R39 and R43](requirements.md#approved-scope-from-the-project-owner) govern author guidance, existing checks, scope and inheritance. Two linguists compared [evidence on clause and phrase structure](syntax-research.md). This plan generates the rules of a language and examples to check them. Translation, general discourse inference and package changes have separate approval gates.

## Author controls

Offer the same controls for each ancestor and descendant. An author can leave most syntax automatic, guide one area and edit a single rule in detail. Switching levels preserves the current draft. Descendants start from inherited choices and the changes already recorded on their branch.

| Area | Automatic | Guided | Detailed |
| --- | --- | --- | --- |
| Word order | Choose neutral orders and permitted variation. | Prefer verb-final statements or more flexible ordering. | Set which constituents precede others and when each alternative applies. |
| Phrase structure | Choose how nouns and their modifiers combine. | Prefer descriptions before the noun. | Set the order of numbers, adjectives and demonstratives when they occur together. |
| Sentence patterns | Select ways to make statements, questions, commands and negatives. | Prefer a particle to mark questions. | Specify the particle's position, eligible question types and exceptions. |
| Complex sentences | Select ways to connect ideas and share participants. | Prefer short linked clauses. | Specify dependent verb forms, subject sharing and order for each construction. |
| Inheritance and change | Carry forward the earlier grammar and generate changes at the relevant stages. | Keep one branch's syntax close to its ancestor. | Retain, change or replace a particular rule at a selected stage. |

A lock protects the selected choice during regeneration. Show the author which stage owns the lock and which later results depend on it. If regeneration cannot satisfy a lock, explain the conflict with an example and preserve the accepted version.

**Check.** Lock the ancestor's statement order. On one descendant, lock a question particle and regenerate the remaining syntax. Confirm both locks survive, the sibling retains its accepted grammar and the ancestor acquires no descendant rule. Reopen and repeat with the same seed. Preview a conflicting change to the inherited statement order without applying it.

## What the author sees

Start automatically. Give the author a short, glossed example from the generated variety, a natural explanation and one change they can try. For a fictional example, the English words below show the order of the intended meanings.

> **Mira the gate opens.** A statement usually puts the action last.
>
> **Mira opens the gate?** Here the action moves for a yes/no question.
>
> **Mira the gate opens ka?** An alternative design keeps the order and adds a question particle at the end.

Label the third example as a proposed edit. If accepted, provide a licensed local particle and show which questions change. Preserve unrelated statements, names and the rules for asking *who* or *what*. Let authors pin an example, ask for more flexibility or change an individual pattern. Show how a different order might change who opens what. Keep alternative analyses when the supplied evidence allows both.

## What an ancestor needs

Establish the main predicate and phrase patterns, neutral orders or their absence, permitted variation, basic argument expression and the links to the [category](category-selection.md) and [morphology](morphology-generation.md) plans. Use representative senses from the [ancestral vocabulary](ancestral-roots-generation.md). Keep a strategy and a worked example for each distinction needed before descent. If inherited switch-reference depends on two linked clauses, that much of clause linking must already exist.

Defer additional constructions and individual exceptions until a historical change or target needs them. Retain the difference between a strategy ruled out for this variety and one still undescribed. Complete outstanding dependencies for the selected target under R11. The following checklist covers functions. Languages can share a construction across several functions or express one through several constructions.

| Function | What to establish and test |
| --- | --- |
| Identify a participant | Pronouns, [personal names](roadmap.md#personal-names), full phrases, demonstratives, quantity, modification and possession. Test simple and expanded phrases with any required classifiers, markers and agreement. |
| Describe an action or event | Predicate senses with one, two or more participants. Compare *sleep*, *open*, *give* and *tell* where available. Record roles, local relations, expression, case and agreement. |
| Classify, describe and locate | Compare “Mira is a guard,” “Mira is tired,” “Mira is here,” existence and possession. Check what links each predicate to its subject and whether tense changes that requirement. |
| Change perspective | Where licensed, contrast active and passive, causatives, other changes to the argument pattern and explicitly omitted participants. Preserve identities across alternations. |
| Ask, deny, direct | Statements, yes/no and content questions, commands and prohibitions. Test word order, particles, inflection and any required prosodic evidence. Keep clause form, intent and scope distinct. |
| Connect ideas | Coordination, complements, relative clauses and relations such as time, reason, condition and purpose. Check whether the language uses separate sentences, dependent verbs, a sequence of clauses or another licensed strategy for each function. |

## Build the grammar

1. **Start from meaning and local classes.** For each predicate class, define the participants its senses can take and how a construction links them to grammatical relations. Give individual senses and multiword expressions explicit alternatives or restrictions. An *open* event with only the door expressed can have a different analysis from one with an unnamed opener. A role label alone cannot settle it.
2. **Choose a reference pattern.** For neutral, independent transitive statements with overt noun phrases, draw a dominant order or a documented system with several common orders. In the latter case establish which orders occur, what stays fixed and any structural conditions. A survey code for no dominant order grants no permutations by itself. Use separate evidence for intransitives, pronouns, auxiliary constructions, questions and dependent clauses. Derive pairwise order from the chosen pattern wherever it is determined.
3. **Choose compatible phrases.** Use the [comparisons](syntax-research.md#which-ordering-clues-travel-across-families) to weight adposition placement when the language uses adpositions. Prefer the more informative local cue for possessors and modifiers. If several modifiers co-occur, choose a documented complete order compatible with the local grouping and any required classifier. Where only partial evidence exists, keep the remaining order unresolved until a compatible pattern is supplied. Include a terminating alternative for recursive phrases.
4. **Specify each construction.** Define its conditions, required and optional slots, allowed fillers, cardinalities, permitted unspoken arguments and order alternatives. Record what anchors each constraint, such as a whole phrase, the finite verb, a clitic's host or a particular auxiliary. Permit paired and discontinuous expressions when their pieces can be identified. Specify any changes in dependent clauses, including restrictions on marking, shared arguments and what an external head refers to inside a relative clause.
5. **Resolve a worked example.** Bind the intended roles to particular occurrences. Choose a licensed realization for each participant, including a known unexpressed argument where allowed. Resolve case, agreement controllers, forms and host restrictions jointly. Keep missing evidence unresolved. Check clause form, argument coverage, order, agreement and interpretation separately. If a form cannot satisfy the pattern, try another licensed realization before revising the proposed grammar.
6. **Order what is spoken.** For each compatible alternative apply the required precedence relations to overt constituents. A rule requiring A before optional B before C must also require A before C if that order survives omission. State the surviving constraint explicitly. Never give B a phantom position. Check adjacency, fixed fields or interruptions separately where precedence alone is too weak. Allow alternative orders only in their licensed contexts.
7. **Validate and save the draft.** Use stable identities and separate seeded choices under [D72](architecture.md#decision-register). Preserve input and reference versions, alternatives, conditions, illustrative choices and edits. When several examples fit, pick a reproducible illustration while retaining the other licensed readings. A preferred order alone cannot invalidate a less frequent one. When meaning or structural context is missing, show what remains undecided. Stay within R34 for pragmatic interpretation.

For each draw, filter by inherited facts and protected edits. Use the [family weighting procedure](morphology-generation.md#2-draw-compatible-grammatical-patterns) on records that answer the same question. Use one compatible joint pattern or conditional distribution at a time. Avoid rewarding the same order twice through its derived properties. Fall back from a sparse condition to a broader compatible sample, then to reviewed examples. Record where a combination is extrapolated. If no candidate fits, identify the conflicting inputs. Preserve the accepted draft for comparison.

## Edits, inheritance and verification

* **Omission.** With an optional time phrase between two required constituents, remove the time phrase and reverse the remaining two. Verify that an intended precedence constraint survives. Repeat with an admitted unexpressed argument, a forbidden omission and an incomplete assignment. The last case must stay unresolved when the missing evidence could change the result.
* **Finite position.** In an illustrative [German pattern](https://grammis.ids-mannheim.de/systematische-grammatik/1241), compare *Am Montag hat sie das Buch gelesen* and *dass sie am Montag das Buch gelesen hat*. The two words *am Montag* fill one initial unit in the first example. Track the finite auxiliary and the participle separately. Check an expanded initial phrase too.
* **Roles and forms.** Reverse giver and recipient while keeping the gift fixed. Test a new [borrowed name](roadmap.md#personal-names), an unknown participant, a pronoun, a phrase and a separated expression. Repeat with identical spoken forms and two readings. Reject an unlicensed role swap even when the sequence of words is unchanged.
* **Agreement.** Use the [existing Hindi cases](../../Tests/LingvaKitTests/ClauseAgreementTests.swift) and [Basque checks](toolkit-review/Acceptance.swift). Change one controller at a time. Preserve a correct order when agreement fails and correct agreement when order fails. Test both detailed and whole-word coverage.
* **Linked clauses.** Compare “the guard who saw Mira” and “the guard Mira spoke to.” Identify the head and its role inside each clause. A missing participant in the second clause may be linked to the head, independently recoverable or unknown. Check the actual strategy before accepting a gap. Reverse participant continuity and event timing independently in a clause chain.
* **Historical change.** Change the order of one construction on one branch. Recheck affected forms, clitic placement, pronunciation boundaries and examples. Keep a sibling and unrelated constructions stable. Add a later target and complete an earlier stage without overwriting established history. Reopen, regenerate and compare identities, constraints and protected examples.

## Toolkit boundaries before implementation

[Pattern declarations](../lingvakit/construction-declarations.md), [assignments](../lingvakit/construction-checks.md), [mixed agreement](../lingvakit/mixed-agreement.md) and [saved constructions](../lingvakit/saved-constructions.md) cover important checks on supplied readings. Record which parts of each generated example those checks can actually establish.

| Existing boundary | Evidence required before relying on broader behavior |
| --- | --- |
| [Slots](../../LingvaKit/Models/Grammar/ClauseStructure+ConstructionDeclarations.swift) accept words, specified entries and phrases. A [reading](../../LingvaKit/Models/Grammar/ClauseReading.swift) can contain several clauses. | Demonstrate a checked link between clauses, its function, any shared participant and a rejection when the wrong clause is selected. Mere coexistence proves none of these. |
| A slot name cannot enforce a predicate sense. Pattern checks can leave other relations unconstrained. | Verify that the selected sense licenses the complete argument pattern, including extra relations and distinct occurrences addressing the same material. |
| Precedence applies to all overt words in a slot. | Test any adjacency, field boundaries or interleaving needed by the pattern. Reject spurious orders that satisfy precedence alone. |
| [Clause agreement](../../LingvaKit/Models/Grammar/ClauseStructure+Agreement.swift) selects a controller for the predicate word. Existing auxiliary comparisons supply their own bindings. | Demonstrate independent controller and target bindings for each required comparison, including changes to only one participant. |

Resolve these checks against concrete generated examples before proposing any public API or storage changes. Log unsupported constructions as gaps. Do not silently flatten them or claim a complete target while a required distinction remains unchecked.
