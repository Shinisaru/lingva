# Step 6.6 · Generate word formation and morphology

**31 December 2026.** The Product Manager approved productive compounding from the outset under [R66](requirements.md#approved-scope-from-the-project-owner) and [D102](architecture.md#decision-register). The profile procedure below is a design proposal informed by the [linguistic review and quantitative checks](morphology-research.md). It grants no implementation approval.

## What the author sees

Start automatically. Show what speakers actually do with a few invented examples. For example, “People often form names for occupations by adding *-an*. They usually put the material or purpose before the name of an object. They mark a group of objects with a separate word.” Use examples from the generated variety and explain exceptions where they arise.

Allow broad requests such as “more compounds,” “shorter words with separate grammar words,” or “keep the past tense ending.” Show the original and revised examples, which families of words would change, and which protected entries conflict. Offer deeper controls by function, class and individual pattern. No compulsory typology quiz. Changing a preference preserves unrelated words, grammatical distinctions and individual overrides under R39.

## What the profile contains

Generate a persistent set of preferences and reusable rules once for each required starting ancestor. Descendants inherit that set subject to ordered changes. Keep each preference separate from what the language permits and what it requires.

| Question | What the profile records |
| --- | --- |
| What kind of word can this base produce? | Locally defined classes, eligible senses and subclasses, free or bound bases, combining forms, preferred patterns and known exclusions. |
| How can speakers name a new concept? | Relative preferences for independent words, derivation, compounds and phrases by meaning and domain. Also check existing senses under R63. |
| Which grammatical distinctions apply here? | Local categories, values, compatible combinations, scope, optionality and controller supplied by the grammar under R36. No automatic assumption of nouns with plurals, verbs with tense or obligatory marking. |
| How is each distinction expressed? | Separate words, clitics, affixes, changes to the stem, repetition, tone or explicit zero. Allow mixed strategies and multiple markers. Track grammatical membership and pronunciation host separately. |
| How much does one marker express? | For example, an ending can mark both case and number. Keep this independent of how many categories can occur in one word or where the ending attaches. |
| What is regular? | Productive patterns, restrictions on new uses, context-dependent variants, class membership, competing options and explicit lexical exceptions. Distinguish a surviving historical form from a pattern speakers still use. |

The [research comparison](morphology-research.md#which-grammatical-decisions-belong-together) explains why these dimensions stay distinct. Each pattern names its input stage, required classes and senses, conditions, ordered operations, resulting class, meaning or grammatical effects, and alternative outputs. Preserve local IDs, source versions, observations, weights, manual edits and the stage at which the pattern applies. Keep language-specific examples separate from generic operations.

## How to generate a profile

### 1. Coordinate the vocabulary and grammar

Work together with [Step 6.5](ancestral-roots-generation.md) and the [Step 6.7 category selection proposal](category-selection.md). Before fixing forms, establish the applicable meanings, local word classes, selected grammatical distinctions and broad sentence structure. Grammar supplies required distinctions. Morphology proposes realizations and tells grammar when a separate word or a construction is needed. Leave undecided grammar as an explicit dependency. Never infer absence from an unfilled slot.

Choose basic word patterns jointly with the [root profile](root-length-research.md). For instance, a stem needing an obligatory ending must work with that ending. A root whose consonants are distributed through a vowel pattern needs a licensed template. Require at least one usable form per selected base. Recheck affected items after resolving a dependency. The planning order does not require the engine to finish the dictionary first.

### 2. Draw compatible grammatical patterns

1. Apply protected choices and inherited evidence. Establish which constructions need marking, for which classes and in what contexts. A feature can apply without an audible marker. A language may also convey the idea without using that grammatical category.
2. Select small groups of related observations. For example, if both noun plural and verbal tense or aspect have a dominant affix direction, use [joint direction evidence](morphology-research.md#do-noun-and-verb-markers-favor-the-same-side). Select the presence and type of marking before its direction. A language can use noun prefixes and verb suffixes.
3. For an eligible group, give each reference family total weight one divided among its eligible descriptions. Sum weights for identical outcomes. Apply explicit preferences, remove conflicts and normalize over compatible choices. Use stable IDs to order choices. Missing or unknown cells contribute no evidence for that group. Do not equate different survey definitions or count overlapping observations twice.
4. Condition each subsequent group on established shared properties. If there are no comparable rows, drop optional conditioning detail first, then consult broader reviewed examples. Preserve hard constraints. Where evidence still runs out, label a compatible proposal as an extrapolation. Report a conflict if no licensed result exists.
5. Choose concrete patterns within the selected tendencies. Specify which forms can co-occur, marker order, conditions for changing form, the effect of neighboring sounds and the pronunciation host. A suffix preference imposes no requirement to derive occupations with a suffix. Treat a typological description such as “mostly suffixing” as a summary of the generated rules.

### 3. Choose how to express meanings

Start with the complete applicable vocabulary under R64. Reuse an existing expression when its sense and the reviewed grouping support it. For the remaining needs, use [WOLD observations](morphology-research.md#does-the-language-add-information-beyond-the-prompt) to help choose a strategy, subject to the language's actual resources.

- For the initial estimate, give each observed language and prompt one vote divided among its distinct word alternatives, then balance by family. Prefer direct sense matches. Back off to the same category and field, then category, then the wider sample. Check proposed alternatives against the actual local sense. Start calibration with the subset lacking evidence of borrowing and compare with the full sample. Only the contact history can introduce a loan.
- For a new ancestor, trial a coherent preference vector drawn once from a compatible reference vocabulary, sampling families first. Carry over tendencies, never the source words. For a populated stage, estimate the relative preference for each strategy from other independent examples. Compare observed to expected totals with smoothing as in the research replay. Keep the saved profile for sparse additions. Repeatedly learning from the generator's own outputs would amplify chance differences.
- Combine the prompt estimate with the local preference and author adjustment, then normalize over **licensed strategies**. Discount sparse evidence toward broader observations. A zero in a sample is insufficient to prohibit a formation. An unanalyzed item suggests an independent lexical solution. Partial transparency is a property of the evidence. It does not license inventing an unknown part or a lost history.
- Choose a strategy before choosing a rule and its inputs. This avoids favoring compounds merely because many pairs are possible. Rank actual candidates by semantic fit, class, local productivity and legal realization. Preserve applicable alternatives. The [comparison](morphology-research.md) supports conditioning on meaning and local practice. Choice of analogue, smoothing strength and rates for fictional languages still need calibration.
- Generate only the constructions needed for the applicable meanings, their building blocks and illustrative checks. Never enumerate all pairs of entries or require the target proportions exactly. A missing input can be supplied as an additional appropriate base. Track active dependencies, reject cycles and bound retries. Try another permitted strategy or report the gap when a required formation fails.

### 4. Build words

**Derivation** creates a related entry from one direct base under [D36](derivation-proposal.md). For example, one pattern can name the person who performs an action. Define its eligible input senses and output meaning. Demonstrate use on another eligible verb and rejection on an incompatible one. A word with the right ending alone is insufficient evidence.

**Compounding** combines multiple bases into one entry. Select a relation such as content, purpose, material or participant before ordering the parts. Record ordered component occurrences and their senses, grouping, any connecting material, the resulting meaning, grammatical class and where inflection applies. Specify which part, if any, determines the kind of thing named. [German compounds](https://grammis.ids-mannheim.de/systematische-grammatik/592) include both a hatbox, which is a box, and a bird named for a red throat. The result need not name a subtype of either part.

Use nested structures when a component is already a compound or a derivative. [German examples](https://grammis.ids-mannheim.de/systematische-grammatik/1338) include a term for a teacher of Armenian. Preserve a proposed grouping as a unit and keep competing analyses separate. Reject cycles across derivations and compounds together. Repeated use of a component in separate positions is possible. Keep phrases and [multiword expressions](../lingvakit/multiword-expressions.md) distinct from single lexical compounds regardless of spelling.

**Inflection** produces forms of the same entry. Build the cells required by the local grammar. Reuse the [R35 distinctions](paradigm-cells-proposal.md) for missing information, a known cell of unknown form and an unavailable form. Verify order, linked expressions, conditions and exceptions. Preserve shared forms across cells, additional variants and explicit replacements. A zero marker, a missing analysis and a tone-only marker give different evidence.

| Operation | Necessary evidence in a proposed rule |
| --- | --- |
| Affix or connecting material | Attachment site, compatible neighbors, position relative to other markers and permitted sound adjustments. Both prefixes and suffixes in one language do not establish a paired marker. |
| Infix | A defined anchor in the input stem, such as after the first onset. Resolve stress or syllable dependencies before using them. Reject circular dependence on the result. |
| Repetition | Identify the source, full or partial extent, placement and permitted differences. Track source and copied segments separately. Ordinary repetition of a phrase gives no copying rule. |
| Stem alternation or root pattern | Identify the input class, changing positions and preserved material. License specific root and pattern pairings. A root need not fill every available pattern. |
| Tone or stress | Require the applicable local contrasts, the unit carrying the change and its relationship to lexical prosody. A change in pronunciation alone cannot establish grammatical function. |
| Separate word or clitic | Keep syntactic position, grammatical role, host and actual realization available for clause and phrase checks. |

These are proposed rule requirements. The table defines what must be verified before an operation can be generated. It does not promise that every mechanism is supported by the current package.

### 5. Realize, preserve and evolve

Apply operations in the order specified by the construction. Keep the input and result of each step. Test the full underlying word with [phonotactics](phonotactics-generation.md), [prosody](stress-tone-generation.md) and [pronunciation](pronunciation-generation.md), including new boundaries. Preserve the underlying sources when rules obscure them. If a form cannot be realized, try a licensed variant or a different compatible construction. Never silently change protected roots, categories or sound rules.

Record the profile and generated choices under D72, using stable separate seeds for stage, pattern and item. Persist which entries rely on each rule. A local regeneration previews affected outputs and preserves everything unrelated. When a rule is lost in a daughter language, words made with it may survive. The [Selice Romani analysis](https://wold.clld.org/vocabulary/9) illustrates a historical compound whose first part no longer has a regular relationship to its source. Preserve origin separately from current analysis and productive use.

## Worked example and acceptance checks

In an invented ancestor, *mel* means a spell, *tanu* a book and *siv* to teach. An agent suffix *-an* yields *sivan*, a teacher. A content compound *mel-tanu* names a book containing spells. A different relation is needed for a book about spells or one enchanted by a spell. The form *mel-sivan* needs a rule permitting the subject taught as the first component. A plural ending *-i* on *mel-tanu-i* marks several books. Hyphens show analysis only.

1. Reproduce this example with explicit sources for every part. Keep the derived entry, the compound and its plural distinct. Verify that changing the scope of *-an* can affect teachers without changing books.
2. Compare two groupings of three bases, such as a maker of spellbooks and an enchanted maker of books. Reject a grouping whose intended relation has no rule. Reject a cycle crossing a derived entry and a compound, and preserve a legitimate shared base.
3. Check one language with little inflection and productive compounds, another with bundled endings, and a third with plural prefixes and tense suffixes. Include restricted classes, a separate plural word, copy and stem changes, a missing obligatory base and a conflicting protected edit. A rule must succeed on a fresh eligible input and fail on an ineligible one.
4. Reopen the extinct stage for the [grimoire](ancestral-roots-generation.md#complete-an-ancestral-language). Distinguish an old compound from a newly coined one and an old text from a later copy. Preserve any previous loss of productivity and descendant outcomes. Only an accepted update can alter existing descendants.
5. Replay identical seeds before and after reload, reversed catalogue order and addition of a sibling. Check unchanged selections and authored overrides. Compare requested and achieved distributions across seeds and record why exclusions changed them. Keep held-out linguistic examples separate from calibration data.

## Package boundary

LingvaKit currently supports [single-base links](../lingvakit/derivations.md), [marker checks](realization-rules-proposal.md), [exceptions](realization-exceptions-proposal.md) and [saved morphology](../lingvakit/saved-morphology.md). These checks cannot alone prove the productivity, ordering, copying, prosodic changes or nested structure described here. Plan the required public interfaces, diagnostics, versioned storage, old-file behavior and validation separately before implementation. Preserve the single-base contract and existing entries with unanalyzed forms. Keep generic construction logic independent of the questionnaire and of language-specific data.
