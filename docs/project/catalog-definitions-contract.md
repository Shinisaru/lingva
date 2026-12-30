# C01a.1 · Catalog definitions and identity

D28/R36 establish a built-in catalog with documented extensions. The approved C01b inventory at `f5300db` provides 34 categories and 160 category–value pairs. The approved D29 contract covers shared definitions, their evidence and their identities. The companion [C01a.2 contract](catalog-usage-contract.md) covers how a variety selects definitions, refines values and distinguishes multiple uses on a word. The Swift API and file format remain open. [Decision register](architecture.md#decision-register) · [Requirements](requirements.md#approved-scope-from-the-project-owner) · [Approved inventory](catalog-research.md) · [Task split](toolkit-implementation-roadmap.md#c01a-design-briefs)

## Definition contract

| Record | Carries | Identity and resolution |
| --- | --- | --- |
| Category definition | A stable category ID, a human-readable definition and supporting evidence. The definition states the grammatical distinction and any limits of the comparison. A display label may accompany it. | The key `(defining namespace, category ID)` identifies one category. A label, translation, citation or table position can change without changing identity. |
| Value definition | A stable value ID within its owning category, a definition and supporting evidence. | The key is `(full category key, contributing namespace, value ID)`. The contributor may differ from the category owner. Resolve the category first, then the value in that category. Other categories can use the same value ID or label. |
| Evidence | A source identifier or bibliographic reference, a precise locator where available, the documented language or variety, and a short statement of the supported contrast. Include relevant forms, distribution or context when needed to review the claim. | The definition cites the evidence it relies on. One citation can support multiple definitions through explicit links. Evidence is provenance for a claim and has no effect on the definition’s key. |
| Documented extension | The defining source of the addition, its stable definitions and their evidence. This can add a category with its own values or contribute a documented shared value to a selected category. | Resolve extensions with the catalog available to the description. Each definition has one owner. Adding definitions cannot overwrite the built-ins or change what another description resolves. An extension’s provenance remains inspectable even when its value is scoped to an existing category. |

The built-in catalog owns a reserved namespace. Each extension source owns a stable namespace. Examples and counts below omit namespace components for built-ins. An extension example uses its own namespace for its additions.

Use the approved identifiers literally and preserve their scope through lookup, diagnostics and later persistence. Validate unique keys before building any index that could discard duplicate declarations. Reuse a known definition by reference. Reusing the same key with even an identical definition is a duplicate declaration. Reusing a local label or a display label is harmless when the intended keys are explicit.

Keep published IDs stable across display-label changes, citation relinks and wording corrections that preserve the distinction. A substantive split or change in meaning needs an explicit identity decision and migration review. If an extension later becomes built-in, reconcile the identities explicitly before any existing reference is redirected.

Shared definitions describe available distinctions. Local declarations supply the participants, rules and context that license values in a variety. For example, `number/plural` can include two in the supplied English profile, while Lavukaleve distinguishes dual from plural. Two local uses of `number` in Hungarian *kutyájuk* may independently describe the dog and its owners. Neither situation calls for a second shared `number` definition. Catalog selection also leaves legacy local IDs and their interpretation intact. [Pronoun profiles](grammatical-catalog-proposal.md#what-an-author-would-select) · [Hungarian example](catalog-research.md#what-the-two-linguists-resolved) · [B03 compatibility](toolkit-compatibility-brief.md)

## Resolution and evidence controls

A structural validator can check that required definitions and references are present, that keys are unique in their scopes and that references resolve to the intended owners. A linguistic reviewer must check whether the source describes a grammatical contrast and supports the stated meaning or distribution. A reachable citation, a gloss, or the presence of a real language name cannot establish that. A source may document a value through distribution or zero expression without showing an overt affix. Shared evidence need not be duplicated.

| Check | Expected result |
| --- | --- |
| Resolve `(direction, direct)` and `(evidentiality, direct)`. | Two definitions resolve. The first concerns a participant hierarchy, the second sensory access. A bare `direct` is insufficient to identify either. [Approved verbal distinctions](catalog-verbal-research.md) |
| Resolve `(case, superlative)` and `(degree, superlative)`. | Both resolve. One describes motion onto a surface in the cited case analysis, the other an extreme in a comparison set. Handing off a label alone would lose the distinction. [Approved nominal distinctions](catalog-nominal-research.md) |
| Redeclare the same full category or value key, including any attempt to claim a built-in key. | Reject the duplicate at the later authored key. Both `(mood, imperative)` and `(clause-type, imperative)` remain valid. |
| Two extensions each contribute a value with the same literal ID under built-in `number`. | Both resolve by contributor in either load order. Remove the referenced contributor and its reference fails even if the other still supplies the same spelling. |
| Use `(tense, dual)`, `(no-such-category, dual)`, or an unresolved evidence reference. | Reject at the authored value, category or evidence reference respectively. A known value under another owner supplies no fallback. |
| Propose `associated-motion` with `go-before` and `go-after`, citing the Cavineña contrast below. | The keys are outside the built-in inventory and can resolve once the documented extension is included. This example represents two values in a partial description. |
| Submit `moon-phase` with well-formed references to a fictional grammar only, or cite a real-language source that only translates a word for “moon.” | The record could pass structural checks. Evidence review rejects it for a fictional-language profile under R36 because neither source documents the claimed grammatical contrast. [Approved negative control](grammatical-catalog-proposal.md#extension-and-acceptance-examples) |

### Documented extension example

In the approved Cavineña example, the seeing predicate *ba-* combines with *-ti-* in *ba-ti-* for going before seeing and with *-kena-* in *ba-kena-* for going after seeing. An `associated-motion` definition describes grammatical marking of motion relative to the verb’s event. `go-before` places the going before that event and `go-after` places it afterward. The source supports the shared category and both value definitions in this example. Retain the ordering contrast and the motion component even though the main predicate is the same. The example establishes two possible values and leaves the rest of the system undescribed. A fictional variety can select the documented distinction and supply its own realizations and local rules. [Research index](catalog-research.md#what-stays-outside-the-shared-list) · [Guillaume and Koch, 2021, p. 4, example 1](https://api.pageplace.de/preview/DT0400.9783110692099_A41313413/preview-9783110692099_A41313413.pdf#page=12)

## Inventory audit at `f5300db`

The audit reads the approved tables directly. It extracts the core values from category rows and the separate case table, then reads each value row in the nominal and verbal research documents. It excludes examples, controls, and the extension demonstration.

| Approved material | New categories | Pairs contributed |
| --- | ---: | ---: |
| [Original shortlist](grammatical-catalog-proposal.md#core-inventory) | 12 | 46 |
| [Nominal additions](catalog-nominal-research.md) | 12 | 63 |
| [Verbal additions](catalog-verbal-research.md) | 10 | 51 |
| Total | 34 | 160 |

The 114 additions contribute 54 values to the original categories and 60 to new categories. The audit found zero duplicate pairs and 152 distinct bare value IDs. Eight IDs occur under two owners each. The `case` and `degree` overlap is `comparative`, `equative` and `superlative`. `direct` occurs under `direction` and `evidentiality`. `imperative` occurs under `clause-type` and `mood`. `positive` occurs under `degree` and `polarity`. `reciprocal` and `reflexive` occur under `anaphor-type` and `voice`.

Run from the workspace root with Python 3 to reproduce the counts by source and category and the shared spellings. This is a document audit and structural check of the approved inventory. The linguistic evidence comes from the approved research and its cited sources.

```sh
python3 -B - <<'PY'
from collections import Counter, defaultdict
from pathlib import Path
import re

project = Path("docs/project")
index = (project / "catalog-research.md").read_text()
files = (
    "grammatical-catalog-proposal.md",
    "catalog-nominal-research.md",
    "catalog-verbal-research.md",
)
assert all(f"]({name})" in index for name in files)

ident = r"`([a-z][a-z0-9-]*)`"

def table_rows(body):
    return [line.strip("|").split("|") for line in body.splitlines() if line.startswith("| ")]

core = (project / files[0]).read_text().split("## Core inventory\n", 1)[1]
core = core.split("## Extension and acceptance examples\n", 1)[0]
pairs = []
declared = []
for cells in table_rows(core):
    first = cells[0].strip()
    if first.startswith("[`"):
        category, = re.findall(ident, first)
        assert "](" in first and cells[1].strip()
        declared.append(category)
        pairs.extend((category, value) for value in re.findall(ident, cells[2]))

case_rows = core.split("| Group | Proposed value IDs and typical uses |", 1)[1]
case_rows = case_rows.split("The [Hindi fixture]", 1)[0]
pairs.extend(("case", value) for cells in table_rows(case_rows)
             for value in re.findall(ident, cells[1]))
assert len(declared) == len(set(declared)) == 12
assert set(declared) == {category for category, _ in pairs}

parts = [pairs]
for name in files[1:]:
    rows = (cells for cells in table_rows((project / name).read_text())
            if cells[0].strip().startswith("`"))
    additions = []
    for category, value, definition, source in rows:
        c, = re.fullmatch(ident, category.strip()).groups()
        v, = re.fullmatch(ident, value.strip()).groups()
        assert definition.strip() and "](" in source
        additions.append((c, v))
    parts.append(additions)

seen_categories = set()
all_pairs = []
for name, part, expected in zip(files, parts, [(12, 46), (12, 63), (10, 51)]):
    categories = {category for category, _ in part}
    result = len(categories - seen_categories), len(part)
    assert result == expected, (name, result)
    seen_categories.update(categories)
    all_pairs.extend(part)
    print(name, *result)

assert len(seen_categories) == 34
assert len(all_pairs) == len(set(all_pairs)) == 160
assert "associated-motion" not in seen_categories
core_categories = set(declared)
added_to_core = sum(category in core_categories for category, _ in parts[1] + parts[2])
assert (added_to_core, 114 - added_to_core) == (54, 60)
counts = Counter(c for c, _ in all_pairs)
owners = defaultdict(list)
for category, value in sorted(all_pairs):
    owners[value].append(category)
shared_spellings = {v: cs for v, cs in sorted(owners.items()) if len(cs) > 1}
assert shared_spellings == {
    "comparative": ["case", "degree"],
    "direct": ["direction", "evidentiality"],
    "equative": ["case", "degree"],
    "imperative": ["clause-type", "mood"],
    "positive": ["degree", "polarity"],
    "reciprocal": ["anaphor-type", "voice"],
    "reflexive": ["anaphor-type", "voice"],
    "superlative": ["case", "degree"],
}
print(f"{len(counts)} categories, {len(all_pairs)} distinct pairs, {len(owners)} value ID spellings")
print(", ".join(f"{c}={n}" for c, n in sorted(counts.items())))
for value, categories in shared_spellings.items():
    print(value, ", ".join(categories))
PY
```

## Tradeoffs and open choices

Category-scoped values preserve the approved spellings. Globally unique value IDs would require changing at least one ID for each of the eight shared spellings or encoding category ownership in every ID. The scoped approach requires callers to carry the category when resolving a value.

Namespaces let independent sources reuse literal IDs. Authors must carry the contributor even when extending a built-in category. To reuse an existing definition intentionally, reference its full key. Load order never chooses a meaning. Promotion to the built-in set leaves existing references intact until an explicit migration.

Before choosing persistence in C04, decide how to identify a catalog release when a description needs reproducible resolution across revisions, and how to carry one definition’s evidence and its review status if needed. The structural contract leaves the evidence review workflow and representation open. The compatibility requirement is that an unchanged legacy description retains its interpretation and minimum writable schema. [B03 version selection](toolkit-compatibility-brief.md#file-sketch-and-version-selection)
