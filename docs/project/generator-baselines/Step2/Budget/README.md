# Step 2 draft payload measurements

The current draft budget is **16,777,216 bytes** for the expanded `generation.json` ZIP member. The live checks below measure format 1 at that boundary. The Step 2 counts serialize disposable examples against the same budget for the [Step 2 design discussion](../design.md#draft-compatibility-and-approval-choices).

## Live format 1

The live `lingva` CLI used seed 42 and exact source counts. Each case created a draft, proposed Step 1, accepted it, proposed renaming and protecting the first family, then accepted those two edits. Source names mix ASCII, accented Latin, CJK, a slash, quotes and emoji. The applied family name is 256 UTF-8 bytes. The harness reopens the pending review and the edited project in separate CLI processes.

| Case | Sources × (families + isolates) | Created | Generation pending | Generation accepted | Edit pending | Edit accepted |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Typical | 3 × (3 + 1) | 1,388 | 6,612 | 9,525 | 12,503 | 12,812 |
| High | 8 × (128 + 16) | 2,923 | 394,458 | 673,022 | 709,755 | 710,064 |
| Step 1 count ceiling | 32 × (256 + 0) | 10,235 | 2,808,349 | 4,805,097 | 4,869,013 | 4,869,322 |

Each count is the actual expanded member length after ZIP extraction and CRC verification. Project UUIDs and review nonces vary between runs and retain their byte widths. Counter digit lengths reflect the run. The report keeps only sizes and the histogram of family ID lengths. ZIP compression ratios depend on the IDs and labels and are outside these measurements.

The live CLI reopened disposable copies of the edited typical draft padded with JSON whitespace to 16,777,215 and 16,777,216 bytes. It rejected 16,777,217 with `payloadLimit` at `generation.json`. The unpadded draft stayed byte-identical through those checks. Each capture creates its own drafts and removes them when it finishes.

## Step 2 projections

The model starts with each live **Edit accepted** byte count. It measures the extra bytes of three values under an illustrative `step2` key, including the surrounding JSON punctuation.

- **Accepted forest.** Every family has an anchor record with ordered child IDs. Branch records include owner, parent, children, label, automatic origin, protection, role and route. The narrow shape adds 2 branches per family. The fully split shape adds 14, with 8 terminals at depth 3. Isolates stay in the measured format 1 base. These scenarios put every family at one shape extreme.
- **Pending review.** Each round changes one leaf in the first family or one leaf in every family in a single review. The retain case alternates the leaf's short and long labels and protection while keeping its ID. The replacement case alternates the labels and uses a fresh unprotected leaf ID each time, with its parent's child reference updated. Actual root ID widths come from the live draft. Hypothetical branch and review counters have fixed-width decimal ordinals throughout the bounded run.
- **History.** Each applied round records its before and after rows and leaves one new review pending. At round zero there is an accepted forest and a pending review, with empty Step 2 history. The **subtrees** layout repeats all rows of each touched family on both sides. The **changes** layout records the removed or changed rows on the old side and the inserted or changed rows on the new side. A retained leaf needs its own row on both sides. A replacement needs the leaf and its parent on both sides.

For each alternative, the report samples 0, 1, 8, 32 and 128 applied rounds and locates the first over-limit payload through 4,096 rounds. A round exactly at the limit fits. A null crossing means none was found through 4,096. Headroom is the limit minus projected bytes.

| Scope and shape | Layout | Bytes with zero applied rounds | First over-limit round |
| --- | --- | ---: | ---: |
| Typical, all fully split, retain IDs | Subtrees | 161,673 | 166 |
| Typical, all fully split, retain IDs | Changes | 70,223 | 1,908 |
| High, all fully split, retain IDs | Subtrees | 17,731,112 | 0 |
| High, all fully split, retain IDs | Changes | 7,267,240 | 10 |
| High, all fully split, replace leaves | Changes | 8,179,664 | 5 |
| Ceiling, narrow, first family only, retain ID | Changes | 11,754,302 | None through 4,096 |
| Ceiling, fully split, first family only, retain ID | Changes | 49,481,589 | 0 |

At the Step 1 count ceiling, the fully split accepted forest alone adds a 44,611,198-byte array, so it exceeds the budget even before measuring a pending review. Under the high fully split case, changing only one family's leaf with the change layout produced no crossing in the search for either ID case. The results are sensitive both to accepted branch count and edit scope.

These are byte totals for the specified examples. The layouts omit operation and dependency stamps, replay pins and draw records, finalized files, independent retirement indexes, downstream references and manual branching. They keep the full format 1 base and use compact UTF-8 JSON with literal non-ASCII labels. Other encodings and metadata change the result. The examples leave the format and resource choices open.

## Reproduce

From the package root, use `swift build --product lingva` and pass the built executable to `measure.py --cli` with an existing workspace-local scratch directory. The recorded run used Apple Swift 6.4.4 and Python 3.14.8 in the isolated environment supplied with the baseline.

```bash
source .build/G00/environment.sh T01DraftBudget
swift build "${options[@]}" --product lingva
swift build "${options[@]}" -c release -debug-info-format none --product lingva

budget=docs/project/generator-baselines/Step2/Budget
out=.build/T01DraftBudget
mkdir -p "$out/capture-debug" "$out/capture-release"
python3 -B "$budget/test_measure.py"
python3 -OB "$budget/test_measure.py"
python3 -B "$budget/measure.py" --cli "$out/out/debug/lingva" \
    --scratch "$out/capture-debug" --output "$out/results-debug.json"
SWIFT_DETERMINISTIC_HASHING=1 python3 -OB "$budget/measure.py" --cli "$out/out/release/lingva" \
    --scratch "$out/capture-release" --output "$out/results-release.json"
cmp "$out/results-debug.json" "$out/results-release.json"
cmp "$out/results-debug.json" "$budget/results.json"
```

The unit checks serialize complete small examples to verify the grouped byte totals. They also check reversible edits, retirement IDs, ordered child references and exact boundary arithmetic. The live boundary check separately invokes the shipping reader on copied archives. [Results JSON](results.json) · [Payload and archive limits](../../../../../Sources/LingvaGenerator/Contracts/GenerationError.swift)
