# Grammatical descriptions

Use LingvaKit to describe a variety’s word forms, check a selected reading, attach clause and event information, and save those records with phonology and writing. A *prepared reading* is an interpretation you supply, including the words and forms you have selected. These APIs validate and use that interpretation. You supply any alternative readings you want to compare.

| If you want to | Start with |
| --- | --- |
| Validate a supplied reading and inspect how it affects pronunciation | [GrammaticalReading.swift](examples/GrammaticalReading.swift) |
| Declare a word pattern and exception, check agreement, and save the result | [GrammarConfiguration.swift](examples/GrammarConfiguration.swift) |
| Link two local features to the same shared category | [CatalogUsage.swift](examples/CatalogUsage.swift) |
| Check a required feature and compare values for a shared group | [FeatureChecks.swift](examples/FeatureChecks.swift) |
| Save a named feature rule and check it after reopening | [SavedFeatureRules.swift](examples/SavedFeatureRules.swift) |
| Link inflection cells to forms and inspect a selection | [ParadigmCells.swift](examples/ParadigmCells.swift) |
| Check the underlying sounds that express a grammatical value | [RealizationRules.swift](examples/RealizationRules.swift) |
| Check an additional or replacement form in its paradigm cell | [RealizationExceptions.swift](examples/RealizationExceptions.swift) |
| Link a derived entry to its direct base | [Derivations.swift](examples/Derivations.swift) |
| Validate a mixed reading of *she went* | [WholeFormCoverage.swift](examples/WholeFormCoverage.swift) |
| Check slots and alternative orders in a clause pattern | [ConstructionDeclarations.swift](examples/ConstructionDeclarations.swift) |
| Reopen the irregular plural *mice* and follow WRITER to WRITE | [SavedMorphology.swift](examples/SavedMorphology.swift) |
| Validate a clause and a spelling link using whole words | [WholeFormReadings.swift](examples/WholeFormReadings.swift) |
| Check the words and arguments assigned to a sentence pattern | [ConstructionChecks.swift](examples/ConstructionChecks.swift) |
| Reopen *she went* with the same spoken positions | [SavedWholeForms.swift](examples/SavedWholeForms.swift) |
| Distinguish an agreement error from a word order error | [MixedAgreement.swift](examples/MixedAgreement.swift) |
| Give *give up* its own meaning in *she gave it up* | [MultiwordExpressions.swift](examples/MultiwordExpressions.swift) |
| Check the pronunciation associated with a selected use of *read* | [ReadingSpelling.swift](examples/ReadingSpelling.swift) |
| Reopen alternative sentence patterns and repeat their checks | [SavedConstructions.swift](examples/SavedConstructions.swift) |
| Select GIVE UP when *gave* has no internal analysis | [MixedExpressions.swift](examples/MixedExpressions.swift) |
| Trace who did what across active and passive clauses | [EventMeaning.swift](examples/EventMeaning.swift) |
| Look up *read* and compare its three uses | [DictionaryLookup.swift](examples/DictionaryLookup.swift) |
| Save spelling rules, exceptions and alignments | [SavedSpelling.swift](examples/SavedSpelling.swift) |
| Follow an event when a word has no internal analysis | [MixedEvents.swift](examples/MixedEvents.swift) |
| Distinguish a prohibition from the absence of an obligation | [MeaningScope.swift](examples/MeaningScope.swift) |
| Check register and politeness toward different participants | [RegisterPoliteness.swift](examples/RegisterPoliteness.swift) |
| Save the meaning of *gave it up* with each interpretation | [SavedMeanings.swift](examples/SavedMeanings.swift) |
| Check negation and obligation with whole words | [MixedScope.swift](examples/MixedScope.swift) |
| Compare a question and a request with the same wording | [SpeechActs.swift](examples/SpeechActs.swift) |
| Find alignments and exceptions through dictionary lookup | [DictionarySpelling.swift](examples/DictionarySpelling.swift) |
| Save scope and primary speech acts | [SavedScopeAndActs.swift](examples/SavedScopeAndActs.swift) |
| Check one usage condition across entries and forms | [SharedUsageRestrictions.swift](examples/SharedUsageRestrictions.swift) |
| Trace family membership through multiple parents | [FamilyHierarchy.swift](examples/FamilyHierarchy.swift) |
| Inspect expression declarations and recorded uses | [DictionaryExpressions.swift](examples/DictionaryExpressions.swift) |
| Save rules and example context for usage checks | [SavedUsage.swift](examples/SavedUsage.swift) |
| Reopen and revise an example across two varieties | [IntegratedUsage.swift](examples/IntegratedUsage.swift) |
| Split and recombine a family hierarchy | [FamilySplits.swift](examples/FamilySplits.swift) |
| Inspect restrictions linked to entries and forms | [DictionaryUsage.swift](examples/DictionaryUsage.swift) |
| Save ancestry with a language configuration | [SavedFamilies.swift](examples/SavedFamilies.swift) |
| Revise and recheck saved usage in two varieties | [IntegratedSavedUsage.swift](examples/IntegratedSavedUsage.swift) |
| Find saved restrictions through ordinary dictionary queries | [SavedDictionaryUsage.swift](examples/SavedDictionaryUsage.swift) |

Each example is a standalone Swift program. [Build and run an example](README.md#run-the-examples)

## Select catalog definitions for local features

Hungarian *kutyájuk* (“their dog”) describes one dog and multiple owners. The example uses two local keys, `possessed-number` and `possessor-number`. Both link to shared `number` and the form carries a value for each. Roles describe whose number each feature concerns. The values admitted on forms and readings still come from `Grammar.categories`.

Use `Grammar.withCatalog` to attach selections and inspect them through `grammar.catalogUsage`. Refinement text can explain a local use. Write a local rule when the distinction needs to affect a check. A saved catalog records the built-in revision and includes extension definitions and their evidence, so reopening needs only the file.

## Describe a selected reading

`Grammar` declares a variety’s categories, permitted values, and reusable morpheme IDs. `PreparedGrammaticalReading` uses those declarations for one example. It supplies the grammatical words, the morphemes that occur in those words, and a `PhonologicalPhrase` containing the stored sound forms in order.

The Welsh example supplies two readings of the same stored base forms, `ei` and `cath`. The possessor is third-person singular in both readings. The gender of the possessor differs. Each reading links all three values to its single overt occurrence of *ei*. The variety’s phone rules use the preceding morpheme identity to select the noun’s initial phone. The spellings in the table identify the Welsh phrases. The program checks the onset using an illustrative inventory.

| Selected reading | Written Welsh | Initial phone of the noun |
| --- | --- | --- |
| ‘his cat’ | *ei gath* | [ɡ] |
| ‘her cat’ | *ei chath* | [x] |
| Control with a prosodic break between the two supplied forms | | [k] |

Give different readings distinct IDs even if they reuse the same form sequence. A morpheme ID names a reusable declaration. The occurrence ID names one instance within the reading. Feature links use the occurrence ID on the same grammatical word. Use `Grammar.Morpheme.withLicensedBundles` to declare the exact combinations that occurrence may express. A plain `Grammar.Morpheme(id:)` leaves the combinations unspecified. A prepared reading must supply and link a complete licensed combination where bundles are declared.

In the ‘his cat’ reading, `poss.his` is the reusable morpheme ID, `his-cat-possessor` identifies its overt occurrence, and `his-cat-possessor-word` identifies the grammatical word it belongs to.

```swift
let possessor = PreparedGrammaticalReading.MorphemeOccurrence(
    id: "his-cat-possessor", morphemeID: "poss.his", grammaticalWordID: "his-cat-possessor-word",
    spans: [.init(wordIndex: 0, segments: 0..<1)]
)
let features = ["gender": "masculine", "number": "singular", "person": "third"].mapValues {
    PreparedGrammaticalReading.Feature(value: .specified($0), realization: .morpheme(possessor.id))
}
let word = PreparedGrammaticalReading.Word.withFeatures(id: possessor.grammaticalWordID, features: features)
```

### Record what you know

The category’s value and how it is expressed are separate fields on `PreparedGrammaticalReading.Feature`.

| What the description says | Swift expression for a `number` assignment |
| --- | --- |
| An overt morpheme occurrence expresses plural | `.init(value: .specified("plural"), realization: .morpheme("plural-token"))` |
| Plural has explicit zero expression | `.init(value: .specified("plural"), realization: .zero)` |
| The value is plural and its expression is left open | `.init(value: .specified("plural"))` |
| The number value is unknown | `.init(value: .unknown)` |
| The category does not apply | `.init(value: .inapplicable)` |
| The description makes no assertion about number | Omit `number` from `features`. |

An overt occurrence owns one or more nonempty spans. Give each underlying segment exactly one owner when projecting a reading. Explicit zero adds no segment owner. A span uses a zero-based phonological word index and a half-open range within that word. Count the onset, nucleus, and coda of each stored syllable in order. For a syllable with /k/, /a/, and /θ/ in those three positions, `0..<3` covers the syllable and `2..<3` covers /θ/.

Keep three facts separate when your example needs them. Use `grammaticalWordID` for grammatical membership, `spans` for material the occurrence contributes, and `prosodicHost` for a phonological word that hosts it. A host address carries the reading ID and a word index. Spans can be discontinuous, and the host can differ from the word containing the contributed material. The [Chintang fixture](../../Tests/LingvaKitTests/PreparedGrammaticalReadingTests.swift) demonstrates these distinctions.

### Validate and inspect pronunciation

Use `grammar.validate(reading)` for grammatical references, features, and address shape. Use `project` with the owning `Language` to resolve form IDs and check actual segment coverage. When the reading links to a lexicon, use `words.validate(reading)` or `words.project(reading, in: language)` to also check those links.

```swift
let projection = try grammar.project(reading, in: language)
let trace = try language.trace(analyzedPhrase: projection.analysis)
let triggers = trace.applications.map {
    projection.morphemeOccurrenceIDs[$0.triggerOccurrence]
}
```

`trace.phraseTrace.syllables` contains the resulting phones grouped by word and syllable. The projection preserves the original reading. `morphemeOccurrenceIDs` maps the overlay order used by the trace back to reading-local IDs. To look up the overlay index from an occurrence ID, use `projection.overlayIndex(for:)`. The [phrase phonology guide](phrase-phonology.md) covers alignment after word and phrase rules.

When a selected form has no recorded segmentation, use [whole-form coverage](whole-form-coverage.md). Supply its positions in the phrase explicitly. Use [whole-form queries](whole-form-queries.md) to inspect compatible cells and evaluate feature rules on that reading. Detailed projection still requires the missing segmentation. The *she went* example illustrates coverage with a simplified inventory. Its `w` records only the velar component of articulation.

## Describe reusable word forms

[GrammarConfiguration.swift](examples/GrammarConfiguration.swift) uses an invented description of *sta ma* ‘cats arrive’. The stem *ta* means ‘cat’ and *s* expresses plural. The ordinary stem-before-affix pattern fits *tas*. The entry records *sta* as a replacement in that plural scope. The example stores both forms so you can inspect the pattern result and the effective result.

1. Put each meaning in a `WordEntry.Sense` with a stable ID and a gloss. Put each known form in `WordForm`. Sense and form IDs are local to the entry.
2. Record features on the form, and give each overt morpheme on the form a local ID. `order` lists those local IDs in order of contribution. Repeat a local ID to describe a discontinuous contribution. `phonologicalFormIDs` names stored sound forms owned by the same variety. Optional form fields can be omitted when you lack that information.
3. Use `WordStructure.Pattern` for the order rule. `.before` requires all material from the first reusable morpheme to precede the second. `.eitherOrder` allows either order when one fully precedes the other. Use `entryIDs` and `when` to restrict the entries and grammatical values the rule covers.
4. Use `WordStructure.Exception` to connect one form to its pattern as `.additional` or `.replacement`. An additional exception permits its form alongside the normal options. A resolved replacement excludes ordinary peers of that entry with the same resolved values. An unresolved replacement leaves the ordinary peers’ results intact.

```swift
let pluralOrder = WordStructure.Pattern(
    id: "plural-order", order: .before("cat-stem", "plural-affix"),
    entryIDs: ["cat"], when: ["number": "plural"]
)
let replacement = WordStructure.Exception(
    id: "replace-plural", entryID: "cat", formID: "exceptional-plural",
    patternID: pluralOrder.id, effect: .replacement
)
```

Once the entry and both declarations are in `words`, check each form separately.

```swift
let regular = try words.check(entryID: "cat", formID: "regular-plural", patternID: "plural-order")
let exceptional = try words.check(entryID: "cat", formID: "exceptional-plural", patternID: "plural-order")
```

| Form | `patternOutcome` | `outcome` |
| --- | --- | --- |
| *tas* | `.fits` | `.conflicts` |
| *sta* | `.conflicts` | `.licensedByException` |

Check `exceptionIDs` to find the declarations behind either result. `.insufficientInformation` means the supplied description cannot settle the check. `.notApplicable` means the pattern falls outside the form’s scope or its order condition has no relevant morpheme pair. Select a form for a reading using `PreparedGrammaticalReading.Word.withLexicalReference`, with the entry ID and any selected sense and form IDs. Validating, projecting, or reopening the reading checks the lexical links and their evidence. Call `check` separately when your application needs to enforce a specific pattern and its exceptions.

Keep *wrote* under WRITE. To record WRITER as a separate entry formed from WRITE, add a [derivation link](derivations.md). The link supports direct lookup from either entry.

## Link inflection cells to forms

A word entry identifies a lexeme across its inflected forms. Use `WordEntry.withParadigm` to record the entry’s cells. Each cell has an entry-local ID, a nonempty bundle of local feature values, and zero or more form IDs from the same entry. Construct a `WordStructure` to validate the cells and their links against the variety’s grammar. Two cells can link to the same form, as with singular and plural *sheep*. A single cell can list multiple variants, as with past-tense *learned* and *learnt*. [ParadigmCells.swift](examples/ParadigmCells.swift)

Use `entry.formState(for:)` to check a particular bundle.

| What the author supplied | Form state |
| --- | --- |
| No cell for that bundle | `.unrecorded` |
| An available cell with no linked forms | `.unknownForm` |
| An explicit gap for that entry | `.unavailable` |
| An available cell with linked forms | `.knownForms` with the form IDs |

Use `LexicalReference.selectingCell` to select an available cell, with or without a form. Supply a form ID only when the cell links to that form. Inspection through `words.inspectParadigm(on:in:)` reports the explicit selection, the form ID, and the evidence and candidates. With no cell selected, the supplied form and values can narrow the candidates. Even if only one candidate remains, the selection stays open. Selecting a cell with several forms also leaves the form open until the reading explicitly chooses one.

The selected cell supplies its values to feature checks and agreement. On feature-check results, inspect `evidence.cell` to see the cell value and its path. Form and occurrence claims remain separately inspectable. A cell declares a grammatical use. Detailed analysis still requires morpheme links and segment ownership. For an unsegmented form, `inspectParadigmWithCoverage` and `checkFeaturesWithCoverage` validate the spoken positions before checking the evidence. A single compatible cell remains unselected until the caller selects it.

## Check required features on a word

Use `WordStructure.checkFeatures(_:on:in:comparison:)` on a supplied reading. A rule has a local ID, optional conditions, and one required local category. Each condition gives its allowed local values. Omit `allowedValues` on the requirement to accept any known applicable value. Shared catalog links provide definitions and leave the choice of rules to the variety. The call validates the whole reading first and preserves its existing errors for broken references, inconsistent values, and incomplete exact morpheme bundles.

```swift
let rule = WordStructure.FeatureRule(
    id: "first-person-group",
    when: ["person": ["first"], "pronoun-number": ["two", "many"]],
    require: "listener-inclusion"
)
let result = try words.checkFeatures(rule, on: "pronoun", in: reading)
```

In the Lavukaleve example, the selected form *mel* supplies listener inclusion when the occurrence leaves it open. Read `result.requirement.evidence.value` for the resolved value. Inspect `form` and `occurrence` for the original feature, its expression link, and its path. Form paths start at `entries` in the word structure. Occurrence paths start at `words` in the reading. An omitted feature has a nil `feature`. Explicit uncertainty has a feature whose value is `.unknown`. [FeatureChecks.swift](examples/FeatureChecks.swift)

The check returns `.notApplicable` when a known condition excludes the word, even if another condition is unknown. Unresolved scope or a missing required value gives `.insufficientInformation`. In scope, an inapplicable or disallowed required value gives `.conflicts`. The results for the individual conditions and requirement remain inspectable.

To compare two features in the same query, pass a `FeatureComparison` naming both word IDs and local category keys. Supply `.sameGroup` explicitly when both features describe the same group in this reading. Use `.differentGroups` to put the comparison outside scope, or `.unknown` when group identity is unresolved. A rule with no comparison has no group requirement. Equal values fit when the keys match. For different keys, supply all allowed left–right pairs. An explicit empty list permits no pair. The comparison retains both sources and never transfers a value or its expression from one word to the other.

The endpoints must identify distinct uses. Repeating the same word ID and local key throws at `comparison/right`. Two different local keys on the same word can still be compared.

When a query includes a comparison, the overall outcome covers both checks. Known exclusion by a condition or group relationship puts the query outside scope. If scope remains unresolved, the result stays open. In scope, either check can conflict. Both must fit for the query to fit.

### Save and revise a named feature rule

Use `WordStructure.withFeatureRules` to attach named rules to the variety. Each rule has a unique ID, zero or more conditions, one required local category and optional allowed values. The factory checks each declaration against the grammar. An empty condition map applies unconditionally. When allowed values are omitted, any known applicable value satisfies the requirement.

After reopening a configuration at version 25 or later, look up a rule in `words.featureRules` by ID and pass the result to `checkFeatures`. A saved description can contain readings that conflict with a rule. The check runs when the caller selects it. Comparisons, relationships and results belong to the individual call. Ad hoc rules still work independently.

To revise or remove a rule, reconstruct the word structure with the desired rule array and reuse its grammar, entries, patterns and exceptions. Use `withRealizationRules` to retain realization rules or `withRealizationExceptions` to retain rules and their exceptions. To retain [derivation links](derivations.md), apply `replacingDerivations(originalWords.derivations)` to the rebuilt structure. If the description includes clauses, rebuild the clause structure with that same word structure. Keep the existing rule ID when revising its conditions or allowed values. [Runnable example](examples/SavedFeatureRules.swift) · [Version 25 records](../project/catalog-persistence-proposal.md)

## Check how a grammatical value is expressed

A realization rule names a local category and value, such as plural number. Restrict its scope with `entryIDs` and additional category–value conditions in `when`. Omit `entryIDs` if the rule can apply without an entry selection. Attach rules with `WordStructure.withRealizationRules`, alongside any order patterns, exceptions, and feature rules. An overt expectation lists the ordered underlying phoneme IDs and can also require the grammatical morpheme ID. Use `expected: .zero` to require explicit zero expression.

```swift
let pluralS = WordStructure.RealizationRule(
    id: "plural-s", category: "number", value: "plural", entryIDs: ["cat", "hat"],
    expected: .overt(phonemeIDs: ["s"], morphemeID: "plural-suffix")
)
let words = try WordStructure.withRealizationRules(grammar: grammar, entries: entries, realizationRules: [pluralS])
let result = try words.checkRealization(ruleID: "plural-s", on: "noun", in: reading, using: language)
```

In the English example, *cats* and *hats* fit the same marker rule even though the stored *hats* form leaves morpheme order unrecorded. The altered *cats* reading still supplies plural after the stem. Its linked marker contains /z/, so the realization check conflicts. The rule covers the two named entries. [RealizationRules.swift](examples/RealizationRules.swift)

The check validates the reading and its segment coverage before returning an outcome. A query or a new language description also checks every declared rule’s phoneme IDs against the variety’s inventory. A known mismatch in scope gives `.notApplicable`, even when another condition is unknown. Unresolved scope gives `.insufficientInformation`. Once the scope fits, the check compares the expected and supplied expression. It follows the target feature’s explicit link to the reading occurrence, then compares all underlying phoneme IDs from its spans in phrase order, keeping repeated IDs and separated spans. Later phonetic changes and spelling play no part in this comparison.

Inspect `conditions`, `target`, `expected`, `observed`, and `reason` to see what the check used. The result retains feature values and paths from the selected cell, form, and reading occurrence. An overt observation includes the grammatical morpheme ID, the reading-local occurrence ID, its path and spans, and the phoneme IDs. A cell can establish the value while expression stays unresolved. A form-only link identifies the form-local marker and its grammatical morpheme. It can conflict with a zero rule or a different required morpheme ID. Comparing sounds requires a reading link, even when the reading has only one plausible occurrence. An explicit `.zero` feature annotation on either validated source supplies evidence for the zero rule. Leaving expression unasserted can yield `.insufficientInformation`.

## Check additional and replacement forms

Declare a `WordStructure.RealizationException` for one entry, paradigm cell, named realization rule, and form linked to that cell. Use `.additional` to license the exceptional form alongside regular choices, as with *learnt* in a variety that also accepts *learned*. Use `.replacement` to license the form and block ordinary peers in that scope. Complete replacements and additional forms can coexist. Each variety supplies its own exceptions, even when two varieties belong to the same family and reuse local IDs.

```swift
let replacement = WordStructure.RealizationException(
    id: "mouse-plural-replacement", entryID: "mouse", cellID: "plural", formID: "mice",
    ruleID: "plural-after-sibilant", effect: .replacement
)
let words = try WordStructure.withRealizationExceptions(
    grammar: grammar, entries: entries, realizationRules: rules, realizationExceptions: [replacement]
)
let result = try words.checkRealizationWithExceptions(
    ruleID: "plural-after-sibilant", on: "noun", in: reading, using: language
)
```

An exception applies when the rule is in scope and the reading explicitly selects both the cell and the form. Otherwise the regular result stands. An exception uses stored evidence from its cell and form to establish the rule's value and conditions. A known whole form can qualify with its internal structure unrecorded. Any morphemes that the form records must have complete required bundles. If a form in the exception scope names spoken forms, those references must resolve in the variety. Information supplied only in the reading cannot complete the stored exception.

Read `regular` for the full marker check and `outcome` and `reason` for the effective result. Use `exceptionIDs` to find licensing or blocking declarations and `unresolvedExceptionIDs` to find incomplete claims. Only complete replacements block ordinary peers. If the selected form's own exception is incomplete, a regular fit still counts when no complete replacement blocks it. Otherwise that form's effective result stays unresolved. Validation errors from the regular check still throw.

The Swift example licenses *mice* while leaving its regular suffix check unresolved. It includes a deliberately regularized *mouses* solely to show a regular fit blocked by the replacement. You can describe *mice* without entering a regularized competitor. [RealizationExceptions.swift](examples/RealizationExceptions.swift)

## Describe a clause and check agreement

Declare reusable grammatical relations, semantic roles, and agreement constructions in `ClauseStructure`. Attach the selected construction and predicate to a clause in `ClauseReading`. The synthetic example identifies the cats as the subject of *ma* and the participant that arrives. The predicate has a known plural value with explicit zero expression, so the example asserts agreement without adding a segment for it.

Use phrase membership to describe structure and `wordOrder` to record the overt grammatical words in surface order. A clause argument can point to an overt word or phrase, be explicitly `.unexpressed`, or have `.unknown` expression. An event links participants to roles and can name the corresponding argument in that event’s clause. Several events can refer to the same participant through different arguments.

```swift
try clauses.validate(clauseReading)
let agreement = try clauses.checkAgreement(in: clauseReading, clauseID: "arrival-clause")
// agreement.outcome == .fits
// agreement.expected == ["number": "plural"]
```

`validate` checks authored structure and evidence. Call `checkAgreement` for each clause whose agreement result matters to the application. The result includes the source argument or fixed default when the construction selects one. Controllers are examined in declared order. With controller rules, set `argumentsComplete: true` when the supplied arguments are complete. An incomplete list, competing eligible arguments, or unresolved evidence about a higher-priority candidate can leave the result `.insufficientInformation`. A fixed default applies when all declared controller candidates are known to be ineligible.

Agreement for a direct word argument uses the known values on the selected cell and lexical form, the word occurrence, and direct references to that word. Contradictory claims on the same word throw a validation error. A phrase argument supplies values for the phrase itself. A mismatch between the predicate and the selected controller or default yields `.conflicts`, as can explicit inapplicability of a required category. A selected construction without an agreement rule yields `.notApplicable`.

To check whether a proposed pattern is internally consistent, use [construction declarations](construction-declarations.md). This operation checks the declaration itself. Use [construction checks](construction-checks.md) for a detailed reading and explicit assignments. In the example’s unexpressed-subject case, the spoken token `s` is still present but has no assignment to that argument. The example tests the assignment, without inferring subjecthood from a label or position.

For a reading such as *she went*, [whole-form clause and writing checks](whole-form-readings.md) can use explicit spoken positions. Supply the same coverage to each operation. [Check construction and agreement](mixed-agreement.md) independently. In the present-tense example, *she run* satisfies the word order rule and conflicts with the agreement rule.

Select a multiword expression on a [detailed reading](multiword-expressions.md) or [a reading with whole forms](mixed-expressions.md) to record a meaning for separated components. In *she gave it up*, *gave* remains a form of GIVE and *it* fills the object position. Bind the selected sense to an event on a [detailed reading](event-meaning.md) or a [mixed reading](mixed-events.md) to inspect its participants and roles. Supply negation and obligation in the intended order on [detailed readings](meaning-scope.md) or [mixed readings](mixed-scope.md). An omitted scope leaves the analysis open.

Use [register and politeness checks](register-politeness.md) on either kind of reading. Supply a condition on an entry or form and the context for a specific word. To reuse a condition, link a [shared restriction](shared-usage-restrictions.md) to several entries or forms and select it explicitly for the check. Inspect the listener and referent separately even if one person fills both roles. Supply a [primary speech act](speech-acts.md) separately for each clause. An interrogative can express a request, ask a question or leave the intention open.

## Save and reopen the description

Version 26 saves paradigm cells and their selections, realization rules, realization exceptions and derivations. Clauses reuse the same word structure. After reopening, run the checks again to inspect the results. See [saved morphology](saved-morphology.md). Version 27 adds [whole-form claims on the prepared reading](saved-whole-forms.md). Retrieve them by reading ID from `wholeFormsByReadingID` after reopening.

Version 28 stores [sentence patterns and their assignments](saved-constructions.md). Several interpretations can share one prepared reading and select different patterns. Call `checkSavedConstructions(in:language:)` on the reopened description for each interpretation. [Dictionary inspection](dictionary-lookup.md) follows the explicit lexical links on the shared reading.

Version 29 stores [spelling conventions, exceptions and alignments](saved-spelling.md). Inspect the [dictionary spelling evidence](dictionary-spelling.md) and recheck the selected word after reopening with `checkStoredReadingSpellingConvention`.

Version 30 stores [expression declarations and meaning selections](saved-meanings.md). Call `resolveSavedMeanings(in:language:)` on the reopened description for each interpretation. For a scope check, pass that interpretation’s `eventBindings` and `expressionUses`, the clause structure’s `expressions` and the scope analyses you want to check.

Use [dictionary expression lookup](dictionary-expressions.md) to see declarations linked to an entry, including ones with no recorded uses.

Version 31 stores [scope and primary speech acts](saved-scope-and-acts.md). Attach them to each interpretation with `ClauseReading.withScopeAndActs`. After reopening, call `resolveSavedScopes(in:language:)` and `resolveSavedSpeechActs(in:language:)` on the description.

Version 32 stores [usage restrictions and examples](saved-usage.md). Add rules and links with `ClauseStructure.withUsageRestrictions` and record selections with `ClauseReading.withUsageSelections`. Call `checkSavedUsage(in:language:)` after reopening. Missing evidence can still leave a requirement unresolved. [Dictionary queries](saved-dictionary-usage.md) show saved links automatically. Use the [explicit view](dictionary-usage.md) to inspect a separate set of restrictions.

The [version 31 example](integrated-usage.md) supplies usage rules after reopening. The [version 32 example](integrated-saved-usage.md) reopens saved rules and context, then revises both a rule and a speech act. To keep the ancestry of both varieties in the file, use a [version 33 configuration](saved-families.md).

The example links the authored spelling `sta ma` to its supplied sound sequence and prepared reading. Use `WritingDescription` and the writing lookup APIs to inspect those links. A spelling can refer to more than one reading when you supply the alternatives. [Writing alongside speech](README.md#describe-writing-alongside-speech)

```swift
let description = try LanguageDescription(
    language: language, clauses: clauses, readings: [reading],
    clauseReadings: [clauseReading], writing: writing
)
let entry = try LanguageConfiguration.Entry(language: language, description: description)
try LanguageConfiguration(entries: [entry]).save(to: url)
let reopened = try LanguageConfiguration.load(from: url)
```

`ClauseStructure` already contains the word structure, so you can omit the `words` argument in this example. Put a prepared reading in the entry’s `readings` list once. A clause reading and a writing description that use it must supply that same reading, and the file stores references by ID. Use `LanguageConfiguration.load(from:)` to retrieve grammar and writing alongside the base `Language`. The [configuration guide](README.md#configuration-files) explains versioned files and related varieties.

## Locate validation errors

For in-memory grammar checks, `Grammar.ValidationError` gives a `path` and a `reason`. The Welsh program deliberately contradicts the selected possessor morpheme and reports `words/0/features/gender/value`, the gender value on the first word of the reading. `AnalyzedPhonologicalPhrase.ValidationError` can report a bad span or missing segment owner during projection. When loading a file, `LanguageConfigurationError.invalidField` can supply the variety ID and a path into the saved description. Keep the path components for field selection in an editor. The localized description is suitable for display.
