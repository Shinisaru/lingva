# Register and politeness

Use `ClauseStructure.checkUsage` to check a selected word occurrence against an authored `UsageCondition` and an independently supplied `UsageContext`. The occurrence's lexical reference selects the entry and may select a form and a sense. A condition addresses an entry in one variety, with an optional form restriction. An entry-level condition preserves any form and sense already selected on the occurrence.

A requirement names a dimension and accepts one or more local labels. Dimensions cover register, addressee count and politeness directed toward a speaker, addressee or referent. The caller supplies the labels and any known participant IDs. Each ID addresses the participants of the supplied clause reading. The same participant can fill two roles. Role-specific evidence can also be supplied when that person's identity is unknown. A role's identity and its politeness evidence are independent, and a known participant alone leaves the evidence for that role open.

The check retains the selected lexical records, the supplied context, resolved participants and each observed value in requirement order. A known value outside the accepted set conflicts. An omitted required value gives `.insufficientInformation`. One conflict decides the overall outcome while any missing evidence stays visible at its requirement. With no authored requirements, the result is `.unconstrained`. Unknown references and malformed labels throw a `Grammar.ValidationError` at the authored field, such as `context/participants/referent` or `condition/formID`. The standard entry point validates detailed readings. Supply `language` and `wholeForms` for readings with explicit whole-form coverage. See [whole forms in readings](whole-form-readings.md).

## German address

The familiar form *du* addresses one person and *ihr* several. Polite *Sie* can address one or several. The example checks the two familiar forms against supplied counts and leaves the count unrestricted for *Sie*. Its plural grammatical agreement leaves the number addressed open, and an omitted count stays missing in the result. The participant ID `audience` can stand for one person or a group in this fixture. The spelling *Sie* here identifies the selected polite address form. [Helmbrecht, WALS chapter 45, §1](https://wals.info/chapter/45)

## Japanese listener and referent

The constructed example selects the sense ‘eat’ on either verb entry and holds a third-person eater and a different listener fixed. The plain and referent-honorific stems have separate entries. The table records the positive markings supplied by the example. An unmarked axis establishes no negative judgment. [Pizziconi, §3.2 and tables 3.1–3.2](https://eprints.soas.ac.uk/7279/1/honorifics_the_cultural_specificity_of_a_universal_mechanism_in_japanese.pdf#page=4) · [Agency for Cultural Affairs, p. 8](https://www.bunka.go.jp/seisaku/kokugo_nihongo/kyoiku/seikatsusha/h24_nihongo_program_a/pdf/a_43.pdf#page=8)

| Form | Listener politeness | Honorific for the eater |
| --- | --- | --- |
| 食べる (*taberu*) | Unmarked | Unmarked |
| 食べます (*tabemasu*) | Marked | Unmarked |
| 召し上がる (*meshiagaru*) | Unmarked | Marked |
| 召し上がります (*meshiagarimasu*) | Marked | Marked |

Assign each marking its own role even when the listener is also the eater. An independently supplied register can conflict with a locally authored condition even if both honorific dimensions fit. Such a condition describes the author's context labels. The checker draws its evidence from the supplied context.

Run [RegisterPoliteness.swift](examples/RegisterPoliteness.swift) with the [public example instructions](README.md#run-the-examples). The example uses handle IDs and placeholder segment spans to isolate the usage checks. Its results are in memory. Supply the [primary speech act](speech-acts.md) independently. To reuse a condition across entries, see [shared usage restrictions](shared-usage-restrictions.md). You can [save usage evidence](saved-usage.md) and [inspect linked restrictions in the dictionary](dictionary-usage.md).
