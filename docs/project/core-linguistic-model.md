# LingvaKit core linguistic model

This is the current conceptual contract for the approved [foundation](framework-design.md). It incorporates the independent Chintang check and the Product Manager’s subsequent decision to omit a standalone Analysis concept. No Swift types, storage format, or grammar formalism have been selected.

LingvaKit describes languages and their structure. An authored language description can specify units, relationships, and rules directly. Examples and citations are optional supporting information.

## Core concepts

| Concept | Role in a description |
| --- | --- |
| **Language description and scope** | A description defines units, categories, relationships, and rules for a language or variety. Individual rules can narrow their applicability to a stage, register, community, or another relevant context. A catalog label or identifier is optional reference data. A language name alone gives no basis for merging descriptions. |
| **Linguistic units and categories** | Units such as a phoneme, inflected form, lexeme, or syntactic unit have domain-specific meanings. Occurrences remain distinct from the unit types they instantiate. Categories and feature values are scoped to their descriptive system. Comparative concepts have independent identities and require explicit mappings. |
| **Linguistic rule** | States a general pattern or constraint, including when it applies and what it predicts, requires, allows, or prohibits. Domains supply the relevant conditions, units, categories and outcomes. A specific relationship in one example can illustrate a rule. Rule execution, default selection, and conflict resolution belong to the later grammar model. |
| **Source and representation** | A source identifies a citable artifact or version. A representation is the particular text, recording, transcription, or other material to which evidence can be anchored. A citation can refer to an unavailable source artifact. A published transcription can be the available evidence for the fixture in its own right. |
| **Attestation and occurrence** | An attestation is the cited example or documented event. An observed occurrence is a particular instance within it or across its representations. A written token can be recorded if the source identifies it. Syntactic words, constituents, and other structural boundaries belong to the description that uses them. The same spelling or gloss can label several distinct occurrences. |
| **Evidence anchor** | Identifies a location on a particular representation in declared coordinates, such as a text span or an interval on a recording. Anchors may overlap or form a discontinuous set. A source may state an alignment or ordering without publishing exact offsets. A citation locator identifies where evidence was published and can coexist with an anchor. |

Use identities within a declared owner and kind. Relabeling an object within the same description should preserve its identity if the object itself is unchanged. A shared spelling, label, or example cannot establish identity. Test reference and structural integrity independently of linguistic adequacy.

Different phrasings and citations can document one rule. Keep rules with materially different applicability, scope, or outcomes distinct even when they explain the same example. A rule that says nothing about a case makes no prediction about it. Competing rules can be recorded separately while their selection remains open. See the [toy plural example](foundation-diagrams.md#when-two-rules-fit-the-same-example).

## Relationships

| Relationship | Endpoints and meaning |
| --- | --- |
| **Anchored in** | An occurrence or a locally analyzed unit has zero or more regions of a particular representation. Validate available bounds and coordinate space. A claimed implicit unit can lack an overt anchor. Shared anchors do not merge units. |
| **Illustrated by or documented at** | A rule or linguistic relationship can cite an example, a source locator, or a region. Multiple rules can cite the same evidence. The link documents the basis without resolving which rule to select. |
| **Aligned with** | Two occurrences or described units can correspond across representations or descriptions. Alignment can be partial or many-to-many. A translation, gloss and transcription each indicate a different kind of correspondence. |
| **Part of and ordered within** | Structural membership connects compatible units. Order applies within a defined group, track or construction. Source coordinates establish source order where known. Overlap alone establishes neither order nor structural membership. |
| **Instance of and assigned a category** | An occurrence can instantiate a descriptive unit. A unit, occurrence or construction can receive a category or feature value. The category belongs to its descriptive system. |
| **Realizes** | A form or configuration can realize a unit, category value, or feature bundle in a given context. A realization can use several parts, and one form can realize several values. |
| **Corresponds across scopes** | An explicit relation can link units or rules in distinct scopes. Domain relations preserve the particular meaning of that link, such as comparative category mapping, borrowing or cognacy. A bare local identifier cannot resolve outside its owner. |

**Missing information has three different meanings.** A property may be unknown, explicitly absent in a defined context, or inapplicable under the description. Record these distinctions when the source supports them. Missing evidence, a missing anchor or an unrecorded rule cannot establish absence.

### Original independent test criteria

These criteria were fixed against an earlier draft before the reviewer revealed the example. They still apply to the current model, with the language description owning the units and relationships.

1. Reconstruct the source's observed forms and any supported ordering while keeping the observed form separate from its description.
2. Answer the reviewer's positive queries while retaining the scope and source of each relationship. Unsupported conclusions must stay unasserted.
3. Check the reviewer's mutations and conceptual negatives. Reject unresolved references and invalid anchors. Detect loss of identity, scope, order or a distinction between absence and missing information where the fixture tests it.
4. Record any relationship that cannot be expressed without a special case as a design gap. Keep findings and corrections separate from this baseline.

No concrete Swift representation, coordinate encoding, data format, or universal grammar follows from this contract.

## Independent check on Chintang

The independent reviewer selected this case before seeing the contract above and revealed it after the baseline was written. It uses two published elicited Chintang forms in Bickel et al. (2007), §6.1, examples (50a–b) and their prosodic parses in (50′a–b). Both have the reported interpretation of a past calling event with a third-person nonsingular actor and first-person nonsingular primary object. These are claims about the authors’ examples and analysis. [Published forms, p. 65](https://www.eva.mpg.de/documents/Linguistic%20Society%20of%20America%2C%20MUSE/Bickel_Prefix_Language_2007_1554937.pdf#page=24) · [Prosodic parses, p. 66](https://www.eva.mpg.de/documents/Linguistic%20Society%20of%20America%2C%20MUSE/Bickel_Prefix_Language_2007_1554937.pdf#page=25)

| Published example | Grammatical structure | Phonological words in the authors’ analysis, in order | Host of the occurrence of `u-` | Parts of the stem |
| --- | --- | --- | --- | --- |
| (50a) `kha-u-ya-cept-e` | One grammatical word | `kha`, `u`, `ya`, `cepte` | The phonological word containing `ya` in (50a) | `ya` and `cept`, adjacent in the segmented form |
| (50b) `ya-kha-u-cept-e` | One grammatical word | `ya`, `kha`, `u`, `cepte` | The phonological word containing `cept-e` in (50b) | `ya` and `cept`, separated by the two prefixes |

Use the published segmented forms as the evidence representations for this check. Entries in the phonological-word column identify the material in each domain and omit phonetic detail. The other orders printed parenthetically in (50) are outside this fixture. Leave audio and timing unspecified. The grammatical and phonological units share the local example but have their own structure. Each prefix occurrence has its own identity within its example and can be categorized under the same described morpheme across the two examples. The stem's evidence consists of the regions for its two parts. Its anchoring does not absorb intervening prefixes or the past suffix.

### Finding and refinement

**The original baseline had one relation gap.** The source distinguishes a prefix’s **prosodic host** from its grammatical membership, its realization and its location. An ordering relation can report which phonological word comes next. Prosodic hosting records the attachment itself, from a prefix occurrence to a phonological-word occurrence. For this Chintang description the endpoint must belong to the same grammatical-word occurrence. The general rule proposed by the authors refers to the category *phonological word*. Each of the two links is one application of that pattern to a specific example. [Bickel et al., §6.1](https://www.eva.mpg.de/documents/Linguistic%20Society%20of%20America%2C%20MUSE/Bickel_Prefix_Language_2007_1554937.pdf#page=25)

### Results

The reviewer evaluated the match to the frozen contract independently. After recording the gap, the lead exercised a disposable in-memory representation of the two published examples against six independently specified checks. It preserved distinct examples, each example’s order, one grammatical word and four phonological words per example, the differing host of `u-`, the stem’s two parts, and example-local endpoints. The check did not require a Chintang-specific exception in the shared model. It used the added domain relationship for hosting.

| Mutation | How the check detected it |
| --- | --- |
| Merge the forms by their reported interpretation | The distinct example query lost a record. |
| Force the first ordering onto the second form | Reconstructing the second form from ordered occurrences no longer matched its published segmentation. |
| Collapse grammatical and phonological words | The phonological-word count failed against the published analysis. |
| Attach `u-` to the phonological word containing `ya` in both examples | The second result contradicted the reference analysis. Its endpoints were locally well formed, so the linguistic expectation was needed to catch the error. |
| Give the second stem one continuous range | The stem query included intervening prefixes. |
| Point the second prefix occurrence at a phonological word from the first example | The relationship failed the local-endpoint check even though the target existed elsewhere. |

All six positive checks passed with the refined model, and each mutation was detected. The reviewer independently reproduced the results with a separate in-memory record and also detected an omitted host. These checks cover what the abstract representation can preserve and return for the published pair. Inferring hosts and predicting acceptable forms remain separate problems. No LingvaKit source or Swift types were changed or tested. Carry these cases forward into the Swift representation proposal and review its public API compatibility separately.
