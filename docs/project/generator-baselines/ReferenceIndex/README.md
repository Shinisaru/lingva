# C01 reference index

The [version 1 index](index-v1.json) assembles the four reviewed offline baselines. It pins each source manifest, guide and verifier, the tracked runtime dependencies and the exact report bytes for each empirical replay. Each sample retains its own source identities, denominator, missingness and attribution.

| Baseline | Evidence and limits |
| --- | --- |
| [Comparison sources](../C01/README.md) | 1,317 comparison IDs and provenance for 6,977 rows. Preserve repeated prompts and separate editorial records. Follow the pinned Concepticon, IDS and M3 attribution and license notices. |
| [Sound sources](../SoundSources/README.md) | WALS feature joins by source language ID and PHOIBLE inventory checks. Preserve explicitly coded WALS absence, missing observations, unknown PHOIBLE marginality and zero qualifying entries as separate states. |
| [Phonology sources](../PhonologySources/README.md) | WALS joins, independent Phonotacticon lists and PHOIBLE allophone reporting. Keep empty options and missing fields separate. Conditioning and pronunciation frequency require descriptive evidence. |
| [Grammar sources](../GrammarSources/README.md) | Selected WALS and Grambank observations, source-specific joins and the published family comparisons. Missing rows, question marks and explicit zeroes have separate meanings. WOLD and M3 are additional inputs for the earlier standalone studies. |

See the linked guides and their pinned manifests for source releases, article and chapter attribution, and data notices. The index keeps the upstream tables in the local cache.

## Offline checks

Run the empirical replay from the workspace with the 13 cache files at the paths used by the four guides. Keep both WALS filename pairs where the guides specify them. The verifiers require their own original input names and exact byte pins.

```sh
python3 -B docs/project/generator-baselines/ReferenceIndex/verify.py
```

The index checks tracked references and pins, runs all four reviewed verifiers and compares their stdout byte digests. It prints one JSON result with `empirical_replay: true` only after all four reports match. A missing input, changed source, version mismatch or changed report exits with a diagnostic. Replay uses Python 3.10 or later as required by the released study scripts. The exact report bytes are verified on Python 3.14.8 in both normal and optimized mode.

Use the explicit metadata mode in a clean checkout containing the tracked baselines and their tracked dependencies.

```sh
python3 -B docs/project/generator-baselines/ReferenceIndex/verify.py --metadata-only
```

Metadata mode checks the version, sample identities, tracked file pins and public documentation references. For C01 this includes the five source releases and their paths and release references, with the Lingva table and attribution index bound to the indexed tracked pins. It reads no files from the raw cache and launches none of the empirical verifiers. Its JSON result says `mode: metadata-only` and `empirical_replay: false`.

```sh
python3 -B -m unittest discover -s docs/project/generator-baselines/ReferenceIndex -v
python3 -B -O -m unittest discover -s docs/project/generator-baselines/ReferenceIndex -v
```

## Settings, trials and test material

| Role | Reference |
| --- | --- |
| Documented Step 1 settings | Automatic breadth ranges from 0 to 100 and starts at Compact (0). The fixed draw controls are implementation references. [Step 1 handoff](../../generator-first-handoff.md) |
| Trial assumptions for Steps 2 and 3 | Bounded branching and the equal mixture of population/geography pairs belong to the planning calculations. [Calibration](../../generator-calibration.md#steps-25--scale-and-reach) |
| Author choices | Exact root counts, protected edits, manual extinct branches and fixed shares have their own acceptance cases. [Calibration and overrides](../../generator-calibration.md) |
| Public regression fixtures | The published Step 1 seed examples and Compact range, Step 2 tapes and Step 3 rank tapes are public controls. [Step 1](../Step1/README.md) · [Step 2](../Step2/README.md) · [Step 3](../Step3/README.md) |
| Reserved holdouts | The lead manages the separately reserved material. Its registry, seeds, contents and results stay outside this index. |

The empirical command runs the four source verifiers. The settings, trials and public regression entries identify separate evidence for the generator milestones.
