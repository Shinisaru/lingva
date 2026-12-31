# Product roadmap and design backlog

The project’s end goal is English-to-fictional-language translation for use in other projects (R30). The Product Manager accepted the language-modeling toolkit under R29 on 30 December 2026. [Approved scope](requirements.md#approved-scope-from-the-project-owner)

| Milestone | Workstream | Scope |
| --- | --- | --- |
| M1 | General linguistic modeling framework | Design and build Swift representations capable of describing linguistic structure across spoken languages and their written forms. Use documented analyses of diverse languages to drive the model and its tests. |
| M2 | Grammatical model | Build the grammar model on the framework. Define how it represents and relates grammatical units, patterns, features, and exceptions. |
| M3 | Common-word dictionary · postponed | Preserve the shared concept list and its verification as reference material. The list contributes to the Step 6.5 reference catalogue under R61. |
| M4 | Language inheritance and dialects · transformations postponed | Describing related varieties and their relationships belongs to the toolkit. Recording lexical borrowing is a proposed modeling follow-up. Revisit transformations that produce derived varieties after toolkit acceptance. [Borrowing provenance](#borrowing-provenance) |
| M5 | Generation · design in progress | Generate languages that the English translator can use. [Generation notes](#language-generation) |
| M6 | Native macOS configuration UI · cancelled | The Product Manager cancelled the app. Its build and integration tasks are retired. |

Aldisch's status as the first reference language remains open. See [requirements](requirements.md).

## Modeling toolkit roadmap

The [verified baseline](status.md) covers supplied word and clause descriptions, writing and integrated configuration (D23–D26). The Product Manager has approved [lexeme-based morphology and the grammatical catalog, D27–D36](architecture.md#decision-register). The independent reviews cleared `2784d49`. The [I04 acceptance record](toolkit-acceptance.md) closes the 33 toolkit tasks and lists the remaining boundaries.

**[Developer handoff and task dependencies](toolkit-implementation-roadmap.md).** Batches 0 and 1, [M01 paradigm cells](paradigm-cells-proposal.md), [M02 realization rules](realization-rules-proposal.md) and [M03 additional and replacement forms](realization-exceptions-proposal.md) are integrated. The [four integrated assignments](toolkit-implementation-roadmap.md#independent-assignments-during-m04) cover [single-base derivation](../lingvakit/derivations.md), [whole forms](../lingvakit/whole-form-coverage.md), [construction declarations](../lingvakit/construction-declarations.md) and [direct spelling links](../lingvakit/spelling-alignment.md). The [following round](toolkit-implementation-roadmap.md#independent-assignments-during-m05) delivered version 26 morphology storage and in-memory checks for whole forms, sentence patterns and spelling conventions. The [schema 27 assignments](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-27) added schema 27 whole-form storage, mixed-reading agreement, explicit multiword expressions and spelling checks through readings. The [schema 28 assignments](toolkit-implementation-roadmap.md#parallel-assignments-for-schema-28) delivered sentence pattern storage, mixed expression uses, event meaning on detailed readings and dictionary lookup using existing records. The [schema 29 round](schema29-parallel-handoff.md) delivered spelling storage, mixed event meanings, negation and obligation, and register and politeness. The [schema 30 round](schema30-parallel-handoff.md) delivered storage of expressions and event bindings, mixed scope, primary speech acts and dictionary access to spelling evidence. The [schema 31 round](schema31-parallel-handoff.md) delivered scope and speech act storage, an optional language alias, reusable usage restrictions, nested families and dictionary expression lookup. The [schema 32 round](schema32-parallel-handoff.md) delivered usage persistence, a public client for two varieties, family splits and reassembly, and dictionary inspection of usage restrictions. The [schema 33 round](schema33-parallel-handoff.md) delivered family storage, the integrated saved usage workflow, performance measurements and automatic access to saved dictionary links. The [stabilization round](stabilization-parallel-handoff.md) delivered schema version validation, two in-memory indexes, and performance and memory measurements before independent acceptance reviews. Compounds have a separate [follow-up](toolkit-implementation-roadmap.md#compounding-follow-up).

| Order | Work | What a supplied example should demonstrate |
| --- | --- | --- |
| 0 | Baseline and contracts | Preserve a Swift client and existing files. Reserve an independent language example. Agree on identity and configuration compatibility. |
| 1 | Grammatical categories | Describe the categories shared by morphology and syntax, including number, case, person, tense, aspect, mood and voice. Apply D28–D32, including [saved grammatical rules](catalog-persistence-proposal.md). Use the [approved inventory](catalog-research.md) and demonstrate a documented category outside it. Preserve local IDs and rules. Compare English *we* with [Lavukaleve](https://wals.info/chapter/39) to distinguish number from inclusion of the listener. |
| 2 | Morphology | Apply D27 and D33–D36. Test *cats*, *mice*, unchanged plural *sheep*, and *went*. Preserve the distinct past and participle uses of *read*. Contrast inflection with derivation, retain the Welsh and Chintang phonology checks, and test a pattern outside English. |
| 3 | Whole forms in readings | Use *went* in a clause and reopen its spelling without inventing internal structure. Preserve full ownership checks for detailed readings. |
| 4 | Syntax | Describe how phrases and clauses constrain order, argument roles and agreement. Use *she runs* and *they run* to connect agreement to word forms, then retest the existing Hindi construction. |
| 5 | Expressions and meaning | Apply R33 to word senses and sentence meaning. Link *give up* to *gave it up*. Preserve the same event across active and passive clauses. Distinguish *must not leave* from *does not have to leave*. |
| 6 | Pragmatics | Apply R34. Describe how a language expresses respect and how a question such as *Could you close the door?* can serve as a request. Preserve unknown context. |
| 7 | Letter-based writing | Review existing writing support against R32. Check several letters representing one sound, silent letters and alternative spellings. Retain the linked Arabic and English examples. |
| 8 | Dictionary inspection | Bring entries, senses, forms and usage together as the language's dictionary. Keep the language's own entries distinct from the postponed M3 concept list. |
| 9 | Integrated validation | Author, save, reopen, inspect and validate linked descriptions across these areas. Check invalid references and unresolved choices. Include an independent language example, document coverage limits and present the results for Product Manager acceptance under R29. |

**Open design question.** Which lexical relationships are needed before generation? The [borrowing proposal](#borrowing-provenance) remains a candidate for later work alongside language history.

The [generation plan](#language-generation) begins with a complete abstract taxonomy of the fictional world. The English interpreter, vocabulary generation and transformations remain postponed.

## Borrowing provenance

**Deferred proposal.** Let an author record and inspect the origin of a loanword or a specific borrowed sense or form. This describes the word's history independently of the translator and of transformations that produce new varieties. This proposal concerns the record of an actual loan. Include [personal names](#personal-names) adopted into local use and preserve each stage of transmission. [Step 4](#step-4--language-contact) covers opportunities for influence.

1. **Define the record.** Attach each claim to the recipient variety's local word entry, with a sense or form reference when the claim is that specific. Distinguish the immediate donor from earlier sources. Keep the citation and locator for a documented claim, and identify an authored assertion for a fictional history. Preserve uncertainty, competing accounts, and unknown donors. Use scoped IDs for a donor stored in LingvaKit or a cited description for an external donor. [World Loanword Database terminology](https://wold.clld.org/terms)
2. **Load, save, and inspect it.** Add optional borrowing records to the recipient's language description. Validate recipient references against its word structure and resolve in-configuration donor references against the loaded collection. Report invalid IDs at their file fields. Support querying the claims for a word by its local ID. Preserve older configuration loading and use the minimum writable schema for files without borrowing records.
3. **Verify the distinctions.** Use the documented Indonesian *presidén* example to preserve Dutch *president* as the direct source and Latin *praesidens* as an earlier origin. Use the documented Bezhta chili-pepper example to keep a proposed earlier source while the immediate donor stays unknown. Save and reopen both cases. Add checks for a dangling donor reference, a cited external donor, and an unrelated word with the same spelling. [Haspelmath and Tadmor, §6.1](https://api.pageplace.de/preview/DT0400.9783110218442_A15268471/preview-9783110218442_A15268471.pdf#page=38)

## Language generation

**Approved direction, 30 December 2026.** [R38–R41 and R45](requirements.md#approved-scope-from-the-project-owner) and [D72, D75, D76 and D80](architecture.md#decision-register) cover a complete, editable taxonomy of the fictional world. All varieties can appear in the taxonomy. Generate linguistic material for targets, required ancestors and any necessary donors.

### Generator library and command-line interface

**Package structure and CLI scope approved, 31 December 2026.** [R84](requirements.md#approved-scope-from-the-project-owner) and [D121](architecture.md#decision-register) add a generator library and a command-line executable to the existing Swift package. Each step and substep can be run individually without an interactive wizard. The [Swift API proposal](generator-api-proposal.md) covers individual operations, review and saving. The [shared family update policy](generator-api-proposal.md#shared-family-changes) is approved under R87 and D125. The detailed Swift interface remains proposed. The following delivery sequence is proposed.

1. Expose project creation, seeded generation, inspection and saving through `LingvaGenerator`. Start with a small taxonomy that can be saved as a draft [project archive](#step-85--saving-and-output) and reopened. Extend the same operations as later generation stages become available.
2. Use one command pattern for steps and substeps. For example, `lingva run 6 project.lingva` requests the ancestor step and `lingva run 6.1.2 project.lingva` requests only consonant selection. The name and syntax are illustrative. If a prerequisite is missing, report the library diagnostic. Leave guided interaction to the [agent questionnaire](#agent-authoring-through-mcp).
3. Exercise the same seed, inputs and edits through a Swift client and the executable. Compare the reopened projects, diagnostics and exported configurations. Check that running one substep preserves unrelated choices and reports affected later results under R39. Verify that pending repairs survive command invocations and require explicit author review under R82. Verify that a client using only LingvaKit can load an exported language independently.

#### Proposed first development milestone

The [implementation roadmap](generator-implementation-roadmap.md) covers eight milestones. Use the [parallel schedule](generator-delivery-plan.md#parallel-schedule), [first developer handoff](generator-first-handoff.md) and [linguistic release inventory](generator-mechanism-coverage.md) with the [planning decisions](generator-planning-decisions.md), [Step 1 API and archive plan](generator-api-plan.md), [statistical trials](generator-calibration.md) and [LingvaKit audit](generator-capability-audit.md). The Product Manager has settled the main product choices under D126–D132. The detailed implementation plan remains proposed.

Demonstrate the same seeded Step 1 result through Swift and the CLI. Name two sources, leave a third unnamed, inspect the generated families and isolates, save a draft with no finalized languages, reopen it and regenerate one source while preserving the other two. Repeat with no sources and check the single default run. No later language features are required for this demonstration.

Before parallel handoff, settle the small shared interface for project identity, seed and variant, Step 1 input and output, draft storage and diagnostics. Use ZIPFoundation for compression under D128. Verify a compatible release and isolate the dependency to the generator target. Supply shared fixtures and package targets once so developers can test against the same starting point.

| Proposed assignment | Independent evidence |
| --- | --- |
| Project state and deterministic generation | Verify stable identities, repeatable seeds and isolation between sources. |
| Step 1 families and isolates | Exercise named and unnamed sources, overrides and selective regeneration using fixed inputs. |
| Draft archive | Save and reopen a fixture with no finalized languages. Reject corrupted input and preserve the previous archive after a failed write. |
| CLI and public client | Run Step 1 through the agreed library interface with a fixture implementation. Check diagnostics, output and exit status. |

Run the combined demonstration against the real implementations after integration. The full translation profile, vocabulary data and extensions for later linguistic steps have separate milestones.

### World taxonomy

The engine can generate Steps 1–3 in one pass. Authors can supply preferences up front or review the draft afterwards. No map, population figures or historical timeline are required.

| Step | What the engine generates | Optional author controls |
| --- | --- | --- |
| 1 · Families | All language families and isolates. | Define and name sources before generation, specify families or adjust the generated set. |
| 2 · Branches | Recursive subdivisions of varying depths. An isolate needs no invented relatives. | Edit, preserve or regenerate selected branches. |
| 3 · Languages and dialects | Languages, dialect groups, dialects and neighbourhoods. Generate population and geography within this step. | Override population, geographic pattern or subdivision count at any level. Edit neighbours, rename placeholders or regenerate selected parts. |

**Optional sources in Step 1.** Under [R45](requirements.md#approved-scope-from-the-project-owner), the engine runs family generation once by default or once for each source the author specifies. Authors can name each group in advance, for example *Humans and Halflings* or *Elves*. Show each group’s families and isolates under that name, using an editable placeholder for unnamed groups. The remaining steps operate on the combined world taxonomy as usual. Under R88 let authors adjust [map breadth](generator-calibration.md#interpolate-the-count) between Compact and Wider, or set exact counts. Under R90 keep extra extinct side branches optional. Retain the ancestral stages of mapped lineages.

**Proposed check.** Name two sources and leave a third unnamed. Verify that Step 1 runs three times and shows each result under the correct name or placeholder. Rename the third group and confirm its members stay the same. Sharing a source creates no ancestry links. With no sources specified, verify the original single run.

A placeholder such as *Dialect AKJ* can acquire a name later. Changing a label preserves the variety’s links. Keep compatible manual edits when regenerating part of the tree. If a change affects later results, show its impact before replacing them.

**Population and geography in Step 3.** Give each language a relative population size. Each subdivision receives a share of its parent’s speakers. The geographic patterns below guide a seeded choice. They are illustrative generation preferences, not fixed predictions about real languages.

| Pattern | Influence on generation |
| --- | --- |
| Compact | Favour fewer subdivisions and greater similarity. |
| Continuous | Favour gradual differences between neighbours. |
| Mountainous | Allow more isolated groups and subdivisions. |
| Archipelago | Favour distinct groups with less interaction between islands. |
| Dispersed | Allow greater differences between separated communities. |

For example, one generated language might have a continuous region with 55% of its speakers and three dialects, a mountainous region with 30% and four dialects, and a compact region with 15% and one dialect. An author can change the mountainous region without regenerating the others.

**Illustrative geography and genealogy.** In the simplified game example, Indo-European includes Germanic alongside Indo-Iranian, Italic, Balto-Slavic, Hellenic, Celtic, Albanoid and Armenian. Within Germanic, the map includes both North and West Germanic. The following excerpt shows only the West Germanic branches relevant to the example.

```text
West Germanic
├── North Sea Germanic
│   ├── Frisian
│   └── Low German
├── Low Franconian
└── High German
    ├── Upper German
    └── Central German
```

Low, Central and Upper German divide the target speaker population. Frisian and Low Franconian remain external neighbours. Each population share is relative to the parent population. A subgroup with 60% of a group containing 30% of the total represents 18% of the total. All three shares and their geographic patterns can be generated or edited during Step 3.

**Proposed checks.** Replaying the same version, seed, inputs and edits reproduces the map. Rerolling Upper German preserves unrelated Low German dialects. Flag invalid population totals, missing placements and links to removed neighbours. Accept an isolate with several dialects and unrelated neighbours. Every target must reuse existing identities for shared relatives and contacts.

### Step 4 · Language contact

**Approved for design, 30 December 2026.** [R44](requirements.md#approved-scope-from-the-project-owner) and [D79](architecture.md#decision-register) cover vocabulary, sounds and word formation. The result is a network of possible influences. No words, sound inventories or affixes have been generated yet.

1. Use the Step 3 neighbourhoods, isolation and relative populations to suggest contacts. Allow occasional distant contacts and contacts across families. Preserve the existing genealogy.
2. Record who can influence whom, whether influence is mutual, its strength and relevant areas such as trade or religion. Place earlier contacts relative to lineage splits without requiring calendar dates.
3. Let the author add, remove, edit or selectively regenerate contacts under [R39](requirements.md#approved-scope-from-the-project-owner). A contact can remain unused.
4. During Step 7, allow [exposure to new meanings](vocabulary-applicability.md#contact-and-new-meanings) under R86. Resolve individual borrowings against the relevant historical stages. A borrowed word may adapt to existing sounds or introduce a sound. Apply the same contact history to [personal names](#personal-names) when a community adopts them. A borrowed prefix or suffix may become available to form new words. Preserve the shared outcome when generating another descendant later.

**Proposed check.** Suppose a coastal community supplies a word for salt. If the common ancestor borrows it before a split, both descendants can inherit it. If one descendant borrows it after the split, its sibling should receive no automatic loan. Repeat with contact but no borrowing. The coastal community needs only the relevant donor material unless selected as a full target.

**Writing-system influence.** Use contacts to identify possible sources for [Step 8.1](#step-81--writing-and-spelling). Under R78 a variety can adopt or adapt another community’s letter-based writing system independently of spoken vocabulary. Also investigate borrowing individual conventions while keeping the local system. Wider script types remain deferred under R32.

### Targets and ancestral languages

**Approved direction, 30 December 2026.** [R42–R43](requirements.md#approved-scope-from-the-project-owner) and [D77–D78](architecture.md#decision-register) cover target selection, partial ancestors and the principle of linguistic evolution. The sequence below identifies the work still under discussion.

| Step | Scope | Status |
| --- | --- | --- |
| 4 · Contact | [Map possible influences](#step-4--language-contact) before generating any linguistic content. | Approved for design |
| 5 · Targets | [Choose targets explicitly](#step-5--targets). Identify the ancestors shared by related targets. | Approved for design |
| 6 · Ancestors | Establish the shared foundation for the selected lineages. Leave unselected branches as taxonomy alone unless their material is needed for inheritance or borrowing. | Approved for design |
| 7 · Evolution | Apply shared changes once before a split and allow independent changes afterwards. A single lineage can pass through several historical stages. | [Chronology](#step-71--chronology), [ordered changes](#step-72--generating-changes), [evolutionary intensity](#step-73--evolutionary-intensity), [sound change controls](#step-74--historical-sound-changes), [vocabulary changes](#step-75--historical-vocabulary-changes) and [contact effects](#step-79--borrowing-and-language-contact) approved. Frequency presets and the choice of individual loans remain open. |
| 8 · Completion, validation and output | Complete and check the selected descriptions, preserve their shared history and prepare links for future translation. | [Writing controls](#step-81--writing-and-spelling), [name scope](#personal-names), [usage guidance](#step-83--registers-politeness-and-social-usage), [repair workflow](#step-84--validation-and-completeness) and [project archive](#step-85--saving-and-output) approved. |

#### Step 5 · Targets

The author can select related or unrelated targets, including [ancestral stages](ancestral-roots-generation.md#complete-an-ancestral-language) even after extinction under R65. For a language with multiple dialects, offer one, several or all dialects. Never preselect the most widely spoken dialect or create a standard variety automatically. Only selected targets receive full descriptions.

**Proposed check.** Select two of eight dialects. Leave the other six on the map with only the material needed for inheritance or contact. Edit one selected dialect, then add a third target. Reuse the shared history up to each split and verify that both earlier descriptions, including the edit, remain unchanged.

#### Step 6 · Ancestral phonology

Under [R46](requirements.md#approved-scope-from-the-project-owner), generate a sound system automatically for the starting ancestor of each required lineage. Authors may supply preferences such as long vowels or consonant clusters and edit the result. [R47](requirements.md#approved-scope-from-the-project-owner) lets authors choose how often unusual patterns appear. The default favours a little more variety than the reference sample.

The [inventory research](sound-inventory-research.md) proposes selecting related groups of sounds together, allowing gaps and adjusting how often uncommon patterns occur. The exact algorithm and calibration remain open. See the [guided choice](sound-inventory-research.md#a-guided-choice) for an example that assumes basic linguistic knowledge.

**Step 6.1.1 · Consonant inventory size.** Under [R48](requirements.md#approved-scope-from-the-project-owner), choose an approximate range automatically or use the author's preference. Show the [observed frequencies and example edit](sound-inventory-research.md#editing-a-consonant-inventory). Crossing a boundary through a manual edit must not trigger automatic additions or removals elsewhere. Retain compatible edits under R39.

**Step 6.1.2 · Consonant selection.** [R49](requirements.md#approved-scope-from-the-project-owner) allows the engine to combine a stop pattern from one language with a fricative pattern from another. It can therefore produce an inventory absent from the source sample. [R50](requirements.md#approved-scope-from-the-project-owner) separately controls [combinations unseen within one group](sound-inventory-research.md#an-unseen-combination-within-one-group).

**May a consonant group contain a combination missing from the reference sample?**

| Setting | What the engine generates |
| --- | --- |
| ⭐ Disallow (default) | Each group uses a documented pattern. |
| Allow | An unseen but plausible pattern may appear. All groups may still use documented patterns. |
| Require | At least one group must contain an unseen but plausible pattern. |

**Proposed checks.** Keep Disallow in force even at the highest R47 variety setting. Verify that Require cannot be satisfied solely by combining familiar groups into an unfamiliar whole. Show which group satisfies Require. If the author's fixed choices make the requirement impossible, explain the conflict and offer alternatives without overriding manual edits or silently relaxing the setting.

**Step 6.1.3 · Vowel inventory.** [R51](requirements.md#approved-scope-from-the-project-owner) carries the same controls over to vowels. Choose a flexible range of basic vowel qualities, offer weighted selection and manual edits, and show comparisons with real languages. The [survey](sound-inventory-research.md#how-many-sounds) found 2–4 qualities in 93 of 564 languages (16.5%), 5–6 in 287 (50.9%) and 7–14 in 184 (32.6%). The variety setting gives less frequent patterns a modest boost by default. Unseen combinations default to Disallow. Both settings can differ from the consonant settings.

**Proposed checks.** Require an unseen vowel combination while disallowing unseen consonant combinations. Verify that neither inventory satisfies the other’s requirement. Edit a vowel and keep the consonant choices intact. Show both counts when five basic qualities and three corresponding long vowels distinguish eight vowel phonemes. Keep the selected basic set unchanged when adding long counterparts.

**Step 6.1.4 · Vowel selection.** Under [R52](requirements.md#approved-scope-from-the-project-owner), select the complete set of basic vowel qualities together. For example, a reference containing /i e a o u/ plus long counterparts matches the five basic qualities. A reference with an additional /ə/ has six qualities and cannot establish a five-quality match. Check that attested subsets alone never qualify the full set as documented.

**Step 6.1.5 · Vowel length.** Under [R53](requirements.md#approved-scope-from-the-project-owner), offer Automatic, None, Partial and Complete. Automatic chooses a weighted pattern for the selected qualities. Let authors edit the result and explain how coverage changes. Show [observed frequencies](sound-inventory-research.md#vowel-length-in-a-five-quality-sample) with the sample they describe.

**Proposed check.** Start with /a e i o u/. Adding long counterparts for /a i u/ gives partial coverage. Adding the remaining two gives complete coverage. Removing them all gives no contrast. The five basic qualities remain the same throughout. No contrast still permits speakers to stretch a vowel for emphasis.

**Step 6.1.7 · Nasal vowels.** Under [R54](requirements.md#approved-scope-from-the-project-owner), offer Automatic, None, Partial and Complete with individual edits. Show [survey guidance](sound-inventory-research.md#how-many-sounds) and distinguish meaning changes from predictable pronunciation.

**Proposed checks.** Start with /a e i o u/ and add /ã ĩ ũ/. Report partial coverage and five basic qualities. Adding /aː/ must not force /ãː/. Allow the author to add or remove /ãː/ independently. Nasal pronunciation that occurs predictably before /n/ must not change the inventory count.

**Step 6.1.8 · Diphthong inventory size.** Under [R55](requirements.md#approved-scope-from-the-project-owner), offer Automatic, None (0), Small (1–2), Medium (3–5) and Large (6 or more) with individual edits. Count distinct movements treated as single vowel phonemes. Keep length and nasal variants separate from the movement count. [Research and sensitivity checks](diphthong-inventory-research.md) support these authoring ranges. The automatic probability of None remains open.

**Step 6.1.9 · Diphthong endpoints.** Under [R56](requirements.md#approved-scope-from-the-project-owner), allow either endpoint to be absent as a standalone vowel. For example, adding /aɪ/ and /aʊ/ to an inventory without independent /a/ should add two movements and leave the basic vowel set unchanged.

**Step 6.1.10 · Diphthong selection.** Under [R57](requirements.md#approved-scope-from-the-project-owner), start with a documented set and allow the engine to adapt it using evidence about which movements occur together. Show authors how an edit affects the size and whether the complete set appears in the sample. Keep the controls for consonants and basic vowels unchanged.

**Proposed check.** Start with /ai, au/. Adding /oi/ gives a documented trio. Adding /eu/ instead gives a trio found only within [larger sets](diphthong-inventory-research.md#how-often-do-complete-sets-recur). Of these two candidates, Disallow admits only the first, Allow admits either and Require admits only the second. Changing the order of the list or adding a nasal variant leaves the comparison unchanged.

**Step 6.2 · Phonotactics.** The [generation specification](phonotactics-generation.md) covers syllable structure, combinations within and across syllables, preferences, edits, inheritance and acceptance checks. Two linguists compared [source evidence](phonotactics-research.md). Under [R58](requirements.md#approved-scope-from-the-project-owner), extend [position and boundary checks](phonotactics-generation.md#approved-boundary-scope) before the first generator. Plan the public API, storage and compatibility checks before implementation.

**Step 6.3 · Stress and tone.** Under [R59](requirements.md#approved-scope-from-the-project-owner), generate word stress and lexical tone, separately or together. The [generation specification](stress-tone-generation.md) proposes controls and checks based on the [research](stress-tone-research.md). Automatic word-level pitch accent is a [nice-to-have](phonology-follow-up-roadmap.md#postponed-tasks).

**Step 6.4 · Pronunciation rules.** The [generation specification](pronunciation-generation.md) starts with contextual word rules and verifies them on generated forms and phrases as they become available. Two linguists compared [research and controls](pronunciation-research.md). Under [R60](requirements.md#approved-scope-from-the-project-owner), show one recommended pronunciation and retain all licensed alternatives.

**Step 6.5 · Shared roots and meanings.** [R61–R65](requirements.md#approved-scope-from-the-project-owner) approve a [reference catalogue of 1,317 comparison IDs](ancestral-roots-research.md#wider-coverage-review) and a [statistical root structure profile](root-length-research.md) per starting ancestor. The [generation proposal](ancestral-roots-generation.md) covers generating all vocabulary applicable to the culture and period, checking additions and validating each root in a word. The [approved applicability policy](vocabulary-applicability.md#approved-direction) uses editable everyday defaults automatically and allows contact to introduce new meanings under R85–R86. Apply [linguistically reviewed CLICS patterns](clics-review.md) to shared expressions while preserving distinct meanings.

**Step 6.6 · Word formation and morphology.** [R66](requirements.md#approved-scope-from-the-project-owner) and [D102](architecture.md#decision-register) approve productive compounds from the outset. The [profile proposal](morphology-generation.md) coordinates reusable word-formation patterns and grammatical marking with Step 6.5 before forms are fixed. The [research replay](morphology-research.md) compares meaning-specific and language-specific evidence. Plan the package extensions separately before implementation.

**Step 6.7 · Grammatical categories.** The [selection proposal](category-selection.md) coordinates the vocabulary, morphology and basic syntax of each required ancestor. Generate related distinctions together and decide which words and constructions use them. The [research replay](category-selection-research.md) checks which choices help predict others across families. The approved catalog remains unchanged.

**Step 6.8 · Syntax.** Under [R67](requirements.md#approved-scope-from-the-project-owner) and [D103](architecture.md#decision-register), authors can [control syntax](syntax-generation.md#author-controls) at three levels, lock choices and regenerate the rest for ancestors and descendants. The [syntax proposal](syntax-generation.md) starts with reusable constructions for each ancestor, their participants and the allowed ways to express them. The [research](syntax-research.md) compares order, omission and clause linking across languages. Check the [toolkit boundaries](syntax-generation.md#toolkit-boundaries-before-implementation) before proposing package changes.

#### How much of an ancestor to generate

| When | Material |
| --- | --- |
| Before deriving descendants | The [R43 foundation](requirements.md#approved-scope-from-the-project-owner), including the full culturally and historically applicable vocabulary for each required starting ancestor under R64. For grammar, establish which distinctions exist, how they are generally expressed and the basic order of sentence elements. |
| When a descendant needs it | Add newly identified ancestral material at the appropriate stage. Supply further affixes, inflection tables, agreement rules, exceptions and constructions as needed. Make the additional ancestral material available to siblings without changing previously generated descendants. |
| When selected as a target | Complete the existing historical stage under R65, preserving author edits, previously established forms and descendant histories. Check the [Ancient Elvish grimoire](ancestral-roots-generation.md#complete-an-ancestral-language). |
| While partial | Writing, spelling and pragmatics can remain unspecified unless a descendant or a historical change depends on them. |

**Illustrative check.** An ancestor uses the noun *tak* and forms its plural *taki* with *-i*. In one descendant, *a* becomes *e* before *i* in the next syllable. Final vowels then disappear. The result is *tak* beside *tek*. Reversing the changes removes the conditioning vowel too early. Keep the ancestral plural and the order of changes even though the descendant has lost the suffix.

**Other proposed checks.** Generate two related targets together, then repeat by adding the second later. Verify that both use the same ancestral roots and that adding the second preserves the first. Change word order on one lineage without adding a taxonomic branch or altering its sibling. Leave an unrelated, unselected family unpopulated.

#### Step 7.1 · Chronology

**Approved for design, 31 December 2026.** Under [R68](requirements.md#approved-scope-from-the-project-owner) and [D104](architecture.md#decision-register), authors can generate a family with no dates and add dates to selected events later. Order changes that feed one another. Keep a split after the shared changes and before changes exclusive to its descendants. A borrowing requires an available donor form and contact with the recipient at the time of adoption.

**Proposed check.** Generate a sound change, a split and the borrowing of a personal name by one daughter after the split. Both daughters inherit the earlier change. Only the borrowing daughter receives the new name. Reopen the family and date the split alone. Then date the loan in the same year, retaining its position after the split. Verify that only the date annotations change. Try placing the loan before the borrowing daughter exists. Explain the conflict, preserve the accepted history and let the author correct the date or preview a separate historical edit.

#### Step 7.2 · Generating changes

**Approved for design, 31 December 2026.** Under [R69](requirements.md#approved-scope-from-the-project-owner) and [D105 as revised by D107](architecture.md#decision-register), generate statistically guided changes with separate intensity controls for sounds, vocabulary, morphology, syntax and borrowing. A branch can retain much of its inherited vocabulary while radically changing how it marks grammatical relations.

For each historical stage, consider changes that can operate on its existing forms, rules and contacts. Check the effect of each proposed change on later possibilities. In the *tak / taki* example above, a vowel contrast survives a suffix's disappearance. Test inherited words, a newly formed noun and a later loan separately. Extending an old alternation to new nouns requires a productive rule at the time they enter the language.

**Checks for major and partial changes**

* **A distinction retreats to a smaller class.** Model the broad reduction of English noun case marking while preserving personal pronoun contrasts such as *she* and *her*. Compare a subject and an object using *the teacher*, then use a pronoun. Check the ability to express both roles separately from how case marks them. [Historical morphology](https://www.cambridge.org/core/books/abs/new-cambridge-history-of-the-english-language/historical-morphology/80CE78044593F2221C48FD5242545103) · [Personal pronouns](https://dictionary.cambridge.org/grammar/british-grammar/personal-pronouns)
* **A form survives and a new pattern develops.** Keep an old Russian vocative such as *Боже!* as an individual survival. Separately model the newer optional colloquial shortening in *Маша → Маш!* Record which names and settings permit it. Test a new eligible name to distinguish the living pattern from a fixed expression. [Corbett, §4.1](https://www.smg.surrey.ac.uk/media/103110/determining-morphosyntactic-feature-values.pdf#page=13) · [Russian, noun morphology](https://www.coli.uni-saarland.de/tania/Slavic/topics%20selection/Russian.pdf#page=10)
* **A change is limited to one branch.** Give two sisters the same inherited system. On one branch, restrict a rule to particular contexts and later retain only a handful of forms. Confirm that the other branch keeps its original rule. Reopen the intermediate stage and inspect the restrictions before the later loss.

#### Step 7.3 · Evolutionary intensity

**Direction approved, 31 December 2026.** [R69](requirements.md#approved-scope-from-the-project-owner) and [D107](architecture.md#decision-register) replace the former divergence target and reporting feature. Authors guide the intensity of evolution. Stop at the end of the generated history. Retain the events, their order and the reasons for their effects. No similarity score or corrective regeneration is required.

**Independent controls approved, 31 December 2026.** [R71](requirements.md#approved-scope-from-the-project-owner) and [D108](architecture.md#decision-register) separate frequency from magnitude, with magnitude set to Automatic by default. There is no evolutionary duration parameter. [R72](requirements.md#approved-scope-from-the-project-owner) and [D109](architecture.md#decision-register) approve the revised [provisional magnitude probabilities](evolution-generation.md#author-controls). See the [calibration research](evolution-research.md) and [proposed procedure](evolution-generation.md).

**Proposed check.** Hold frequency and seed fixed and vary magnitude. Verify that scheduled opportunities stay the same even when the scope or eligibility of the changes differs. Repeat with a compatible date added later. Reopen an intermediate stage and add a sibling. Confirm that shared changes occur once and established history is stable.

#### Step 7.4 · Historical sound changes

**Individual changes approved, 31 December 2026.** [R73](requirements.md#approved-scope-from-the-project-owner) and [D110](architecture.md#decision-register) allow a word to adopt an existing variant or develop a plausible new pronunciation even when its cause is unknown.

The [proposed procedure](sound-change-generation.md) distinguishes a single word, a change spreading through part of the vocabulary and a regular change across all eligible occurrences. The [research](sound-change-research.md) tests how sound environments and inventory constraints affect the available paths. Under [R74](requirements.md#approved-scope-from-the-project-owner) and [D111](architecture.md#decision-register), inventory settings apply to the starting ancestor unless the author explicitly protects them across generations.

#### Step 7.5 · Historical vocabulary changes

**Direction approved, 31 December 2026.** Under [R75–R76](requirements.md#approved-scope-from-the-project-owner) and [D112–D113](architecture.md#decision-register), allow new local distinctions and changes in the meaning of inherited words. Scale vocabulary opportunities by active lexemes. See the [research](vocabulary-change-research.md) and [generation proposal](vocabulary-change-generation.md).

#### Step 7.6 · Historical changes in morphology

**Proposed, 31 December 2026.** The [research](morphology-change-research.md) compares changes to individual words, reusable patterns and grammatical markers. The [procedure](morphology-change-generation.md) uses branch intensity to schedule changes and the eligible vocabulary to choose local targets. Test whether a pattern extends to new words and whether grammatical distinctions still matter elsewhere after endings coincide.

#### Step 7.7 · Evolution of grammatical categories and values

**Proposed, 31 December 2026.** The [research](category-change-research.md) examines how forms survive a change of function, how new contrasts develop and how a distinction can retreat to particular contexts. The [procedure](category-change-generation.md) traces forms and functions separately. Count an initiating event once under the existing schedules. Test unresolved older examples when descendants require a finer distinction.

#### Step 7.8 · Syntactic evolution

**Proposed, 31 December 2026.** The [research](syntax-change-research.md) compares historical orders and alternative constructions. The [procedure](syntax-change-generation.md) distinguishes shifts in preference from changes to permitted structures and interpretation. Apply the existing R67 controls to individual constructions. Direct syntactic borrowing remains outside D79.

#### Step 7.9 · Borrowing and language contact

**Direction approved, 31 December 2026.** Use the [Step 4 contacts](#step-4--language-contact) to select historically available donors. Additional equally strong contacts increase borrowing with diminishing returns under [R77](requirements.md#approved-scope-from-the-project-owner) and [D114](architecture.md#decision-register). The [research](contact-research.md) compares donor domains, borrowed sounds and alternative schedules. The [generation proposal](contact-generation.md) covers words, meanings, names, sounds and word formation. Calibrate the trial weights against examples ranging from a single donor to a trading hub.

#### Open questions

Review the membership of the everyday vocabulary groups and calibrate the frequency of new topics introduced through contact. Calibration of root, morphology and syntax choices remains open. The number of roots depends on how speakers express those meanings. Contact weights, frequency calibration and testing the provisional scope weights remain open.

#### Step 8.1 · Writing and spelling

**Direction approved, 31 December 2026.** [R78](requirements.md#approved-scope-from-the-project-owner) and [D115](architecture.md#decision-register) allow a complete target with no local writing. Always supply readable transcription for authors. A community can use another language’s letter-based writing system. [R79](requirements.md#approved-scope-from-the-project-owner) and [D116](architecture.md#decision-register) cover automatic origin with author overrides, a single system by default for written languages, optional concurrent systems and local alphabets using existing Unicode characters. Defer original lettering and fonts. See the [research](writing-generation-research.md) and [generation proposal](writing-generation.md).

#### Personal names

**Step 8.2 · Proposed, 31 December 2026.** Generate reusable names and naming conventions at the relevant historical stage. Include name formation, borrowing, local forms of address, inflection and spelling. Use the [research](personal-name-research.md) and [procedure and acceptance examples](personal-name-generation.md). Under [R80](requirements.md#approved-scope-from-the-project-owner), link [conventional counterparts across languages](personal-name-generation.md#counterparts-across-languages) and leave character identity to the caller.

#### Step 8.3 · Registers, politeness and social usage

**Direction approved, 31 December 2026.** Generate local ways of addressing people, showing respect and expressing intentions under [R34 and R81](requirements.md#approved-scope-from-the-project-owner). Preserve missing context and keep character records outside the engine. See the [research](social-usage-research.md) and [generation procedure](social-usage-generation.md). Use [preferences for the style the caller supplies](social-usage-generation.md#approved-direction) to recommend expressions while preserving valid alternatives.

#### Step 8.4 · Validation and completeness

**Repair workflow approved, 31 December 2026.** [R82](requirements.md#approved-scope-from-the-project-owner) and [D119](architecture.md#decision-register) govern automatic repair. Each pass ends with author review, including the last pass.

1. Check the current draft. Prepare a set of proposed corrections and preview how they affect the target, dependent forms and shared history. Identify any problems that need an author decision.
2. Pause. Let the author accept, edit or reject proposals. While review is pending, keep the current draft unchanged and allow the author to save it. A rejected proposal leaves the underlying issue open unless another change resolves it.
3. Apply only reviewed changes and recheck the result. Report remaining and newly introduced issues. Let the author decide whether to start another repair pass. Never carry approval forward to a later pass.
4. Allow the author to finalize a complete target after reviewing the result and resolving all blocking issues. Preserve partial ancestors and donors under R42–R44 and the starting vocabulary requirement under R64.

**Approved evidence under R92.** Check structural integrity and all required meanings, forms, rules and dependencies. Demonstrate each required function with representative words, sentences and short exchanges. Distinguish errors, warnings and observations. R35 allows an applicable regular rule, a supplied form or explicit unavailability. An unknown required form remains a gap. A rare but licensed feature alone is no reason to block finalization.

**Review example.** A first pass proposes a plural for one noun and a correction to its spelling. The author accepts the plural and rejects the spelling. Recheck the accepted plural, preserve the original spelling and report any remaining conflict. A second proposal needs its own review. Verify that saving and reopening the draft preserves the author’s choices.

#### Step 8.5 · Saving and output

**Approved, 31 December 2026.** Under [R83 and R89](requirements.md#approved-scope-from-the-project-owner) and [D120, D127–D128 and D130](architecture.md#decision-register), use ZIPFoundation to save a project as a single compressed portable ZIP archive with the `.lingva` extension. Keep generation data and standalone language configurations in separate files inside the archive. The following internal paths are illustrative.

| Archive member | Contents |
| --- | --- |
| `generation.json` | Project format and generator versions, seeds, inputs, taxonomy, shared history, contacts, partial material, edits, draft progress and pending reviews. Map stable variety IDs to the corresponding files and revisions. |
| `languages/<language-id>.json` | One language per file, including its finalized dialects as distinct records and their respective family paths. A language without dialect subdivisions has a single record. Links to other languages inside the package are allowed. |

Keep draft changes separate from the last finalized version. Saving during a repair review must preserve the pending proposals without changing the finalized files. Replace a finalized file only after author acceptance. For [shared family changes](generator-api-proposal.md#shared-family-changes), obtain one approval for all affected files and preserve sibling linguistic content under R87. Validate the project references and files before replacing the previous archive.

**Export check.** Reopen an unfinished ancestor and two finalized English dialects alongside a second language. Extract the English file and verify that both dialects retain distinct IDs and descriptions. Check a link to the second language with both files present. Use [family reassembly](../lingvakit/saved-families.md) for a combined R5 export without generation state. Resume a pending review and verify the accepted records remain unchanged. Upgrade a copy without altering the original package.

### Optional LLM guidance for cultural vocabulary

**Deferred until general language generation is solved.** Prepare guidance authors can take to a language model of their choice to propose a connected set of meanings distinctive to their fictional culture. Keep the workflow optional and independent of any provider, API or model integration. Authors can always supply meanings directly.

At that stage, help authors describe the community, situations and beliefs that matter to them. Guide the model to propose definitions, examples and relationships to existing meanings. Let authors review overlap and cultural distinctions before accepting additions. For example, a farewell custom could give the fleeting nature of life particular significance. Leave the linguistic expression to the author and the ordinary generation process. Prompt design and evaluation belong to this later task.

### Later generation and translation

Design the links to the translation profile alongside the format returned by the pretrained English interpreter. [Translation roadmap](#english-to-lingvakit-translation)

- Use the same sense identifiers and participant roles that the English interpreter can return. The [proposed sequencing](generator-implementation-roadmap.md#handoff-and-acceptance) puts agreement on distinctions such as past time and negation before implementing generated meaning and construction links. Steps 1–5 need no English interpreter.
- Generate the translation profile alongside the language. When creating a word for a meaning, record the link to the new entry and sense IDs. When creating a construction, record how its slots and local grammatical features express the participants and distinctions in the English reading. Reuse these mappings across entries that use the same construction. A profile builder collects and validates the links.
- Let the target description define its own grammar and spelling. Keep the pretrained model behind the English interpretation interface so the generator and profile work from structured data.
- Verify that the translator can load a generated language and its profile, apply a representative English reading to them, and express the intended meaning using the target's rules.

## Pronunciation from generated forms

[Step 6.4](pronunciation-generation.md#5-generate-only-what-the-current-stage-can-support) proposes replaying ancestral rules on generated roots, affixed forms and connected speech using the [word](../lingvakit/word-phonology.md) and [phrase](../lingvakit/phrase-phonology.md) interfaces. The generator must supply the required lexical and grammatical evidence before applying dependent rules. Implementation remains in planning.

## English to LingvaKit translation

The proposed implementation has three stages. Keep the model and integration adapters outside the core Swift language models.

1. **Interpret the English.** Use a pretrained model to produce the structured reading that the translation profile expects. [English automatic analysis](#english-automatic-analysis)
2. **Connect that reading to the target.** A translation profile for the loaded variety maps English senses and constructions to target-local vocabulary and clause patterns. Each mapping says how participants fill the target pattern and which features it needs. For example, map the event in *The child opened the door* and the two participants to the target's words and its pattern for a past event. If the target distinguishes singular and plural *you*, use scene context or return a focused question. [WALS on second-person distinctions](https://wals.info/chapter/45)
3. **Produce and check the target sentence in Swift.** Apply the target pattern, choose the word forms it calls for, and render its word order, agreement, and spelling. Use the toolkit to validate the resulting target reading. Return the text or a diagnostic identifying a missing mapping, missing form, or unresolved choice. The accepted grammar already checks supplied readings. Building the target reading and rendering it are downstream translation work. [M2 grammar handoff](grammar-developer-handoff.md)

The [language generator](#language-generation) supplies the profile for a new language. For an existing description, reuse compatible links and let an authoring agent propose mappings for gaps. Surface uncertain matches for review.

After toolkit acceptance, specify the English reading format, the translation profile, and how the translator handles unresolved choices. Use real project lines and reviewed translations as acceptance cases for the first implementation. Start by testing the Swift stages with hand-written English readings. Then connect the pretrained interpreter and check that the full pipeline preserves meaning and uses the target grammar. Projects can call the same operation through a script or an MCP adapter. [MCP tools specification](https://modelcontextprotocol.io/specification/2026-07-28/server/tools)

## English automatic analysis

**First implementation scope.** Select and integrate a small pretrained model for the translator's English input after toolkit acceptance under R29. The interpreter, translation profile, and language generator use the same sense and role identifiers. This roadmap covers the English side of translation.

1. **Define and test the reading format.** Use real project lines to agree what the profile needs. Start with the predicate sense, participants and roles, and distinctions such as time, negation, and whether a line is a statement or command. Include source spans and ways to represent unresolved alternatives and meanings outside the available catalog. Write expected readings for a small evaluation set and reserve some lines for a final check.
2. **Select the model on those examples.** Start with a small pretrained model that supports structured output. Score word senses, participant roles, time and negation, and whether it asks for clarification when needed. Check elapsed time and deployment fit for the first project. Include a same-syntax sense ambiguity such as *seal*, and test *you* with and without context when the target requires a number choice. An on-device Swift adapter and a hosted schema-constrained adapter are options to compare if deployment requires it. [Apple guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation) · [Hosted structured output example](https://developers.openai.com/api/docs/guides/structured-outputs)
3. **Integrate and verify the adapter.** Validate the output shape, sense IDs, and source spans before handing a reading to the translation profile. Report malformed responses, unresolved readings, and missing target mappings as distinct outcomes. Use saved readings for deterministic Swift tests. Record the model version and settings for live evaluation, then run the held-out English lines through the translator and check preserved meaning and the target grammar.

## Agent authoring through MCP

The planned authoring integration connects a predefined questionnaire to LingvaKit through MCP. Its delivery date is open. Framework work can prepare for it as each model is implemented.

**Guidance throughout the questionnaire.** [R11](requirements.md#approved-scope-from-the-project-owner) applies from the first taxonomy choice through review and finalization. Each step should tell the author what they are deciding, show an example and explain what will change. Use familiar terms such as consonant, vowel, morpheme and case directly. Explain specialist terms when they first matter to a choice. The following interaction and checks are proposed.

- Ask one question at a time. Show a recommended choice with a star and give its benefits and downsides. Offer “Choose for me” for generative decisions. For decisions only the author can make, help them compare examples and ask for their choice.
- Let authors preview a result, ask for a simpler explanation and change an answer. Before regenerating, identify affected work and explain which edits can be kept. Explain validation failures in the author's own terms and offer a concrete way to correct them.
- Try the flow with a first-time author who knows basic linguistics. Verify they can name groups, choose targets, preview sounds, revise one answer and review the complete result without phonetic notation or configuration files. Choosing defaults still requires review of the completed description before finalization.
- Use the framework's versioned configuration loader and saver, stable language-local IDs, and field-level validation in the adapter. Keep questionnaire prompts and MCP transport outside the linguistic models.
- Define the first questionnaire and expose the model operations needed to read the current answers, validate proposed changes, and save and reopen the resulting configuration.
- Verify that an agent session can create a language from answers, return a diagnostic for an invalid reference, accept a corrected answer, and reopen the saved configuration with its references intact. The participant works entirely through the questionnaire.

## M3 common concepts

**Postponed under R28.** The 91 prompts contribute to the [approved R61 catalogue](ancestral-roots-research.md#wider-coverage-review). The original data and selection rationale are unchanged. [M3 data and verification](../../data/common-concepts/README.md)

## Other design work

The five M1 cross-constituent phonotactics review findings are resolved. [Verification](phonology-v16-review.md#resolution) · [Spoken phonology roadmap, batch 11](phonology-roadmap.md#11-add-cross-constituent-phonotactics)

All 18 spoken phonology batches are verified, including cross-word segment and syllable changes in connected speech. Richer prosody and broader phonotactics remain postponed. Three-way vowel length generation is last on the [phonology nice-to-have list](phonology-follow-up-roadmap.md#postponed-tasks). [Project Manager handoff](project-manager-handoff.md) · [Follow-up roadmap](phonology-follow-up-roadmap.md)
