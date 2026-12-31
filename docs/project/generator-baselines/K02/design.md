# K02 productive compounding proposal

The approved scope includes productive compounding into one lexical entry. [R66](../../requirements.md#approved-scope-from-the-project-owner) and [D102](../../architecture.md#decision-register)

The [frozen K02 baseline](README.md) records single-base derivation, whole forms and local number cells in the unmodified core. It stores HATBOX as one entry with unrecorded internal analysis. This proposal is for product review. API implementation, persistence and a schema version await approval.

## Evidence to retain

A compound analysis identifies one result entry and sense in a variety. A named pattern describes an ordered set of slots. Each slot declares its contribution to meaning, its eligible local sense class and any required base-form evidence. Applying the pattern binds each slot to an occurrence. Two slots can select the same base entry and sense. Their occurrences stay distinct.

| Evidence | What it establishes |
| --- | --- |
| Local entry and selected sense | The lexical input and its intended use. A polysemous entry may have eligible and ineligible senses. |
| Occurrence ID and ordered grouping | The position of that input in this analysis. IDs survive edits to other positions. A component can be an already derived entry, an existing compound with a selected analysis, or a proposed inline group. |
| Slot contribution and group relation | What the input contributes at that boundary, such as intended contents, body part or colour. The analysis retains the explicit output sense. |
| Semantic head | An explicit slot, explicitly no component head, or unresolved evidence. A hatbox is a kind of box. A bird named for a red throat is a bird, with neither input naming the resulting kind. |
| Result class and inflection evidence | The result's local grammatical class and its own forms and cells. The location of a marker on or near a component is separate evidence about realization of the result. |

The linguistics advisory distinguished a repeated lexical occurrence from copying one base and a grouped constituent from a separately stored lexeme. This proposal keeps both grouping and reused lexical identity explicit. A derived base is referenced as the chosen derived entry. Its direct derivation stays independently navigable. A stored compound can be selected as one base without flattening its analysis. Inline grouping can record an intermediate construction without creating a dictionary entry for it.

An absent analysis leaves a form available for ordinary dictionary and paradigm queries. A known historical analysis can be retained as record-only evidence. It does not by itself establish present productivity. An existing reference may select that historical analysis for inspection while the current entry is accepted as a base only on its own supplied eligibility evidence. Missing head or realization evidence remains unresolved. A gloss, phonological match, spelling or relationship between varieties establishes none of these claims on its own.

## Proposed Swift surface

Extend the existing `WordStructure` through a separate compound inventory and a candidate-building call. Existing initializers, `replacingDerivations(_:)`, direct-base lookups and ordinary form queries retain their signatures and behavior. The names and signatures below are proposed.

```swift
// Proposed WordStructure members
var compounds: CompoundInventory { get }
func replacingCompounds(_ inventory: CompoundInventory) throws -> Self
func previewCompound(_ analysis: CompoundAnalysis, adding result: WordEntry) throws -> Self
func compoundImpact(on input: CompoundInput) throws -> CompoundImpact
```

| Proposed value | Required fields and rules |
| --- | --- |
| `CompoundInventory` | Ordered declarations of local sense-class assignments, patterns and analyses. A class assignment relates one `CompoundSense` to a local class ID. It is explicit lexical evidence separate from inflectional values. A sense may belong to more than one class. |
| `CompoundSense` | A local entry ID and local sense ID. Resolve both in the owning variety. |
| `CompoundPattern` | Local ID, ordered slots, relation ID, output class, semantic head, inflection locus and status `reusable` or `recordOnly`. Each slot has a local ID, contribution ID, required class and optional required form-cell bundle. A head or inflection locus that names a slot must name a declared slot. |
| `CompoundAnalysis` | Analysis ID, result sense and a root group. Identify an analysis by variety, result entry and analysis ID. IDs and localized labels serve different purposes. |
| `CompoundNode` | A base with an occurrence ID, selected sense, optional selected form ID and optional selected analysis ID of that base, or a group with an occurrence ID, applied pattern ID and ordered array of slot bindings. A binding pairs a slot ID with a node. IDs are unique across bases and groups within one analysis. The selected analysis of a reused compound must belong to its selected entry and sense. |
| `CompoundInput` and `CompoundImpact` | Input addressed as an entry, a selected sense or an entry-local form. Return indexed direct occurrence references and separately identified downstream entries reached through compound and direct-derivation links, with the evidence paths connecting them. |

Each group uses its pattern's slot order and binds every slot exactly once. Require at least two slots for a compounding pattern. For a base input, use explicitly assigned classes of the selected sense. For an inline group, use that group's declared output class. A required cell bundle checks the chosen base form against the existing exact cell query. A group used in a slot requiring a stored base form needs a separately supplied lexical base with that form. The initial proof does not generate an internal group's pronunciation. One occurrence can bind HAT while a different occurrence binds BOX. If BOX is selected twice, an edit can address either occurrence without changing its underlying entry ID.

The semantic head is `slot(id)`, `none` or `unresolved`. The inflection locus is independently `result`, `slot(id)` or `unresolved`. A slot locus names an authored position for realization. The form and paradigm remain on the result entry in every case. Actual connector, span and marker evidence can be supplied through the relevant form and realization checks. The proposal does not claim that a locus declaration generates an affix or proves pronunciation.

`previewCompound` accepts a result entry whose ID is fresh and whose selected sense and forms the caller supplies. It uses the referenced reusable pattern to check and assemble the joint analysis, records the root's declared class on the result sense, and returns a candidate copy containing one new entry and its analysis. The caller or generator supplies candidate forms and explicit formative evidence. The core checks pattern eligibility, structural evidence and the existing grammar constraints. A check of eligible recombination is separate from making a new sound operation productive. It requires a previously unused set of eligible inputs, including a derived or compound base, and an ineligible near-miss. Record-only patterns can describe established historical analyses in the inventory but cannot drive a fresh preview.

## Worked example an author would inspect

| Supplied choice | Preview of one result |
| --- | --- |
| HAT, sense “head covering”, in the intended-contents slot. BOX, sense “rigid container”, in the kind slot. | HATBOX, sense “a box intended to hold hats”. The author identifies BOX as the semantic head and declares the output class a noun. The two ordered input IDs and their contributions are visible. |
| Two supplied forms for the proposed result with an explicit number paradigm. | The singular and plural select forms of HATBOX in the same entry. The author can leave its formative and marker analysis unresolved even when a whole spoken form is known. |
| The same pattern with TOOLS, sense “implements”, and BOX after TOOLS receives matching eligibility evidence. | TOOLBOX is a fresh eligible candidate. Using a different sense or a class outside the slot's declared range fails at that input. Approval of the intended result sense remains with the author. |
| RED and THROAT in a different pattern whose result sense names a bird with that feature. | The colour and body-part contributions are explicit. The meaning identifies a bird and the pattern declares no component semantic head. Its noun class and inflection evidence are supplied independently. |

A grouped analysis such as `(SPELL + BOOK) + MAKER` retains the inner unit. `SPELL + (BOOK + MAKER)` keeps the same flattened order with a different grouping and would need its own compatible pattern and senses. An existing SPELLBOOK can instead be selected by its entry, sense and analysis. When the same BOOK sense occurs twice, the preview lists two occurrence IDs. Copying one pronunciation is a separate operation. Reopen or compare an analysis by its stable identity and occurrence IDs, preserving the displayed order.

## Validation and later changes

1. Index the complete declarations before resolving references so valid records can arrive in either order. Check identity, ownership, local sense and form references, pattern status for a fresh preview, ordered slot coverage, input classes, cell eligibility and result class. Never accept a missing class or unavailable form as a successful reuse check. Preserve independent accepted forms and existing rule checks when replacing inventory evidence.
2. Check the combined dependency graph. Each result depends on every referenced base, including repeated and nested uses and references to other compound entries. Every existing derivation contributes its direct-base edge. Reject a self-edge or a cycle that crosses the two mechanisms, such as B derived from C and C using B in a compound. Shared lexical inputs and repeated edges to the same base are valid. Check additions, ordinary derivation replacement and load against the combined graph. Use a stack-safe graph pass and retain the authored locations of edges.
3. Report the supplied variety, result entry, analysis ID and occurrence ID when known. Include the authored indexed field. A missing sense at the second slot can report `analyses/0/root/children/1/node/senseID`. Repeated components at different positions keep distinct paths. A mixed cycle identifies an authored edge in the cycle and the other dependency path. A derivation edit that closes a known path reports its derivation field. Exact schema paths remain a K03 decision.
4. For a later change to B, use the reverse links to find its direct occurrences. For a sense or form change, mark occurrences that selected that evidence separately from occurrences whose evidence is still unresolved. Trace through named nested groups, compound bases and derivation chains to the dependent entries. Retain all distinct occurrence paths even if the same result is affected twice. Show the accepted analysis and the affected proposal before an author decides whether to recheck, revise or leave a record. Apply coordinated approval when finalization changes shared family information. [R39 and R87](../../requirements.md#approved-scope-from-the-project-owner)

Example diagnostics include a missing second-slot sense, a mismatched class on a known base, a required cell whose selected form is unavailable, an unknown selected analysis on a reused compound, a duplicate occurrence ID and a cycle through an existing direct derivation. Analyzed and unanalyzed entries with the same spelling can coexist. A spelling or a multiword expression supplies no compound dependency.

## Decisions for product review

| Decision | ⭐ Recommended option and tradeoff | Alternative and tradeoff |
| --- | --- | --- |
| Grouping and reuse scope | ⭐ Allow ordered inline groups and explicit references to a stored compound analysis. This preserves both groupings even when no intermediate entry exists. It adds validation for group identity and local references. | Require each intermediate group to be a stored lexical entry. Lookup and storage are simpler. Analyses without such an intermediate remain unsupported. |
| Productivity and realization boundary | ⭐ Check explicit local sense classes and reusable slot patterns in core. Build a single candidate entry with caller-supplied forms and reuse existing form and grammar checks. This gives a concrete compatibility test on fresh inputs. A separate realization step still has to produce sound changes and marker evidence. | Specify the realization operators with this interface now. A caller could request more of the completed output, at the cost of settling form selection, linking and morphophonological behavior together with K02. |
| Historical evidence | ⭐ Support record-only patterns and preserve unanalyzed entries. This keeps known historical analyses inspectable while withholding fresh generation. It adds a status boundary and diagnostics. | Store existing analyses only when a current reusable rule licenses them. This is simpler and loses retrievable historical structure for lexicalized results. |
| D130 storage boundary | ⭐ Put the local compound inventory and analyses beside the relevant variety in the language file that groups its finalized dialects. Extracted clients can inspect and test local analyses without generator state. This requires validated versioned storage and coordination for shared edits. | Put reusable compound records in a shared package record separate from generation state and resolve them through the package. This reduces repeated declarations and adds a package-resolution dependency for analysis and fresh testing after extraction. |

Both storage options preserve the language-file boundary approved in [D130](../../architecture.md#decision-register). D130 permits cross-file links. The proposed first proof uses local lexical references. Cross-file reference types, validation when targets are absent and how partial exports surface unresolved records need separate review before they can support a cross-file compound. The Product Manager still needs to choose the storage location, reference scope and compatibility contract. No schema number is proposed. [Storage boundary and sequencing](../../generator-planning-decisions.md#package-and-language-boundaries)

## Acceptance checks

- Preserve the [three-file core baseline](README.md) in both builds, including schema 33 bytes, separate variety-local links, exact existing diagnostics, and lexical results with unrecorded internal form analysis.
- Replay the HATBOX and bird analyses from their supplied patterns. Inspect one result entry and its singular and plural cells. Apply a reusable pattern to fresh eligible bases, including a derived lexeme and a selected compound analysis. Reject a wrong sense class and a selected base form outside a required cell.
- Compare both nestings with identical flattened order, repeat one base in separate positions, and keep direct and nested occurrence paths on B changes. Check that sharing a base is valid, and reject a cycle that traverses both kinds of link in either declaration order.
- Future K03 checks should reopen the chosen representation in a language with two dialects reusing local IDs, exercise standalone or package resolution under the approved storage choice, and reject a malformed link in the later dialect with its owner and indexed field. Check legacy minima and existing bytes. This proposal does not exercise a new file format.

The disposable probes under `.build/K02Design/` check candidate call sites against the existing public `WordEntry` paradigm API using signature stand-ins, and exercise grouping, dependency and cycle counterexamples with synthetic inputs. They provide interface and structural feasibility evidence. The current LingvaKit build still runs the frozen compatibility client.
