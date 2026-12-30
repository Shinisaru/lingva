#!/usr/bin/env python3
"""Build a public P3 client and run fresh-process measurements in a workspace directory."""

import argparse
import csv
import os
from pathlib import Path
import platform
import statistics
import subprocess


ROOT = Path(__file__).resolve().parents[1]
COUNTS = (128, 1024, 2048)
DEFAULT_CASES = [(e, r) for e in COUNTS for r in COUNTS] + [(512, 512)]
FIELDS = (
    "entries", "readings", "trial", "file_bytes", "wall_ms", "cpu_ms",
    "resident_before_bytes", "resident_after_bytes", "peak_before_bytes", "peak_after_bytes",
    "load1_before", "load1_after",
)


def case(value):
    parts = value.split(":")
    if len(parts) != 2 or not all(part.isascii() and part.isdecimal() for part in parts):
        raise argparse.ArgumentTypeError("expected ENTRIES:READINGS")
    counts = tuple(map(int, parts))
    if not all(1 <= count <= 2048 for count in counts):
        raise argparse.ArgumentTypeError("counts must be in 1...2048")
    return counts


def build(output, products):
    directories = {key: output / key for key in ("tmp", "clang", "modules", "cache", "config", "security")}
    for directory in directories.values():
        directory.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, TMPDIR=str(directories["tmp"]), CLANG_MODULE_CACHE_PATH=str(directories["clang"]),
               SWIFTPM_MODULECACHE_OVERRIDE=str(directories["modules"]))
    with (output / "build.log").open("w") as log:
        if products is None:
            subprocess.run(
                ["swift", "build", "-c", "release", "--disable-sandbox", "--jobs", "6",
                 "--scratch-path", str(output / "release"), "--cache-path", str(directories["cache"]),
                 "--config-path", str(directories["config"]), "--security-path", str(directories["security"])],
                cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT, check=True,
            )
            products = output / "release/out/Products/Release"
        binary = output / "ReloadProfile"
        subprocess.run(
            ["swiftc", "-swift-version", "6", "-O", "-g", "-parse-as-library",
             "-module-cache-path", str(directories["modules"]), "-I", str(products),
             "-L", str(products), "-lLingvaKit", "Benchmarks/ReloadProfile.swift",
             "Benchmarks/MemoryFixture.swift", "-o", str(binary)],
            cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT, check=True,
        )
    return binary


def fixture(output, counts):
    return output / f"v33-{counts[0]}-{counts[1]}.json"


def matrix(binary, output, cases, trials):
    with (output / "checks.log").open("w") as log:
        for counts in cases:
            file = fixture(output, counts)
            args = [str(file), *map(str, counts)]
            subprocess.run([binary, "make", *args], stdout=log, check=True)
            subprocess.run([binary, "check", *args], stdout=log, check=True)
    rows = []
    with (output / "samples.tsv").open("w") as log:
        writer = csv.writer(log, delimiter="\t", lineterminator="\n")
        writer.writerow(FIELDS)
        for trial in range(trials + 1):
            offset = trial % len(cases)
            for counts in cases[offset:] + cases[:offset]:
                file = fixture(output, counts)
                start = os.getloadavg()[0]
                observation = subprocess.check_output([binary, "load", file], text=True).strip().split("\t")
                end = os.getloadavg()[0]
                if len(observation) != 6:
                    raise ValueError(f"unexpected timed output: {observation}")
                row = (*counts, trial, file.stat().st_size, *map(float, observation), start, end)
                writer.writerow(row)
                rows.append(dict(zip(FIELDS, row, strict=True)))
            log.flush()
            print(f"Completed load round {trial}/{trials}", flush=True)
    with (output / "summary.tsv").open("w") as log:
        writer = csv.writer(log, delimiter="\t", lineterminator="\n")
        writer.writerow(("entries", "readings", "file_bytes", "wall_min_ms", "wall_median_ms", "wall_max_ms",
                         "cpu_median_ms", "rss_after_median_bytes", "peak_median_bytes", "peak_max_bytes"))
        for counts in sorted(cases):
            selected = [r for r in rows if (r["entries"], r["readings"]) == counts and r["trial"] > 0]
            wall = [r["wall_ms"] for r in selected]
            writer.writerow((*counts, selected[0]["file_bytes"], min(wall), statistics.median(wall), max(wall),
                             statistics.median(r["cpu_ms"] for r in selected),
                             statistics.median(r["resident_after_bytes"] for r in selected),
                             statistics.median(r["peak_after_bytes"] for r in selected),
                             max(r["peak_after_bytes"] for r in selected)))


def profile(binary, output, counts):
    file = fixture(output, counts)
    stem = output / f"sample-{counts[0]}-{counts[1]}"
    # Only the load loop executes in this dedicated client process.
    with stem.with_suffix(".log").open("w") as log:
        with subprocess.Popen([binary, "profile", file], stdout=log, stderr=log) as process:
            seconds = "6" if counts == (2048, 2048) else "3"
            sample = subprocess.run(
                ["/usr/bin/sample", str(process.pid), seconds, "1", "-mayDie", "-file", str(stem.with_suffix(".txt"))],
                stdout=log, stderr=subprocess.STDOUT,
            )
            if sample.returncode != 0:
                process.terminate()
                raise RuntimeError(f"sample failed. See {stem.with_suffix('.log')}")
            if process.wait() != 0:
                raise RuntimeError(f"profile load failed. See {stem.with_suffix('.log')}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / ".build/i02-reload-profile/measurements")
    parser.add_argument("--products", type=Path, help="Reuse already built Release products")
    parser.add_argument("--phase", choices=("matrix", "profile", "project"), default="matrix")
    parser.add_argument("--case", type=case, action="append", dest="cases")
    parser.add_argument("--trials", type=int, default=5)
    options = parser.parse_args()
    output = options.output.resolve()
    if not output.is_relative_to(ROOT / ".build") or output == ROOT / ".build":
        parser.error("--output must be a directory inside the checkout's .build")
    if not 3 <= options.trials <= 12:
        parser.error("--trials must be in 3...12")
    cases = options.cases or (DEFAULT_CASES if options.phase == "matrix" else [(128, 2048), (2048, 2048)])
    if len(set(cases)) != len(cases) or len(cases) > 16:
        parser.error("supply at most 16 distinct cases")
    output.mkdir(parents=True, exist_ok=True)
    binary = output / "ReloadProfile"
    if options.phase == "matrix" or options.products is not None or not binary.is_file():
        binary = build(output, options.products)
    with (output / "host.log").open("a") as log:
        print(platform.platform(), "logical CPUs", os.cpu_count(), options.phase, "load averages", os.getloadavg(), file=log)
        subprocess.run(["swift", "--version"], stdout=log, stderr=subprocess.STDOUT, check=True)
        for name in ("hw.model", "hw.memsize"):
            subprocess.run(["sysctl", name], stdout=log, stderr=subprocess.STDOUT, check=False)
    if options.phase == "matrix":
        matrix(binary, output, cases, options.trials)
    elif options.phase == "profile":
        for counts in cases:
            profile(binary, output, counts)
    else:
        for counts in cases:
            with (output / f"project-{counts[0]}-{counts[1]}.tsv").open("w") as log:
                print("trial\tlexical_references\twall_ms\treadings", file=log, flush=True)
                subprocess.run([binary, "project", fixture(output, counts)], stdout=log, check=True)


if __name__ == "__main__":
    main()
