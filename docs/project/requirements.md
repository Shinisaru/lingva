# Product requirements

## Approved scope from the project owner

| ID | Requirement |
| --- | --- |
| R1 | Build LingvaKit as a general Swift framework capable of modeling spoken languages and their written forms according to modern linguistic science. Sign languages are outside the product scope. Use that framework to construct and eventually generate fictional languages and support translation into them under R30. |
| R2 | Cancel the native Lingva macOS app and its delivery milestone. Use the agent authoring workflow in R11. |
| R3 | Keep the engine independent of the authoring client and MCP transport. Use Swift 6 language mode and prefer native Apple frameworks and structured concurrency where appropriate. iOS support is outside the product scope. |
| R4 | Validate the model and its operations against linguistic evidence and software invariants. Use independently specified examples, deterministic tests, and property-based checks where appropriate. Significant architectural changes and external dependencies need explicit justification. |
| R5 | A configuration file can contain one language or several. Each language record covers one variety and can record relations to other languages. Derive families and their members from the family names in the language records. |
| R6 | Model each segmental phoneme as either a consonant or a vowel. Store phonation, nasality and segmental quantity directly on the phoneme. Reject malformed phoneme descriptions when loading configuration files. |
| R7 | Represent an annotated syllable with ordered phoneme IDs, a nonempty nucleus and explicit stress. Allow empty margins, repeated occurrences and consonantal nuclei. Validate references against the language inventory. |
| R8 | Require at least one phoneme per language. Group the inventory and allophonic rules under `phonology` in Swift and in configuration files. Evaluate local profiles against isolated syllables or a complete phonological word. Require the complete word for varieties with nonlocal triggers, ordered stages or sequence changes. Preserve input syllable and constituent placement unless a sequence rule changes it. |
| R9 | Validate authored phone transcriptions and locate malformed phonology fields in the variety configuration. Expose diagnostics for provably unreachable rules and elsewhere phones. Inventory feature edits must be visible when comparing language descriptions. |
| R10 | Define reusable phoneme classes from shared inventory feature tests. Allow allophonic rules to select a class as a neighbour or a target. A class-target rule can supply one phone for the whole class or a phone for each member. |
| R11 | Users create and revise language configurations by answering a predefined questionnaire. An agent applies their answers through the Model Context Protocol (MCP). A user should be able to finish the workflow without reading or editing JSON. Direct file edits are exceptional. |
| R12 | Preserve lexical tone on individual syllable occurrences of embedded phonological forms. Validate form and inventory references within the owning variety, and distinguish a specified tone, an explicitly toneless syllable, and an unannotated occurrence. |
| R13 | Validate supplied syllables against the complete ordered patterns declared for each constituent in a variety. Check all phoneme references, allow undeclared constituents any structurally valid sequence, and report placement errors at the affected occurrence. |
| R14 | Support variety-specific weight and primary stress assignment on supplied parses, with explicit handling of lexical stress. Let rules select exact stress grades and let lexical tone address individual moras under a declared moraic analysis. |
| R15 | Enumerate the legal syllabifications of an ordered sequence of inventory IDs. Preserve each occurrence and expose ambiguity. Apply a variety’s syllabification preference through a separate operation. |
| R16 | Align a surface word with its input occurrences through insertion, deletion, coalescence, splitting and reordering. Keep explicit deletion distinguishable from an unmapped realization. Report the fate of lexical stress and tone when their original bearers move, change or disappear. |
| R17 | Represent explicitly licensed phone variants and identify conflicting declarations for a realizable occurrence. Preserve uncertainty when context is missing. Resolve a lexical phone exception by the stable identity of its form and the targeted input occurrence. |
| R18 | Represent ordered phonological-word occurrences, prosodic breaks and variety-defined cross-word assimilation and syllable-tone sandhi. Keep lexical tone, derived tone and intonational events accessible in each phrase reading. Report uncertainty when the following context needed by a rule is missing. |
| R19 | Let a variety forbid adjacent underlying phoneme pairs at onset–nucleus, nucleus–coda and within-word coda–onset junctures. Support word-edge scope, locate both offending occurrences, and use the same restrictions in form validation, syllabification and contextual analysis. |
| R20 | Accept a supplied morpheme analysis for phrase realization. Distinguish grammatical membership, segment spans and prosodic hosting. Allow a preceding morpheme identity to condition an initial phone and identify the contributing occurrences in the trace. |
| R21 | Assign regular primary stress from either word edge or within a weight-sensitive window. Support a bounded alternating secondary-stress pattern with explicit feet and preserve the lexical-stress policies. |
| R22 | Accept authored nested groups over word occurrences. Preserve level-specific boundary events and syllable accents, and let an adjacent segment rule consult a named level. |
| R23 | Support categorical voicing assimilation across a word juncture using observed surface phones, reusable donor classes, and authored voiced and voiceless counterparts for eligible codas. Preserve exact rule overrides and report consequential uncertainty about a donor. |
| R24 | Support ordered floating and associated tone occurrences in supplied phrase readings. Preserve lexical and derived links and the distinction between unannotated and explicitly toneless bearers. Support word-local docking and ordered categorical sandhi in authored domains. |
| R25 | Evaluate nonlocal phoneme pairs in the phonological word or in an explicitly supplied root occurrence. Locate both underlying segments and keep categorical violations separate from graded preferences so weighted matches remain eligible. |
| R26 | Support authored connected-speech edits at adjacent word boundaries, including coda movement, onset realization and elision with onset transfer. Keep lexical licensing and phrasing explicit. Trace segment origins and displaced prosody. Report conflicts and consequential unresolved structural context. |
| R27 | Represent and validate an in-memory grammatical reading supplied by a caller. Preserve occurrence identity, grammatical values, membership, segment material, prosodic hosts and explicit zero expression. Report unresolved required information, contradictory assignments and broken references. Use the existing Welsh phonology example as a handoff regression. |
| R28 | Postponed under R29. The M3 assignment was to curate a shared list of concepts useful in recurring everyday situations. [M3 checkpoint](roadmap.md#m3-common-concepts) |
| R29 | Complete a comprehensive toolkit for modeling spoken languages and their written forms before taking up any generation work. Decide how to use the toolkit for generation after the Product Manager accepts the modeling toolkit. |
| R30 | The project’s end goal is a tool other projects can call to translate English text into a selected LingvaKit fictional language. English is the sole source language. Schedule translation implementation after toolkit acceptance under R29. [Translation roadmap](roadmap.md#english-to-lingvakit-translation) |
| R31 | Limit phonetics to the realizations and variants supported by the existing phonology model. No further phonetic modeling is required. |
| R32 | For the first release, cover letter-based writing systems and their spelling conventions. |
| R33 | Represent lexical and sentence meaning. Preserve the meaning of an expression as a whole even when its parts suggest another meaning. Distinguish who did what to whom and how negation interacts with meanings such as obligation. Leave general world knowledge and reasoning outside the toolkit. |
| R34 | Limit pragmatics to register, politeness including honorifics, and speech acts. |
| R35 | Support lexeme-based morphology across varieties. Describe regular and irregular inflection and distinguish inflection from the creation of a related lexical item. Distinguish unrecorded combinations, recognized combinations whose forms are unknown and explicitly unavailable combinations for each entry. Check how a grammatical value is expressed against a named rule using explicitly linked sound evidence or declared zero expression. Allow an optional morpheme identity constraint on overt markers. [Architecture decisions D27, D33 and D34](architecture.md#decision-register) |
| R36 | Provide a built-in, extensible catalog starting with the [approved 34 categories and 160 values](catalog-research.md). Fictional languages use only categories documented in real languages. A variety can select and refine values and define its own rules. Persist named grammatical rules with the language so authors can inspect, edit and reuse them after reopening. [Architecture decisions D28–D32](architecture.md#decision-register) |

The [roadmap](roadmap.md) distinguishes approved scope from proposed sequencing. Define linguistic abstractions against attested variation and record their coverage limits and assumptions as they are tested.

## Historical product intent to ratify

Historical Aldisch discussions describe a fictional language for game dialogue with an aesthetic between Old High German and modern Standard German, with an extensible starter lexicon and early grammar that allows explicit exceptions. They envision an English-to-Aldisch sentence generator using a lexicon and grammatical rules. A reusable engine with separate Aldisch data fits R1. Aldisch’s status as the first profile remains open.

## Product questions

| ID | Decision needed | When needed |
| --- | --- | --- |
| Q1 | Should Aldisch be the first reference language? | Before committing to language-specific content. |
| Q2 | Which linguistic analyses and phenomena should the first framework milestone demonstrably represent? What alternatives must coexist in the model? | During foundation design, within the scope of R1. |
| Q3 | Which questions and model operations should the first MCP authoring session cover? | Before the first end-to-end questionnaire implementation. |
| Q4 | Which platforms and deployment targets must LingvaKit support? | When a package platform change is proposed. |
| Q5 | Which phoneme identity, transcription, feature ownership, orthography variants, and compatibility semantics should be public contracts? What subset of allophony is required? | Before consequential model changes. See [architecture decisions](architecture.md). |
| Q7 | How should generation use the modeling toolkit, and which generation choices should authoring expose? | After acceptance of the modeling toolkit under R29. |
| Q8 | Which project lines and target variety define acceptance for the first translator? Will the first project integration translate during authoring or while the project runs? | After toolkit acceptance, during translator and integration design. |
