# M2 grammatical model batches

The Product Manager approved the first M2 slice. It models and validates a grammatical reading the caller has already selected. The Welsh pronunciation contrast checks compatibility with the delivered phonology. The milestone’s primary evidence comes from grammar validation before pronunciation. [Approved scope, R27](requirements.md#approved-scope-from-the-project-owner) · [Developer handoff](grammar-developer-handoff.md)

The first implementation attempt left uncommitted drafts under `LingvaKit/Models/Grammar/` and `Tests/LingvaKitTests/PreparedGrammaticalReadingTests.swift` in the original `develop` worktree. The developer reported a successful library build at that handoff. Those draft tests had no verified result. The previous 431-test pass belongs to the phonology baseline. Each batch records its own verification in [project status](status.md).

## Review cadence

The independent code reviewer reviews each completed implementation branch and its verification before integration. If a batch spans several branches, each gets its own code review. The linguistics specialist reviews the integrated slice and its fixture results after implementation and branch reviews are complete. The Product Manager accepts the milestone after that final review.

## Batch 0 — Reconcile the draft

This batch prepares the draft for implementation under the approved scope.

- Map the draft against R27 and the acceptance checks in Batches 1–3.
- Review the design for the two P2 findings. Decide where a morpheme’s licensed combinations of grammatical values are declared and how one overt morpheme can express several values while owning its segments once. Record the approved design in D22. Keep the optional restriction on which stored forms express a morpheme open until the first examples justify it.
- Include the reviewer’s P3 checks in Batch 3. Check how a phone rule’s conditioning morpheme is resolved when paired with grammar and how the trace maps an application back to its input occurrence.
- Preserve the uncommitted files. Identify draft material that fits each batch and carry it forward on the appropriate branch. The current type names, diagnostics, and implementation details remain candidates.

**Exit:** The lead records the design decisions and identifies the work and verification expected on each implementation branch.

## Batch 1 — Describe units and occurrences

**Depends on Batch 0.** Define the variety’s grammatical categories and values, reusable morpheme identities, and a prepared reading’s grammatical words and morpheme occurrences. Keep word membership, contributed segments, and prosodic hosting independent. Keep selected form references as supplied input. Grammar tests in this batch inspect the reading and its references directly.

- Preserve one grammatical word and four phonological words in each published Chintang reading. The stem stays one occurrence with two contributions. In 50b its material lies in phonological words 0 and 3. The `u-` occurrence contributes material in word 2 and has its host in word 3.
- Give repeated uses of a morpheme distinct occurrence identities. Report located errors for duplicate occurrence IDs and unknown or foreign references.
- Reject a host from another reading or outside its phrase. A same-reading host at index 0 in Chintang 50b can be structurally valid and still fail the independently stated source expectation.

**Exit:** Tests confirm that prepared readings preserve these distinctions without relying on phonological output. Candidate draft material includes the reading records and variety-scoped catalog.

## Batch 2 — Validate values and how they are expressed

**Depends on Batch 1.** Implement the approved compatibility and expression semantics. Preserve the difference between a grammatical value, a morpheme occurrence expressing it, and that occurrence’s segment material.

- The two Welsh possessive readings start from the same **base** form IDs, `ei` and `cath`. Preserve the supplied third-person singular masculine and feminine readings as distinct grammar data. A masculine morpheme paired with feminine values, or a bundle missing a required value, fails in grammar validation before phonology runs.
- Demonstrate several values expressed by one overt occurrence. Keep each value-to-occurrence link and one segment owner. Check an assignment that references an occurrence belonging to a different grammatical word.
- Use a synthetic contrast between overt expression, explicit zero expression, and unasserted expression. Include two readings with the same segment material, one with an explicitly zero-expressed value and one with an unknown value. The grammatical records must remain distinguishable.

**Exit:** The independent tests distinguish valid, incomplete, contradictory, and explicitly zero readings at the grammar level. Candidate draft material includes compatibility declarations and feature-expression validation.

## Batch 3 — Check the existing phonology boundary

**Depends on Batch 2.** Project a validated reading to the existing D15 overlay. Emit spans only for overt occurrences and keep the original grammatical information available. Keep a correspondence between reading occurrence IDs and overlay indices. Follow the [existing phonology input and trace contract](grammar-developer-handoff.md#what-grammar-supplies).

- Resolve form IDs and grammar-conditioning morpheme IDs in the combined grammar/phonology operation. Standalone phonology can still work independently. Reject unresolved IDs, overlapping spans and incomplete ownership even when the language has no grammatical phone rule. A failed projection returns its error to the caller.
- Use the existing Welsh compatibility regression. The prepared masculine and feminine readings produce initial [ɡ] and [x] respectively. A prosodic-break control keeps [k]. These checks use caller-selected base forms and values. They exercise the handoff to phonology.
- Verify exact correspondence for repeated form IDs and a trace that follows a displaced output. Keep the existing lexical override control. Check that projecting explicit zero expression neither creates an owner nor shifts the identity map for overt occurrences.

**Exit:** Grammar and phonology work together through the existing analyzed APIs. The independently checked trace agrees with the expected occurrence IDs. Candidate draft material includes projection, binding, and correspondence logic.

## Batch 4 — Review and accept the slice

**Depends on Batch 3 and completion of the branch code reviews.** The linguistics specialist checks the integrated model against the Chintang and Welsh examples and reviews the distinction between overt, zero and unknown expression. The lead verifies the integrated package, resolves review findings, and records the branch reviews, linguistic findings, fixture results, and coverage limits in project status. The Product Manager accepts the prepared-reading slice.

Carry work forward within the approved milestone. Bring breaking API or format changes and new product requirements to the Product Manager.

Productive grammar patterns, treatment of competing readings and exceptions, and grammar persistence need separate scope decisions. Automatic interpretation of text, generation, pronunciation from generated forms, dictionary compilation, and the MCP questionnaire follow the [product roadmap](roadmap.md).
