# Grammatical model developer handoff

For current usage and runnable Swift examples, start with [Grammatical descriptions](../lingvakit/grammar.md).

The grammatical model can hand LingvaKit a resolved phrase reading and an analysis of which morpheme owns each underlying segment. The variety supplies the phone rules. The analyzed trace gives the caller both the resulting pronunciation and evidence linking it to the supplied occurrences. This is the contract implemented for R20 and D15. The grammatical model itself is M2. [Requirements](requirements.md#approved-scope-from-the-project-owner) · [Architecture decisions](architecture.md#decision-register) · [Product roadmap](roadmap.md)

## First assignment — design a selected grammatical reading

Start with a short model proposal for the existing Welsh `ei cath` example. Describe the two possessive readings over the same stored forms and show how stable morpheme identities, individual occurrences, and grammatical values relate. Include a control reading and state the expected grammatical and phonological results independently of the proposed Swift model.

Check the proposal against the Chintang example below. It must keep grammatical word membership, the segments a morpheme contributes, and its prosodic host separate. Include one synthetic case where a grammatical value is expressed without an overt segment. Explain how the grammar can represent it while the existing phonology overlay continues to require nonempty spans.

Use the [batched grammar roadmap](grammar-roadmap.md) to reconcile the draft with the approved scope and prepare each batch for code review. Bring breaking API or format changes to the Product Manager. Grammar generation, pronunciation from generated forms, dictionary compilation, and the MCP questionnaire follow their own roadmap steps.

## Prepared-reading API

`Grammar` declares a variety's morphemes, categories and values. A `PreparedGrammaticalReading` supplies grammatical word occurrences, their feature assignments, overt morpheme occurrences, and a phrase of already selected forms. Each overt occurrence keeps its grammatical membership, input segments and any asserted prosodic host separately. A value can name an overt occurrence that expresses it, state explicit zero expression, or leave its expression unasserted. Multiple values can name the same overt occurrence.

`grammar.validate(reading)` checks grammatical references, licensed value bundles and address shape using the reading alone. A morpheme with licensed bundles requires a complete licensed combination of the values the reading links to its occurrence. Segment bounds and ownership depend on the resolved forms in the variety.

## Describe word structure

`WordStructure` joins a variety's existing `Grammar` to authored word entries, patterns and exceptions. Each `WordEntry` has local sense and form IDs. A `WordForm` can record values, its overt morphemes, the order of their contributions and the phonological forms those contributions occupy. Repeat a local morpheme ID in the order to describe a discontinuous contribution. Omission leaves that information unrecorded.

`check(entryID:formID:patternID:)` checks one stated order pattern within its entry and feature scope. A pattern can require that all parts of one morpheme precede the other, or allow either order. The check distinguishes a fit, a conflict, missing information and a pattern that does not apply. This check is separate from looking up or storing a known form.

An exception identifies the entry, form and pattern it affects. Its value scope comes from the exact declared values of its form. An additional exception makes its named form available alongside the ordinary options. A replacement excludes unlisted peers only when both forms have resolved value scopes and those values match. An unresolved replacement returns insufficient information for its named form and leaves the peer's check unchanged. Multiple explicitly excepted forms in a resolved scope remain available. A check retains the ordinary pattern result and the IDs of exceptions that affected it.

Use `PreparedGrammaticalReading.Word.withLexicalReference` to link a grammatical word to its entry and, when selected, a sense and known form. `WordStructure.validate` checks whether the evidence from the form and the reading can hold together in a licensed bundle. Form membership and phonological form references can be omitted. When both are specified, they must agree on whether the form has overt material. `WordStructure.project` retains the lexical references in the original reading while using the existing phonology overlay. Decisions about how to choose or generate forms follow toolkit acceptance under R29.

## Describe clauses and events

`ClauseStructure` uses the variety's `WordStructure` and declares grammatical relations, semantic roles and agreement constructions. A `ClauseReading` keeps the supplied grammatical reading and adds nested phrase membership, clauses with selected predicates and arguments, and an optional overt word order. An event links participants to semantic roles and can identify the corresponding argument in its clause. The same participant can take part in several events through different arguments.

An unexpressed argument can retain its grammatical relation and a supplied participant link without adding a word. An unknown expression leaves its realization unresolved. Use `ClauseStructure.validate` for reference and evidence checks. A supplied overt order accounts for all overt words and respects their relative order when all material from one word clearly precedes the other. The order and phrase membership are recorded separately.

`checkAgreement(in:clauseID:)` checks the selected construction against the supplied features. A construction can examine controller relations in priority order, test conditions such as case, and compare the selected argument's values with the predicate. The check reconciles known values from the selected lexical form, the word occurrence and every direct argument reference to that same word. Phrase arguments use values declared for the phrase as a whole. When a construction names controller candidates, the author must mark the argument list complete for the check to resolve. Missing evidence about a higher-priority candidate also leaves the result unresolved. Once the source is selected, explicit inapplicability of a required category on the controller or predicate conflicts with the rule. The result identifies the controller or fixed default. A default becomes available once all candidates are known to be ineligible.

The Hindi fixtures use Bhatt's three agreement outcomes. The Japanese fixture keeps the overt argument of arrest and the unexpressed argument of escape separate while linking them to the same participant. [Hindi example 43](https://people.umass.edu/bhatt/papers/mit-nov2007-handout.pdf#page=14) · [Japanese Figure 1](https://aclanthology.org/P17-1146.pdf#page=1)

This slice checks supplied clause evidence and authored agreement rules. The underlying grammatical reading continues to use the existing phonology interface. Choosing a clause or resolving a reference automatically belongs to later work.

## Project a prepared reading

Use `grammar.project(reading, in: language)` for the phonology handoff. Projection includes the grammatical validation above and resolves the form IDs and conditioning morpheme IDs for the same variety. It checks full segment ownership and reports occurrence and span errors in the order the caller supplied.

```swift
let projection = try grammar.project(reading, in: language)
let trace = try language.trace(analyzedPhrase: projection.analysis)
let targets = trace.applications.map { projection.morphemeOccurrenceIDs[$0.targetOccurrence] }
```

The projection keeps the original reading, including explicit zero expression and grammatical feature links. It orders overt occurrences and their spans as required by the existing phonology overlay. The occurrence IDs preserve the correspondence even when the reading supplies occurrences in a different order. Use `overlayIndex(for:)` for the reverse lookup.

The Welsh regression supplies the base form IDs and the chosen possessive reading. It checks symbolic phonology after the grammar model has validated the reading. Ordinary written Welsh spells the resulting phrases `ei gath` and `ei chath`.

## What grammar supplies

| Input | Meaning |
| --- | --- |
| `PhonologicalPhrase.forms` | Ordered occurrences of form IDs from `Language.phonologicalForms`. The grammar chooses the stored form or allomorph. Repeated IDs remain separate word occurrences. |
| `PhonologicalPhrase.boundaries` | One juncture between adjacent forms. Use `.word` for an ordinary juncture and `.prosodicBreak` to block the grammatical rule across it. Supply phrasing tiers separately if the phrase profile uses them. |
| `MorphemeOccurrence.morphemeID` | Stable, nonempty identity from the caller's grammar. Repeat the ID when the same morpheme occurs again. The offset in `analysis.morphemes` identifies the individual occurrence. |
| `MorphemeOccurrence.grammaticalWordID` | Nonempty local ID for the occurrence of a grammatical word. Morphemes belonging to the same grammatical word can share this ID even when their material lies in different phonological words. |
| `MorphemeOccurrence.spans` | One or more nonempty ranges covering the occurrence's own underlying segments. A morpheme can use several ordered spans, including discontinuous spans or spans in different phonological words. |
| `MorphemeOccurrence.prosodicHost` | Optional phonological word occurrence index. Supply it when the grammar asserts a host. The host can differ from the phonological word containing the morpheme's own segments. |

Use zero-based indices throughout. A span names a word occurrence with `wordIndex` and a half-open range of segment offsets within that word. Flatten each syllable as onset, then nucleus, then coda, and visit syllables in word order. For a syllable with onset /k/, nucleus /a/ and coda /θ/, `0..<3` covers the syllable and `2..<3` covers /θ/. The input is the stored form before feature changes, sequence rewrites or phrase edits.

Order each morpheme's spans by word index and start offset. Order `analysis.morphemes` by each occurrence's first span, even when later spans are interleaved. Give every segment exactly one owner. The current overlay requires segment material for each occurrence. Any grammar-level zero exponent must be represented upstream. [Overlay implementation](../../LingvaKit/Models/Phonology/Grammar/AnalyzedPhonologicalPhrase.swift)

**Attested coverage case.** The published Chintang examples analyzed in the foundation distinguish four phonological words inside one grammatical word. The prefix `u-` asserts the host containing `ya` in (50a) and the host containing `cept-e` in (50b). The stem in (50b) owns two spans around the intervening prefixes. Carry all three facts independently. The executable fixture in the test suite uses segment IDs for the published regions. [Chintang analysis](core-linguistic-model.md#independent-check-on-chintang) · [Chintang fixture](../../Tests/LingvaKitTests/AnalyzedPhonologicalPhraseTests.swift)

## Where validation belongs

- **Grammar.** Resolve morpheme IDs against the grammar's own vocabulary, choose the form and allomorph, and supply membership and host relations. Grammar owns any additional requirement about which word can host which morpheme. Grammatical word IDs and host assertions are carried as evidence. The current matcher consults morpheme identity and segment adjacency.
- **Overlay construction.** `AnalyzedPhonologicalPhrase(phrase:morphemes:)` checks for occurrences, nonempty IDs and spans, ordered starts, and valid word and host indices.
- **Realization and tracing.** `Language` resolves form IDs in the variety and checks span bounds, overlap and full ownership. Both analyzed entry points perform these checks even when the variety has no grammatical phone rules. A malformed span can therefore construct successfully and fail once its form is resolved. For example, covering only `0..<2` of the three-segment noun above leaves a segment without an owner and throws `AnalyzedPhonologicalPhrase.ValidationError` at `forms/1/segments/2` if the noun is the second word.
- **Configuration.** The phonology validates rule IDs, target inventory or class references, and a nonempty `precedingMorphemeID`. It has no grammar inventory against which to resolve that ID. A well-formed overlay with an unrecognized morpheme ID may simply fail to match a rule. Validate spelling and identity before passing it in. [Version 17 model](swift-model-proposal.md#grammar-conditioned-phonology-in-version-17)

## Call realization and read the evidence

Use `Language.realize(analyzedPhrase:)` for the phones and `Language.trace(analyzedPhrase:)` for the overlay, grammatical applications, and ordinary phrase trace. The plain phrase APIs remain usable when the caller has no overlay. They evaluate the reading without grammatical phone selections. Building a partial overlay for a plain reading produces an ownership error. Decide explicitly whether missing grammatical context permits calling the plain API.

A `GrammaticalPhoneRule` targets the first underlying segment of a morpheme occurrence with a phoneme ID, feature matcher or class. It checks which morpheme owns the immediately preceding underlying segment. This works within a phonological word and across an ordinary word juncture. There is no search past intervening material. A prosodic break blocks the cross-word match. Multiple matching rules that select the same phone each contribute evidence. Distinct choices appear as an ambiguous phone realization.

The selection supplies a word-local phone before phrase rules. A stored `phoneExceptions` entry for the same underlying segment takes precedence and suppresses its grammatical application record. Feature-stage changes remain visible in the word trace. A copied input can carry a grammatical choice through a sequence rewrite. Deletion or an explicit replacement phone can remove the application evidence, even when a replacement lists the input as a source.

The [Swift 6 client](../lingvakit/examples/AnalyzedPhrase.swift) uses two supplied form IDs for Welsh `ei` and `cath`. The same forms and spans produce [ɡ] for the possessive meaning ‘his’ and [x] for ‘her’. The plain reading and the overlay with an unmatched possessor ID retain [k]. The client also checks the precise error path for incomplete ownership. The form inventory, IDs and phrase segmentation are a small demonstration of the attested mutation contrast. Follow the [example run instructions](../lingvakit/README.md#run-the-examples). [Welsh evidence and controls](phonology-follow-up-roadmap.md#12-give-phonological-rules-grammatical-context)

### Map an application to the final phrase

1. Use `Application.targetOccurrence` and `triggerOccurrence` to index the supplied `analysis.morphemes`. The corresponding `targetInput` and `triggerInput` addresses refer to underlying segments.
2. Read `targetOutputs` as addresses in `phraseTrace.wordTraces`, after word-local sequence rules and before the phrase pass. `wordTraces[word].alignment.inputOutputs` gives all outputs descended from an input. An explicit replacement can have ancestry without carrying the grammatical phone, so use `targetOutputs` for that narrower question.
3. If `phraseTrace.connectedSpeechAlignment` exists, look for each output address as `.wordOutput(address)` in its `origins` rows. The row and column of a match are the word and segment indices in the final phrase. No match means the output has no final location. An `.inserted` origin has rule and licensing-word evidence of its own. Without structural edits the word-local addresses still locate the final slots. Phrase rules can change the phones in those slots.

The client's separate toy reading verifies the distinction. The underlying suffix is at word 0 segment 1. Its sequence alignment has word-local outputs 1 and 2, but only output 2 carries the selected [ɡ]. Connected speech moves that copy to the onset of the next word. Its final address is word 1 segment 0. [Analyzed trace](../../LingvaKit/Models/Phonology/Grammar/AnalyzedPhraseRealizationTrace.swift) · [Connected-speech alignment](../../LingvaKit/Models/Phonology/Phrase/ConnectedSpeechAlignment.swift)

If grammar also supplies root membership, `Phonology.evaluatePhonotactics(of:roots:)` accepts root positions in an underlying word's flattened segment IDs. Each root is a list of positions, so it can exclude intervening material. Supply these lists explicitly. Morpheme spans in a phrase analysis do not automatically become root analyses. [Root and word phonotactics](swift-model-proposal.md#nonlocal-phonotactics-in-version-22)

## Start the grammar integration

1. Choose one attested contrast and specify its expected morpheme identities, grammatical word memberships, input spans and host assignments where relevant. Include a reading with unchanged underlying form IDs and a different grammatical identity, and a control where the rule cannot reach the target.
2. Bring an already selected reading to the analyzed APIs. Exercise a repeated form ID, check exact before-and-after occurrence addresses, and test that a malformed span produces a located error rather than a guessed pronunciation. Use the existing Welsh and Chintang cases as regressions.
3. Check that the phone-only and traced paths agree on pronunciation. Verify the rule and both occurrence addresses in the trace and check that a lexical exception retains precedence. If the variety uses sequence rules or connected speech, follow an applied phone into the final phrase and check for displacement as well as survival.

Further M2 design covers productive grammatical patterns, competing readings and exceptions. The runtime overlay and the prepared reading are in-memory inputs. The language can persist its forms, named plain phrases and grammatical phone rules through the existing configuration API. Keep authoring policy and the planned questionnaire over MCP in their own workstream. Revisit pronunciation from generated forms after the toolkit is accepted and generation is designed. [Generated pronunciation](roadmap.md#pronunciation-from-generated-forms) · [Agent authoring](roadmap.md#agent-authoring-through-mcp)
