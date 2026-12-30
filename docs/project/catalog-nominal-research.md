# C01b · Nominal, adjectival and pronominal distinctions

**[Approved additions](catalog-research.md).** These **12 categories and 63 values** extend the [original shortlist](grammatical-catalog-proposal.md). Two existing categories gain values. All distinctions remain optional under [D28](architecture.md#decision-register) and [R36](requirements.md#approved-scope-from-the-project-owner). Each row proposes one stable pair of IDs. Sources document the contrasts. The proposed IDs belong to LingvaKit.

Start review with **number, animacy and specificity**. They expose three different mistakes an authoring tool could make. It could confuse a number-neutral form with missing data, infer animacy from gender, or assume every specific reference is definite.

## Number and group composition

Keep the five C01 number values. Some pronoun systems count people relative to the smallest group that a particular person form can denote. In Äiwoo, *imile* denotes two people and *iudele* three. Both are unit-augmented. The second starts from a group containing the speaker and the addressee. Retain the source’s local first-plus-second analysis without forcing every profile to encode an extra person. [Næss, table 2](https://openresearch-repository.anu.edu.au/server/api/core/bitstreams/3ad62b52-5e1c-415a-814f-1b120f07eb92/content#page=18)

**Group composition** records how a construction forms a group from the named referent. It can coexist with a number value. [Associative constructions can also be dual](https://wals.info/chapter/36).

| Category | Value | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `number` | `general` | An attested number-neutral form such as Turkana *a-kwap*. Unknown number remains a separate evidence state. | [Aikhenvald §2, ex. 8](https://www.jcu.edu.au/__data/assets/pdf_file/0004/789700/Number-systems-in-grammar-Position-paper.pdf#page=4) |
| `number` | `minimal` | Smallest participant set allowed by the person distinction. Äiwoo *iuji* includes two people. | [Næss, table 2](https://openresearch-repository.anu.edu.au/server/api/core/bitstreams/3ad62b52-5e1c-415a-814f-1b120f07eb92/content#page=18) |
| `number` | `unit-augmented` | One participant beyond the minimum for that person form. | [Næss, table 2](https://openresearch-repository.anu.edu.au/server/api/core/bitstreams/3ad62b52-5e1c-415a-814f-1b120f07eb92/content#page=18) |
| `number` | `augmented` | A group larger than the minimum. Hdi permits one or more extra participants. A separate unit-augmented contrast can narrow this range. | [Aikhenvald §3, table 3](https://www.jcu.edu.au/__data/assets/pdf_file/0004/789700/Number-systems-in-grammar-Position-paper.pdf#page=9) |
| `number` | `greater-paucal` | An intermediate group larger than a paucal in the Sursurunga analysis. The boundary is locally defined. | [UD Number Grpa](https://universaldependencies.org/u/feat/Number.html) |
| `number` | `greater-plural` | A distinct form for large or exhaustive groups. Fula *geseeli* denotes many fields. | [UD Number Grpl](https://universaldependencies.org/u/feat/Number.html) |
| `number` | `count-plural` | A distinct plural form licensed by a numeral. Bulgarian *tri stola* uses a different form from ordinary *stolove*. | [UD Number Count](https://universaldependencies.org/u/feat/Number.html) |
| `group-composition` | `additive` | Members satisfy the same nominal description, as in Hungarian *toll-ak* for pens. | [WALS 36, ex. 3](https://wals.info/chapter/36) |
| `group-composition` | `associative` | A focal referent and associates, as in Hungarian *Pál-ék*. Avoid reading this as several people named Pál. | [WALS 36, ex. 3](https://wals.info/chapter/36) |

**Alternatives.** A variety can treat a counting form as a conditioned variant of plural. Use one analysis per supplied reading. Keep Kiowa inverse marking relative to the noun’s usual number and English plural-only *scissors* as local paradigm constraints. Neither supports assigning a cardinality from morphology alone. [UD Number, Inv and Ptan](https://universaldependencies.org/u/feat/Number.html)

## Agreement, specificity and possession

**Animacy** groups nouns by grammatical behavior associated with life or humanness. **Specificity** records whether a form singles out a particular referent. **Nominal state** marks the head noun’s form in the selected construction.

| Category | Value | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `animacy` | `animate` | The class typically including living beings, as in Czech masculine inflection. | [UD Animacy Anim](https://universaldependencies.org/u/feat/Animacy.html) |
| `animacy` | `inanimate` | The contrasting class typically including objects, as in Czech and Polish. | [UD Animacy Inan](https://universaldependencies.org/u/feat/Animacy.html) |
| `animacy` | `human` | The class prototypically reserved for humans where they receive distinct marking. | [UD Animacy Hum](https://universaldependencies.org/u/feat/Animacy.html) |
| `animacy` | `nonhuman` | In a binary human contrast this can include objects. In the three-way Polish analysis it covers other animates. | [UD Animacy Nhum](https://universaldependencies.org/u/feat/Animacy.html) |
| `specificity` | `specific` | The speaker has a particular referent in mind. Futuna-Aniwa *ta* can occur for a particular rock introduced indefinitely. | [Dryer, WALS 38, ex. 9](https://wals.info/chapter/38) |
| `specificity` | `nonspecific` | No particular referent is intended, as with Futuna-Aniwa *sa* for any fish in a negative clause. | [Dryer, WALS 38, ex. 9](https://wals.info/chapter/38) |
| `nominal-state` | `absolute` | Independent noun form without a construct dependent, as in Modern Hebrew *glima* ‘gown’. | [Doron & Meir, exx. 1–3](https://pluto.huji.ac.il/~edit/papers/Construct%20State%20EHLL.pdf#page=1) |
| `nominal-state` | `construct` | Head form requiring an immediately following dependent in the cited construction, as in *glimat ha-melex* ‘the king’s gown’. | [Doron & Meir, exx. 1–3](https://pluto.huji.ac.il/~edit/papers/Construct%20State%20EHLL.pdf#page=1) |

- **Agreement check.** Hold Polish masculine, singular and accusative constant. Under [UD’s analysis](https://universaldependencies.org/u/feat/Animacy.html), *którego* fits an animate noun and *który* an inanimate one. If a local analysis folds the distinction into gender subclasses, avoid requiring a second assertion. Retain [C01’s treatment of numbered agreement classes](grammatical-catalog-proposal.md#nominal-distinctions--18-values). A numeral classifier by itself supplies no agreement evidence.
- **Reference check.** Futuna-Aniwa *ta* also has uses translated with a definite article. Do not infer either definiteness value from *ta* alone. [WALS 37](https://wals.info/chapter/37)
- **Possession check.** An isolated construct form in the cited Hebrew analysis needs its dependent. A construct can also express other relations. Keep the possessor’s features separate from the head’s. Record obligatory possession as a lexical requirement, as for the Navajo milk stem. Classify local possessive paradigms on entries where the noun determines the pattern. A universal alienable/inalienable split would miss the three classes described for Nez Perce. [WALS 58, ex. 1](https://wals.info/chapter/58) and [WALS 59, §§2–3](https://wals.info/chapter/59)

## Adjectives and adverbs

**Degree** marks how a property is evaluated. **Adjective inflection** identifies a form series selected by grammatical context. A local rule can license the series independently of degree.

| Category | Value | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `degree` | `positive` | Base degree expressing the property, as in English *young*. | [UD Degree Pos](https://universaldependencies.org/u/feat/Degree.html) |
| `degree` | `equative` | The property matches a standard, as in Estonian *pikkune* for matching height. | [UD Degree Equ](https://universaldependencies.org/u/feat/Degree.html) |
| `degree` | `comparative` | The degree differs from that of a standard, as in *younger*. | [UD Degree Cmp](https://universaldependencies.org/u/feat/Degree.html) |
| `degree` | `superlative` | The property reaches an extreme in a comparison set, as in *youngest*. | [UD Degree Sup](https://universaldependencies.org/u/feat/Degree.html) |
| `degree` | `absolute-superlative` | Very high intensity without a stated comparison set, as in Spanish *guapísimo*. | [UD Degree Abs](https://universaldependencies.org/u/feat/Degree.html) |
| `adjective-inflection` | `strong` | The series used in German *mit frischem Mut* without an article. | [IDS, Flexion der Adjektive](https://grammis.ids-mannheim.de/kontrastive-grammatik/3627) |
| `adjective-inflection` | `weak` | The series used after the inflected article in German *mit dem frischen Mut*. | [IDS, Flexion der Adjektive](https://grammis.ids-mannheim.de/kontrastive-grammatik/3627) |

The adjective is dative masculine singular in both German phrases. Changing the article changes the adjective ending. The [IDS account](https://grammis.ids-mannheim.de/kontrastive-grammatik/3627) also discusses mixed paradigms assembled from those forms. Leave that analysis local. Where a diminutive or augmentative creates a new entry, use [D27 derivation](architecture.md#decision-register).

## Pronouns and demonstratives

**Obviation** distinguishes third persons in a discourse or construction. **Anaphor type** distinguishes pronominal expressions that relate participants to an antecedent. **Logophoricity** identifies forms specialized for reporting another person’s speech or thoughts.

| Category | Value | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `obviation` | `proximate` | The locally primary third person, as with John in the Western Ojibwe example. | [Ojibwe and Cree, PDF p. 23](https://www.edu.gov.on.ca/eng/document/curricul/ojibwe.pdf#page=23) |
| `obviation` | `obviative` | A secondary third person, as in Western Ojibwe *Fredan* with an obviative suffix. | [Ojibwe and Cree, PDF p. 23](https://www.edu.gov.on.ca/eng/document/curricul/ojibwe.pdf#page=23) |
| `anaphor-type` | `reflexive` | A participant acts on itself in the selected use of *themselves*. | [WALS 106, §2.2](https://wals.info/chapter/106) |
| `anaphor-type` | `reciprocal` | Members of a group stand in a mutual relation in the selected use of *each other*. | [WALS 106, §2.2](https://wals.info/chapter/106) |
| `logophoricity` | `logophoric` | A dedicated report form referring to the attitude holder, as with Ewe *yè*. | [Pearson, exx. 1–4](https://semanticsarchive.net/Archive/DMxMDIxN/.The%20Interpretation%20of%20the%20Logophoric%20Pronoun%20in%20Ewe.pdf#page=2) |
| `logophoricity` | `plain` | Ordinary pronoun in a system with a dedicated logophor. Ewe *e* can still refer to the reported speaker. | [Pearson, exx. 1–4](https://semanticsarchive.net/Archive/DMxMDIxN/.The%20Interpretation%20of%20the%20Logophoric%20Pronoun%20in%20Ewe.pdf#page=2) |

In the cited Western Ojibwe clause, John saw Fred. Both participants remain third person. The nominal contrast alone cannot assign verbal direction or argument roles. [Wari’ example 8](https://wals.info/chapter/106) permits both reflexive and reciprocal readings of the same form. Preserve both when the context leaves the choice open. Check pronominal anaphors separately from verbal voice markers.

A demonstrative may encode **distance** from a reference point, **anchor** identifying whose position matters, and **elevation** relative to the reference point. Each profile specifies which combinations exist.

| Category | Value | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `deictic-distance` | `proximal` | Near the reference point, as in Hunzib *bəd*. | [Diessel, WALS 41, table 2](https://wals.info/chapter/41) |
| `deictic-distance` | `medial` | At intermediate distance, as in Hunzib *bəl*. | [Diessel, WALS 41, table 2](https://wals.info/chapter/41) |
| `deictic-distance` | `distal` | Distant from the reference point, as in Hunzib *əg*. | [Diessel, WALS 41, table 2](https://wals.info/chapter/41) |
| `deictic-anchor` | `speaker` | Distance relative to the speaker, as in the spatial use of Japanese *kono*. | [Diessel, WALS 41, table 3](https://wals.info/chapter/41) |
| `deictic-anchor` | `addressee` | Distance relative to the listener, as in the spatial use of Japanese *sono*. | [Diessel, WALS 41, table 3](https://wals.info/chapter/41) |
| `deictic-anchor` | `both` | Distance relative to both participants, as in Japanese *ano* for something distant from both. | [Diessel, WALS 41, table 3](https://wals.info/chapter/41) |
| `deictic-elevation` | `higher` | Above the reference point in the Andi demonstrative system. | [Forker, table 5](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full) |
| `deictic-elevation` | `level` | At the same height as the reference point in Andi. | [Forker, table 5](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full) |
| `deictic-elevation` | `lower` | Below the reference point in Andi. | [Forker, table 5](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full) |

**Control.** Japanese *sono* in this spatial analysis is near the addressee. A three-term paradigm alone cannot justify treating the middle item as medium distance. Compare [Wolof speaker- and listener-centered forms](https://universaldependencies.org/u/feat/DeixisRef.html). In Andi, omitting the optional elevation suffix leaves elevation open.

## Additional case values

Use C01’s existing `case` category. The definitions give typical uses. Case labels follow the cited inventories except for `causal-final`, which combines cause and purpose. Require local grammatical evidence before assigning a case. An English preposition with the same meaning would be insufficient. [WALS 49, defining case](https://wals.info/chapter/49)

### Relations and circumstances

| Category | Value | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `case` | `partitive` | Unbounded quantity or a Finnish nominal after a numeral. | [UD Case Par](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `distributive` | Distribution over members or intervals, like Hungarian *hetenként*. | [UD Case Dis](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `essive` | Temporary role or state, as in Finnish *lapsena*. | [UD Case Ess](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `translative` | Result of a change, as in Finnish *pitkäksi*. | [UD Case Tra](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `abessive` | Absence, as in Finnish *rahatta* ‘without money’. | [UD Case Abe](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `causal-final` | Cause or purpose, as in Hungarian *tejért*. | [UD Case Cau](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `benefactive` | Beneficiary in the Basque example. | [UD Case Ben](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `considerative` | Item exchanged, such as food in Warlpiri *miyiwanawana*. | [UD Case Cns](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `comparative` | Standard of comparison in the Marathi analysis. | [UD Case Cmp](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `equative` | Standard of likeness in the Turkish analysis. | [UD Case Equ](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `temporal` | Event time, as in Hungarian *éjfélkor* ‘at midnight’. | [UD Case Tem](https://universaldependencies.org/u/feat/Case.html) |

A comparative adjective carries degree. The nominal that supplies its standard can carry case. Neither feature predicts how the other must be expressed.

### Location, direction and paths

| Category | Value | Definition and scope | Evidence |
| --- | --- | --- | --- |
| `case` | `inessive` | Interior location, as in Finnish *talossa*. | [UD Case Ine](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `illative` | Motion into an interior, as in Finnish *taloon*. | [UD Case Ill](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `elative` | Motion from inside, as in Finnish *talosta*. | [UD Case Ela](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `adessive` | At or near something. Finnish also permits surfaces. | [UD Case Ade](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `superessive` | On a surface, as in Hungarian *asztalon*. | [UD Case Sup](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `superlative` | Onto a surface in the Dargwa analysis. | [UD Case Spl](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `delative` | Off a surface, as in Hungarian *asztalról*. | [UD Case Del](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `subessive` | Below a reference object in Lezgian. | [UD Case Sub](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `sublative` | Toward a lower location in Northeast Caucasian terminology. | [UD Case Sbl](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `subelative` | From beneath a reference object in Lezgian. | [UD Case Sbe](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `lative` | Direction toward a target in the Basque analysis. | [UD Case Lat](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `terminative` | Spatial or temporal limit, as in Estonian *jõeni*. | [UD Case Ter](https://universaldependencies.org/u/feat/Case.html) |
| `case` | `perlative` | Path followed, as in Warlpiri *yurutuwana*. | [UD Case Per](https://universaldependencies.org/u/feat/Case.html) |

**Mapping check.** The Hungarian form *hajóra* denotes motion onto a ship despite the conventional local label *sublative*. Keep the local ID and meaning. Never choose a catalog mapping by matching the label alone. The Estonian short illative can stay a form variant unless the author documents a separate case analysis. [UD Case, Sbl and Add](https://universaldependencies.org/u/feat/Case.html)

## Handoff limits

The tables count reusable contrasts once. Keep person and number on the relevant participant, including a possessor, without duplicating catalog definitions. Treat verbal direction, voice and grammatical honorifics in their own domains. Lexical restrictions, alternate analyses, inferred meanings and combinations of values contribute no additional IDs. These research examples support selection and review. They do not authorize a new API or file format.
