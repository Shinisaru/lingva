# C01b · Verbs, clauses and interpersonal marking

**[Approved additions](catalog-research.md).** These 51 values extend five [C01 categories](grammatical-catalog-proposal.md) and introduce ten categories. The count excludes the original 46 values. It includes evidentiality and its Tuyuca example. [D28](architecture.md#decision-register) and [R36](requirements.md#approved-scope-from-the-project-owner) govern attestation. IDs below are proposed comparison points, each value scoped to its category.

**Decision for the catalog.** Allow separate local contrasts to draw from the same shared category. In English *has been reading*, perfect and progressive coexist. A single exclusive list for every use of `aspect` would lose one. Keep each claim on its own local dimension or on its own construction. Select a value only when the description supports it. A missing annotation does not establish a negative or an unmarked counterpart. [Dahl and Velupillai, WALS 68 §1](https://wals.info/chapter/68)

## Time and aspect

Tense locates a situation relative to an anchor. Aspect describes its temporal presentation. Local forms may combine the two. A grammar that distinguishes degrees of past time sets its own cutoffs.

| Category ID | Value ID | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `tense` | `nonpast` | Groups present and future uses against past, as in Japanese verbal *-(r)u*. | [Nishiyama, p. 30 of PDF](https://arts-sciences.buffalo.edu/content/dam/arts-sciences/linguistics/AlumniDissertations/Nishiyama%20dissertation.pdf#page=30) |
| `tense` | `nonfuture` | Groups present and past uses against future in systems such as Dyirbal. | [Tense and Aspect, p. 9](https://www.cs.brandeis.edu/~cs112/cs112-2004/newReadings/TenseAspect.pdf#page=9) |
| `tense` | `recent-past` | A closer past interval in a remoteness contrast. Yagua *-jásiy* covers a few hours earlier. | [WALS 66, table 1](https://wals.info/chapter/66) |
| `tense` | `remote-past` | A distant past interval. Yagua *-jada* includes a legendary past use. | [WALS 66, table 1](https://wals.info/chapter/66) |
| `tense` | `pluperfect` | A form locating an event before a past reference point, as in Portuguese *estivera*. | [UD Tense, Pqp](https://universaldependencies.org/u/feat/Tense.html) |
| `aspect` | `perfect` | Links a prior situation to its relevance at a reference time, as in English *has read*. Distinct from perfective. | [WALS 68 §1](https://wals.info/chapter/68) |
| `aspect` | `progressive` | Presents an event in progress, as in Turkish *gidiyor*. | [UD Aspect, Prog](https://universaldependencies.org/u/feat/Aspect.html) |
| `aspect` | `habitual` | Presents a situation as characteristic or customary, as in Irish *bíonn*. | [UD Aspect, Hab](https://universaldependencies.org/u/feat/Aspect.html) |
| `aspect` | `iterative` | Marks repetitions within an activity, as in Hungarian *ütöget* for repeated hitting. Can be derivational. | [UD Aspect, Iter](https://universaldependencies.org/u/feat/Aspect.html) |
| `aspect` | `prospective` | Presents an expected event relative to an earlier viewpoint. One analysis of Basque *-ko*. | [UD Aspect, Prosp](https://universaldependencies.org/u/feat/Aspect.html) |

Preserve all five Yagua past intervals in a full profile. The two endpoints illustrate possible mappings. A three-way past, present and future system cannot license a new nonpast form by union of meanings alone.

## Mood, reality status and verb forms

Mood distinguishes forms expressing a stance, purpose or other locally defined condition. Reality status contrasts situations presented as realized or unrealized. Select it independently when a grammar warrants that analysis. Verb form identifies the form licensed by a construction.

| Category ID | Value ID | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `mood` | `jussive` | A form licensed in directives or other governed contexts. Quranic Arabic also selects it after negative *lam*. | [Quranic Arabic Corpus, 112:3](https://corpus.quran.com/documentation/mood.jsp) |
| `mood` | `optative` | Expresses a wish or proposal, including Turkish *gidelim* in a suggestion. | [UD Mood, Opt](https://universaldependencies.org/u/feat/Mood.html) |
| `mood` | `desiderative` | Presents the subject’s desire to act, as in Japanese *tabetai*. | [UD Mood, Des](https://universaldependencies.org/u/feat/Mood.html) |
| `mood` | `potential` | Presents ability or possibility, as in Turkish *gidebilir*. | [UD Mood, Pot](https://universaldependencies.org/u/feat/Mood.html) |
| `mood` | `necessitative` | Marks necessity or obligation, as in Turkish *gitmeli*. | [UD Mood, Nec](https://universaldependencies.org/u/feat/Mood.html) |
| `mood` | `purposive` | Presents the event as a goal, as in Arabana *manilhiku*. | [UD Mood, Prp](https://universaldependencies.org/u/feat/Mood.html) |
| `mood` | `quotative` | A mood marking reported content, as in Estonian *tulevat*. Some analyses treat the contrast as evidential. | [UD Mood, Qot](https://universaldependencies.org/u/feat/Mood.html) |
| `reality-status` | `realis` | Marks the situation as realized under the local distribution, as in Nanti realis inflection. | [Michael, Nanti, table 2](https://www.cabeceras.org/ldm_publications/Nanti_reality_status_LiTy_v5.pdf#page=14) |
| `reality-status` | `irrealis` | Marks the situation as unrealized. Nanti uses a prefix and suffix with locally conditioned forms. | [Michael, Nanti, table 2](https://www.cabeceras.org/ldm_publications/Nanti_reality_status_LiTy_v5.pdf#page=14) |
| `verb-form` | `supine` | A specialized nonfinite form. Swedish *ätit* follows *ha* in the perfect. Retain the distinct local distribution of Slavic supines. | [UD VerbForm, Sup](https://universaldependencies.org/u/feat/VerbForm.html) |
| `verb-form` | `gerundive` | Verbal adjective used, for example, in the Latin obligation construction with *laudandus*. | [UD VerbForm, Gdv](https://universaldependencies.org/u/feat/VerbForm.html) |
| `verb-form` | `verbal-noun` | A form with nominal distribution, as in Czech *dělání*. A derived noun can have a separate lexeme. | [UD VerbForm, Vnoun](https://universaldependencies.org/u/feat/VerbForm.html) |

Leave *gerund* local until the analysis distinguishes nominal, participial and adverbial forms. Keep prohibitions as constructions when the variety uses an existing mood. Spanish *no cantes* selects a subjunctive and Turkish *gitme* combines imperative and negation. A negative command cannot determine its verbal mood. [UD VerbForm, Ger](https://universaldependencies.org/u/feat/VerbForm.html) · [WALS 71, examples 1 and 3](https://wals.info/chapter/71)

## Participant structure

Voice concerns grammatical argument mapping. Transitivity describes the selected predicate pattern. Valency change relates a pattern to a base. Direction compares two participants on a local hierarchy. These descriptions can apply to the same verb.

| Category ID | Value ID | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `voice` | `antipassive` | Demotes or suppresses the transitive patient-like object, as in the Chukchi carrying example. | [WALS 108, example 1](https://wals.info/chapter/108) |
| `voice` | `reflexive` | Verbal marking associates the initiating and affected roles with the same participant. One reading of Imbabura Quechua *-ri*. | [WALS 106, example 3a](https://wals.info/chapter/106) |
| `voice` | `reciprocal` | Verbal marking gives participants mutual roles, as with Kolyma Yukaghir *n’e-*. | [WALS 106, example 2](https://wals.info/chapter/106) |
| `transitivity` | `intransitive` | A use without a direct object in its argument pattern, as in Tok Pisin *kuk*. | [APiCS 22 §6.2, example 16](https://apics-online.info/surveys/22) |
| `transitivity` | `transitive` | A use licensing a direct object, as in Tok Pisin *kuk-im*. Other transitive verbs such as *gat* lack this suffix. | [APiCS 22 §6.2, examples 15–17](https://apics-online.info/surveys/22) |
| `valency-change` | `causative` | Adds a causing participant and relates the causing and caused events. Japanese *ik-ase-ta* illustrates a morphological causative. | [WALS 111, example 1](https://wals.info/chapter/111) |
| `valency-change` | `applicative` | Introduces an object relative to the base pattern. Tukang Besi *-ako* introduces a beneficiary in the cited use. | [WALS 109, example 1](https://wals.info/chapter/109) |
| `direction` | `direct` | The actor outranks the undergoer in the selected hierarchy. Plains Cree *-ā-* in the cited helping example. | [UD Voice, Dir](https://universaldependencies.org/u/feat/Voice.html) |
| `direction` | `inverse` | The undergoer outranks the actor. Plains Cree *-iko-* reverses the helping relation while preserving both participants. | [UD Voice, Inv](https://universaldependencies.org/u/feat/Voice.html) |

**Review agreement.** Keep nominal obviation separate from verbal direction. The [Plains Cree comparison](https://borneolanguages.ling-phil.ox.ac.uk/sites/default/files/inline-files/Hemmings_Thesis_0.pdf#page=247) depends on the local hierarchy. Neither direction value assigns obviation or requires passive syntax. Keep nominal anaphors separate from verbal voice. Quechua *-ri* alone leaves the reflexive and reciprocal analyses open. A missing overt object alone cannot establish intransitivity. Keep an ordered sequence of valency changes in the derivation or construction that licenses it.

## Evidence, surprise and respect

Evidentiality marks how information was acquired. Mirativity marks a discovery or unexpected realization. Honorific marking concerns forms chosen in relation to a participant. Record which participant or social relation the author means.

| Category ID | Value ID | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `evidentiality` | `direct` | General sensory access, as in Kewa *-ha*, without requiring a named sense. | [WALS 77, example 4](https://wals.info/chapter/77) |
| `evidentiality` | `visual` | Information obtained by sight, as in Fasu *a-…-re*. | [WALS 77, example 1](https://wals.info/chapter/77) |
| `evidentiality` | `auditory` | Information obtained by hearing, as in Koasati *-ha*. | [WALS 77, example 2](https://wals.info/chapter/77) |
| `evidentiality` | `nonvisual-sensory` | Sensory access other than sight. Tuyuca covers hearing a motor and feeling pain. | [WALS 77, example 3](https://wals.info/chapter/77) |
| `evidentiality` | `indirect` | Indirect access without specifying report or inference, as in the Dutch evidential use of *moeten* in this analysis. | [WALS 77, example 7](https://wals.info/chapter/77) |
| `evidentiality` | `inferential` | Conclusion drawn from evidence, as in Khalkha *biz*. | [WALS 77, example 5](https://wals.info/chapter/77) |
| `evidentiality` | `reportative` | Information attributed to another source, as in Lezgian *-lda*. | [WALS 77, example 6](https://wals.info/chapter/77) |
| `mirativity` | `mirative` | Marks an unexpected realization. In Magar the affected perspective can belong to a story character. | [Grunow-Hårsta, examples 62–63](https://sealang.net/archives/ltba/pdf/LTBA-30.2.151.pdf#page=28) |
| `honorific-marking` | `informal` | The familiar member of a grammatical address contrast, as in German *du gehst*. | [UD Polite, Infm](https://universaldependencies.org/u/feat/Polite.html) |
| `honorific-marking` | `formal` | Polite address or speech directed to the listener. Japanese *ikimasen* contrasts with *ikanai*. | [UD Polite, Form](https://universaldependencies.org/u/feat/Polite.html) |
| `honorific-marking` | `elevating` | Honors the person referred to, as in Japanese *nasaru*. | [UD Polite, Elev](https://universaldependencies.org/u/feat/Polite.html) |
| `honorific-marking` | `humble` | Presents the speaker or an affiliated person humbly relative to another, as in Japanese *itasu*. | [UD Polite, Humb](https://universaldependencies.org/u/feat/Polite.html) |

**Two tests for scope.** Both Tuyuca forms in example 3 share the nonvisual value while differing in tense. Preserve a shared exponent without guessing the sense modality or speaker confidence. Compare Japanese *nasaru* and *nasaimasu*. Both elevate a referent. The latter also marks politeness toward the addressee. Retain the two targets even if they coincide. Social appropriateness and intended speech act belong to P01–P02. [Pizziconi, §3.2](https://soas-repository.worktribe.com/file/358536/1/honorifics_the_cultural_specificity_of_a_universal_mechanism_in_japanese.pdf#page=7)

The broad and narrow evidence values describe different possible systems. Do not assign both reportative evidentiality and quotative mood solely from a gloss. Magar supports a separate mirative analysis. Other languages may have a mirative use of an evidential. [Aikhenvald and LaPolla, discussion of Magar](https://www.randylapolla.info/Papers/Aikhenvald_and_LaPolla_2007_New_perspectives_on_evidentials_-_a_view_from_Tibeto-Burman.pdf#page=11)

## Clause form and clause linkage

Clause type describes the grammatical construction. Switch-reference and relative time describe a link between specified clauses. Store their reference points with the selected analysis.

| Category ID | Value ID | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `clause-type` | `declarative` | The construction typically used for assertions, including English subject-before-verb clauses. | [Cambridge, clause types](https://dictionary.cambridge.org/grammar/british-grammar/clause) |
| `clause-type` | `interrogative` | A construction associated with questions. Maybrat can mark a polar question with a final particle. | [WALS 116, example 1](https://wals.info/chapter/116) |
| `clause-type` | `imperative` | A directive clause pattern, as in an English clause beginning with a base-form verb. | [Cambridge, clause types](https://dictionary.cambridge.org/grammar/british-grammar/clause) |
| `clause-type` | `exclamative` | A construction such as the English exclamative with initial *what* and a noun phrase. | [Cambridge, clause types](https://dictionary.cambridge.org/grammar/british-grammar/clause) |
| `switch-reference` | `same-subject` | Marks continuity of subject reference in a canonical system, as in Mojave *-k*. | [Stirling, example 1a](https://era.ed.ac.uk/server/api/core/bitstreams/39fc994c-8faf-4a41-aeee-4ecdc52e4723/content#page=10) |
| `switch-reference` | `different-subject` | Marks disjoint subject reference in that system, as in Mojave *-m*. | [Stirling, example 1b](https://era.ed.ac.uk/server/api/core/bitstreams/39fc994c-8faf-4a41-aeee-4ecdc52e4723/content#page=10) |
| `relative-time` | `sequential` | A medial verb marks its event as preceding the next event in a clause chain, as in Huon Tip systems. | [Suter, p. 157 of PDF](https://kups.ub.uni-koeln.de/9757/1/Suter-HuonCompMorph.pdf#page=157) |
| `relative-time` | `simultaneous` | Marks temporal overlap between the linked events. Enga *-o* also marks same subject. | [Papuan Languages, p. 183](https://www.degruyterbrill.com/document/doi/10.1515/9780824842581-011/pdf?licenseType=open-access#page=18) |

**Controls for developers.** An interrogative can serve as a request. Preserve the form and leave intent open unless supplied. In [Enga](https://www.degruyterbrill.com/document/doi/10.1515/9780824842581-011/pdf?licenseType=open-access#page=18), *-pa* indicates different subjects while allowing either temporal relation. Leave time unresolved without further evidence. Some [noncanonical systems](https://academic.oup.com/reference/62381/reference-article-abstract/571502619) track event continuity. A generic check equating switch-reference with participant identity would mishandle them.

**Approval boundary.** C01b settles the inventory. C02 needs a decision on multiple local dimensions sharing one comparison category. Before implementing constraints, agree on the owners of predicate, construction, participant and clause-link evidence. Recording a shared ID alone cannot check a hierarchy, identify a social target or supply a second clause.
