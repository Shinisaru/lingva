# C01 · Initial grammatical catalog

**Original shortlist.** These **12 categories and 46 values** form part of the [approved C01b inventory](catalog-research.md). The first nine cover the contrasts named in [C01](toolkit-implementation-roadmap.md#1-grammatical-categories). Add definiteness for the Arabic fixture, verb form for English *read*, and polarity so we can record negative marking independently of what it negates. Evidentiality illustrates an extension to this original shortlist. The expanded catalog includes it and uses a different example to test extensibility.

[D28](architecture.md#decision-register) and [R36](requirements.md#approved-scope-from-the-project-owner) settle the catalog approach and the requirement for real-language evidence. The approval covers the inventory. Swift types, storage and implementation remain open.

## What an author would select

Imagine describing pronouns for a group that includes the speaker. First select the number distinctions the language makes. Then decide whether different forms mark the listener's inclusion. The second choice cannot be deduced from the first.

| Selected profile | Two people | More than two | What to check |
| --- | --- | --- | --- |
| English | *we* | *we* | The same plural pronoun can include or exclude the listener. Neither use needs a clusivity feature. |
| Hmong Njua | *wb* | *peb* | Dual and plural suffice. Requiring clusivity for a dual would reject a valid description. |
| Lavukaleve, listener excluded | *el* | *e* | Dual and plural each combine with exclusive. |
| Lavukaleve, listener included | *mel* | *me* | Dual and plural each combine with inclusive. |

These are selected independent pronoun contrasts. See [Cysouw, WALS 39, §§1.3 and 1.5, example 4](https://wals.info/chapter/39). English plural admits two here. The other two profiles use plural for more than two. The shared definition stays the same while each profile supplies its own range.

In this example, morphology links *mel* to first person, dual and inclusive. Syntax can use number in agreement without also requiring clusivity on the verb. A construction must say which features it checks. The author supplies the form and construction.

## Core inventory

A code in the first column is a proposed stable category ID. Each value ID is scoped to its category. For example, `dual` belongs to `number`. The IDs are independent of display names and existing variety-local IDs. Each linked source covers the category and its listed values unless a second source is identified. Definitions give typical uses. The examples below show why they cannot serve as universal rules.

### Participants and quantity · 10 values

| Category and evidence | What it describes | Value IDs and definitions |
| --- | --- | --- |
| [`person`](https://universaldependencies.org/u/feat/Person.html) | Grammatical relation to the speech participants. | `first` includes the speaker. `second` addresses the listener or listeners. `third` typically refers to others. |
| [`number`](https://universaldependencies.org/u/feat/Number.html) | Grammatical distinctions in quantity. | `singular` typically one. `dual` exactly two. `trial` exactly three. `paucal` a relatively small group. `plural` the general multiple category, with its range defined locally. |
| [`clusivity`](https://wals.info/chapter/39) | Whether a speaker-containing group includes the addressee. | `inclusive` includes the addressee. `exclusive` leaves the addressee out. |

Grammatical features alone do not always identify the people involved. German polite *Sie* can address one or several people. Leave addressee count open without further evidence. [Helmbrecht, WALS 45, §1](https://wals.info/chapter/45)

### Nominal distinctions · 18 values

| Category and evidence | What it describes | Value IDs and definitions |
| --- | --- | --- |
| [`case`](https://universaldependencies.org/u/feat/Case.html) | The grammatical relation of a nominal expression to its surroundings. | Twelve values are detailed below. |
| [`gender`](https://wals.info/chapter/30) | A classification of nouns reflected in agreement. | [`masculine` and `feminine`](https://universaldependencies.org/u/feat/Gender.html) name classes conventionally associated with male and female referents respectively, often including inanimate nouns. `neuter` distinguishes a class outside that opposition. `common` groups nouns together in contrast with neuter in a common–neuter system. |
| [`definiteness`](https://universaldependencies.org/u/feat/Definite.html) | How an expression presents the identifiability of its referent. | `definite` presents the referent as identifiable in context. `indefinite` introduces or describes a referent without requiring that identification. |

**Case values.** The [case inventory and examples](https://universaldependencies.org/u/feat/Case.html) document all twelve distinctions. These are comparison points for selecting a local analysis.

| Group | Proposed value IDs and typical uses |
| --- | --- |
| Core relations | `nominative` marks subjects in a nominative–accusative pattern. `accusative` marks the transitive object in that pattern. `ergative` marks the transitive subject in an ergative–absolutive pattern. `absolutive` groups the intransitive subject with the transitive object. |
| Dependents and address | `genitive` marks a nominal dependent such as a possessor. `dative` commonly marks a recipient. `vocative` marks direct address. |
| Means and company | `instrumental` marks the means used. `comitative` marks an accompanying participant. |
| Space | `locative` marks location. `allative` marks motion toward a goal. `ablative` marks motion away from a source. |

The [Hindi fixture](../../Tests/LingvaKitTests/ClauseAgreementTests.swift), following [Bhatt, example 43](https://people.umass.edu/bhatt/papers/mit-nov2007-handout.pdf#page=14), includes a nominative object controlling agreement. Inferring subjecthood from nominative case would change the result. The [Arabic fixture](../../Tests/LingvaKitTests/WritingArabicTests.swift) links nominative and indefinite to one ending. Do not require a separate marker per category.

**Noun classes.** Start with one shared agreement category for gender and agreement-based noun classes. Preserve local names and numbered class IDs. For instance, [Bantu classes 1 and 2](https://universaldependencies.org/u/feat/NounClass.html) can contrast singular and plural. Keep class and number separately inspectable and link them in the variety. The four named gender values are optional. A numeral classifier by itself gives no evidence of agreement. A separate class dimension can be added if a documented analysis requires both.

### Verb and clause distinctions · 18 values

| Category and evidence | What it describes | Value IDs and definitions |
| --- | --- | --- |
| [`tense`](https://universaldependencies.org/u/feat/Tense.html) | Grammatical location in time relative to an anchor, often the moment of speech. | `past` typically precedes the anchor. `present` overlaps it. `future` follows it. |
| [`aspect`](https://wals.info/chapter/65) | How a situation is viewed in its temporal development. | `perfective` presents the situation as a whole. `imperfective` allows an internal view, including ongoing or habitual situations. |
| [`mood`](https://universaldependencies.org/u/feat/Mood.html) | A grammatical contrast in how a proposition or directive is presented. | `indicative` is the ordinary form in many assertions. `imperative` is a directive form. `subjunctive` is licensed by particular contexts such as wishes or dependent clauses. `conditional` is a form used for contingent or hypothetical outcomes. |
| [`voice`](https://universaldependencies.org/u/feat/Voice.html) | How a predicate's participants are expressed as grammatical arguments. | `active` gives the baseline argument pattern. `passive` demotes or suppresses the corresponding active subject. `middle` marks a construction in which the subject is centrally involved or affected, as defined locally. |
| [`verb-form`](https://universaldependencies.org/u/feat/VerbForm.html) | The grammatical form of a verb in a construction. | `finite` typically carries the clause’s tense, mood or agreement and can serve as its main verb. `infinitive` is a nonfinite form often used as a complement. `participle` is a verbal form used in constructions such as modifiers and compound tenses. `converb` is a dependent verbal form typically used adverbially. |
| [`polarity`](https://universaldependencies.org/u/feat/Polarity.html) | Grammatical marking of affirmation or negation. | `positive` is the affirmative member of a contrast. `negative` marks negation. |

**Boundaries worth preserving**

- **Tense and time.** Finnish can use the same present form for today and tomorrow. A future reference alone cannot supply a future-tense feature. [WALS 67, examples 1–2](https://wals.info/chapter/67)
- **Aspect.** A perfect such as *has read* is distinct from perfective aspect. Progressive and habitual forms can require finer distinctions. Keep the initial contrast small so a single choice does not preclude documenting coexisting distinctions separately. [WALS 65](https://wals.info/chapter/65) and [WALS 68](https://wals.info/chapter/68)
- **Mood and intent.** In an authored reading of *Could you close the door?*, the request belongs to pragmatics. Its communicative purpose alone supplies no imperative marking.
- **Voice and arguments.** Kannada has passive constructions with and without promotion of the object. Preserve the supplied relations in each. [WALS 107, examples 3–4](https://wals.info/chapter/107)
- **Form and tense.** In *I read it yesterday* and *I have read it*, the two uses of *read* sound alike. Only the first is a finite past in these analyses. Preserve the existing [English fixture's](../../Tests/LingvaKitTests/IntegratedReadConfigurationTests.swift) local `base`, `past` and `past-participle` IDs. The last can refine `participle`. Mapping the local `past` to a tense alone would discard its role in the paradigm.
- **Polarity and scope.** *Must not leave* and *does not have to leave* both contain negation. Keep the two scopes distinct in E03. An omitted feature supplies no affirmative assertion.

## Extension and acceptance examples

**Documented extension.** A variety can add `evidentiality`, the grammatical marking of how information was acquired. For a narrow Tuyuca example, `nonvisual-sensory` marks information obtained through a sense other than sight. A speaker hearing a motor is one instance. The marker also conveys other grammatical information. Preserve those feature links to the same occurrence. This is a partial example of the system, outside the 12 built-ins. [De Haan, WALS 77, §1, example 3](https://wals.info/chapter/77)

**Negative control.** An author supplies a category called `moon-phase` with only a fictional grammar as evidence. Exclude it from the fictional-language profile under R36. The failure is the absence of a documented grammatical contrast in a real language. A translation of a word meaning “moon” would still be insufficient. A reviewer must assess the linguistic evidence. Software can check that references resolve.

| Supplied evidence | Expected inspection or check |
| --- | --- |
| English *we* with no clusivity field | Fits the pronoun profile. No listener inclusion inferred. |
| Hmong Njua *wb* with dual only, as far as number and clusivity are concerned | Fits. No demand for clusivity. |
| Lavukaleve dual, no form or clusivity evidence, selected pattern requires clusivity | Insufficient information. Do not guess a form. |
| Lavukaleve *mel* with explicit exclusive | Conflict. *Mel* with inclusive fits. |
| A third-person form outside the first-person clusivity rule | Rule outside scope. |
| One local profile narrows the range of plural | Other profiles and the shared definition stay unchanged. |
| A known category with a value absent from the selected local inventory | Reject that local assignment even if the value exists in the catalog. |
| A legacy description with local IDs alone | Preserve its existing interpretation and round trip. Review R36 attestation when selecting categories for a fictional profile. |

## Relationship to the expanded inventory

The shortlist proposes representing agreement-based noun classes through local values of `gender`. The three additions beyond the roadmap minimum let us cover existing fixtures and the planned negation checks. Every variety selects only the distinctions it uses. Documented additions remain possible without expanding the built-in set for everyone.

C02 needs an additive Swift API proposal consistent with the [B03 compatibility brief](toolkit-compatibility-brief.md). No wire format or schema version is selected here.
