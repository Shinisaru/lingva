# Generator map and sound rules for product review

These are recommendations for the public implementation. The [Step 1 demonstration](../../Examples/Generator/README.md) is ready for acceptance. The [Step 2](generator-baselines/Step2/design.md), [Step 3](generator-baselines/Step3/design.md) and [word-boundary](generator-baselines/K01/design.md) proposals passed technical review. Their internal examples do not enable new commands.

## What authors will notice

| Choice | A | B |
| --- | --- | --- |
| 1 · Protecting a branch | Protect the selected branch and everything below it. A retry elsewhere cannot change the protected subtree. To change one child the author must first unlock the branch. | ⭐ Protect the selected entry and its placement. This lets a protected Step 1 family expand without unlocking it. Authors must protect children separately. |
| 2 · Moving a language | Allow a move within the same family in Step 2. Authors keep the language ID, but dependency checks must work before the full map exists. | ⭐ Introduce moves alongside the full map in T03. Authors can review affected dialects and neighbours together, but must wait until then to move a branch. |
| 3 · Removing a branch with dependent edits | ⭐ Require the author to resolve dependent edits before removal. Adds a review step and reduces accidental loss. | Permit a single reviewed removal listing every affected unprotected edit. Quicker for large changes, with greater risk of approving too much at once. |
| 4 · Neighbours without a supplied map | ⭐ Mix present-day local varieties across families in the chosen area. Each can gain up to two immediate neighbours. This allows unrelated neighbours, though a simple chain misses dense settlements. | Start with separate areas per source group. Fewer surprising links, but humans and elves in the same town could remain disconnected until the author intervenes. |
| 5 · Who can be a neighbour | ⭐ Use present-day local varieties, including undivided languages. This keeps the speaker groups clear. Earlier contact belongs to the later history step. | Also allow whole groups as endpoints. Easier to sketch broad areas, but each group link needs rules for which members it reaches. |

Both removal options keep protected work locked. A move between families needs separate rules for preserving ancestry and identity. Both geography options respect explicit separation and author-supplied links. Shared ancestry alone never establishes contact. The proposed first pass asks the author to divide an exact dialect count between groups when several distributions are possible. Automatically dividing such a total or adding bridges across explicit separations would require additional policy.

## Implementation boundaries

| Choice | A | B |
| --- | --- | --- |
| 6 · Swift compatibility | ⭐ Add separate typed branch requests and reviews alongside the existing family interface. Earlier clients keep compiling, at the cost of more types. | Extend the existing public change and edit enums. One interface covers more steps, but clients that handle every existing case may need code changes. |
| 7 · Draft storage | ⭐ Start generator format 2 with the first saved branch proposal, including a pending one. Keep Step 1 drafts writable in format 1. This preserves current workflows but requires maintaining both readers. | Require format 2 for any further editing with the new generator. Simpler writing code, but even a small Step 1 edit may require an upgrade. |
| 8 · Large projects | ⭐ Keep the current 16 MiB expanded draft limit including history. Check proposed changes before acceptance and explain what will exceed it. Very large projects may need fewer branches. | Raise the limit after measuring larger histories. Supports larger worlds at higher memory cost and delays the storage decision. |
| 9 · Sounds allowed at word edges | ⭐ Apply both general and position-specific rules. A word ending can narrow the choices, but authors must include exceptional sounds in the general rules too. | Let the position-specific rule replace the general rule. Easier to write exceptions, but a local edit can admit sounds the general rules exclude. |
| 10 · A rule leaves no legal example in one position | ⭐ Allow the draft and report the gap. This accommodates deliberately absent word shapes and requires a separate completeness check. | Reject the combination immediately. Catches mistakes sooner, but can block an intentional restriction or partially written draft. |

**What fits today.** The [draft measurements](generator-baselines/Step2/Budget/README.md) confirm the 16 MiB limit applies after decompression. For choice 8, I recommend keeping the limit for now and recording only changed rows in review history. In a simulation with 1,024 fully expanded families and one edited leaf per family, the first pending review brought the draft to 6.9 MiB with changed rows or 16.9 MiB with repeated trees. With changed rows, ten applied rounds plus the next review exceeded the limit. Editing one family at a time stayed within it through 4,096 rounds. At the maximum of 8,192 fully expanded families, even the tree alone would exceed the limit in this example. The simulations omit some metadata. Measure the actual format and memory use before promising a maximum world size.

[Existing requirements](requirements.md#approved-scope-from-the-project-owner) already require explicit approval and a separate copy for incompatible upgrades. Neither draft option changes that protection. A reused slot does not give a new branch the retired branch’s identity.

For choices 9–10 the [K01 proposal](generator-baselines/K01/design.md) uses first, later, last and non-final syllable positions. A one-syllable word is both first and last. It distinguishes adjacent vowels across syllables from vowels in one nucleus. It adds a checked attachment method and an optional record in LingvaKit configuration schema 34, subject to that version remaining available. Empty restrictions count as absent. Unchanged descriptions retain their earlier format. This schema is separate from generator draft format 2.
