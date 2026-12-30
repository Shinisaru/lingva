"""Summarize the measured trials from sample-memory.sh."""
import csv
import math
import statistics
import sys
from collections import defaultdict

if len(sys.argv) != 2:
    raise SystemExit("usage: summarize-memory.py RAW_TSV")

dimension_fields = ("entries_per_variety", "readings_per_variety", "selections_per_reading")
metrics = (
    "fixture.construct", "file.save", "file.load",
    "ordinary.entry", "ordinary.spelling", "ordinary.speech", "ordinary.reading",
    "usage.saved.check", "usage.view.build",
    "explicit.reused.entry", "explicit.reused.spelling", "explicit.reused.speech", "explicit.reused.reading",
)
workloads = defaultdict(lambda: defaultdict(dict))

with open(sys.argv[1], newline="") as stream:
    for row in csv.DictReader(stream, delimiter="\t"):
        dimensions = tuple(int(row[field]) for field in dimension_fields)
        trial = int(row["trial"])
        operation = row["operation"]
        elapsed = float(row["ms_per_call"])
        before, after = int(row["peak_before_bytes"]), int(row["peak_after_bytes"])
        if not math.isfinite(elapsed) or elapsed < 0 or not 0 < before <= after:
            raise SystemExit(f"invalid sample for {dimensions}, trial {trial}, {operation}")
        operations = workloads[dimensions][trial]
        if operation in operations:
            raise SystemExit(f"duplicate sample for {dimensions}, trial {trial}, {operation}")
        operations[operation] = row

if not workloads:
    raise SystemExit("no measurements")

output = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
output.writerow((
    *dimension_fields, "file_bytes", "operation", "trials", "calls_per_trial",
    "median_ms", "min_ms", "max_ms", "median_rss_before_bytes", "median_rss_after_bytes",
    "min_rss_after_bytes", "max_rss_after_bytes", "median_peak_before_bytes", "median_peak_after_bytes",
    "min_peak_after_bytes", "max_peak_after_bytes",
))
for dimensions, trials in workloads.items():
    if len(trials) < 2 or set(trials) != set(range(len(trials))):
        raise SystemExit(f"expected a warm-up (0) and contiguous measured trials for {dimensions}")
    if any(set(operations) != set(metrics) for operations in trials.values()):
        raise SystemExit(f"missing or unexpected operation for {dimensions}")
    file_sizes = {int(row["file_bytes"]) for operations in trials.values() for row in operations.values()}
    if len(file_sizes) != 1 or min(file_sizes) <= 0:
        raise SystemExit(f"inconsistent file sizes for {dimensions}")
    for operation in metrics:
        samples = [operations[operation] for trial, operations in trials.items() if trial != 0]
        calls = {int(row["calls"]) for row in samples}
        counts = {int(row["consumed_count"]) for row in samples}
        if len(calls) != 1 or min(calls) < 1 or len(counts) != 1 or min(counts) < 1:
            raise SystemExit(f"inconsistent work in {operation} for {dimensions}")
        milliseconds = [float(row["ms_per_call"]) for row in samples]
        resident_before = [int(row["rss_before_bytes"]) for row in samples]
        resident_after = [int(row["rss_after_bytes"]) for row in samples]
        peak_before = [int(row["peak_before_bytes"]) for row in samples]
        peak_after = [int(row["peak_after_bytes"]) for row in samples]
        output.writerow((
            *dimensions, next(iter(file_sizes)), operation, len(samples), next(iter(calls)),
            f"{statistics.median(milliseconds):.6f}", f"{min(milliseconds):.6f}", f"{max(milliseconds):.6f}",
            statistics.median(resident_before), statistics.median(resident_after), min(resident_after), max(resident_after),
            statistics.median(peak_before), statistics.median(peak_after), min(peak_after), max(peak_after),
        ))
