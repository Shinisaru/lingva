"""Replay the published Step 6.1 weight trials on verified descriptive bands."""

import argparse
from decimal import Context, Decimal, ROUND_HALF_EVEN, localcontext
from fractions import Fraction
from hashlib import sha256
from itertools import combinations
import json
from pathlib import Path
import sys


HERE = Path(__file__).resolve().parent
BASELINES = HERE.parent
SOURCE_PINS = {
    "InventoryEvidence/inventory-v1.json": "953ac044d009712719dbdac4a5051dd4280533a91f9d50d34df804c94f0131f3",
    "DiphthongEvidence/diphthongs-v1.json": "cb8354fc391bad232cbe8e13e7f69714f90fe7e5a01260feac43365149935d06",
}
EXPONENTS = ("1", "0.9", "0.8")
NONE_PROBABILITIES = (Fraction(1, 4), Fraction(1, 2), Fraction(3, 4))
DIPHTHONG_BANDS = ("small", "medium", "large")
POWER_PRECISION = 70
DISPLAY_PLACES = 12


def load_sources():
    data = {}
    for path, digest in SOURCE_PINS.items():
        raw = (BASELINES / path).read_bytes()
        if sha256(raw).hexdigest() != digest:
            raise ValueError(f"{path}: SHA-256 mismatch")
        data[path.split("/")[0]] = json.loads(raw)
    return data["InventoryEvidence"], data["DiphthongEvidence"]


def transformed(count, exponent):
    if exponent == "1":
        return Fraction(count)
    with localcontext(Context(prec=POWER_PRECISION, rounding=ROUND_HALF_EVEN)) as context:
        return Fraction(context.power(Decimal(count), Decimal(exponent)))


def positive_trial(counts, eligible, exponent, *, missing=(), unseen=()):
    if exponent not in EXPONENTS:
        raise ValueError(f"unsupported trial exponent {exponent!r}")
    if any(type(count) is not int or count < 0 for count in counts.values()):
        raise ValueError("observed counts must be nonnegative integers")
    evidence = {option: "positive_observation" if count else "observed_zero" for option, count in counts.items()}
    for options, label in ((missing, "missing"), (unseen, "unseen")):
        for option in options:
            if option in evidence:
                raise ValueError(f"duplicate evidence classification for {option!r}")
            evidence[option] = label
    allowed = set(eligible)
    if not allowed <= evidence.keys():
        raise ValueError("eligibility contains an unknown option")

    weights = {option: transformed(count, exponent) for option, count in counts.items() if option in allowed and count}
    result = {
        "choices": {
            name: {"eligible": name in allowed, "evidence": state, "observed_count": counts.get(name)}
            for name, state in evidence.items()
        },
        "transformed_weights": weights,
    }
    total = sum(weights.values())
    if not total:
        return {
            **result,
            "status": "unavailable",
            "reason": "no_positive_observed_weights" if allowed else "no_eligible_choices",
        }
    return {
        **result,
        "status": "available",
        "shares": {option: weights.get(option, Fraction(0)) / total for option in evidence},
    }


def with_none(positive, probability, *, none_eligible=True, require_unseen=False):
    if probability not in NONE_PROBABILITIES:
        raise ValueError("unsupported None trial probability")
    probability = Fraction(probability)
    result = {"trial_none_probability": str(probability)}
    if require_unseen:
        return {**result, "status": "unavailable", "reason": "none_conflicts_with_require"}
    if not none_eligible:
        return {**result, "status": "unavailable", "reason": "none_is_ineligible"}
    if positive["status"] != "available":
        return {**result, "status": "unavailable", "reason": "positive_branch_has_no_supported_choice"}
    return {
        **result,
        "status": "available",
        "none_share": probability,
        "positive_band_shares": {name: (1 - probability) * value for name, value in positive["shares"].items()},
    }


def decimal_text(value):
    scaled = round(value * 10 ** DISPLAY_PLACES)
    whole, part = divmod(scaled, 10 ** DISPLAY_PLACES)
    return f"{whole}.{part:0{DISPLAY_PLACES}d}"


def display_none(trial):
    result = {key: value for key, value in trial.items() if key != "positive_band_shares"}
    if trial["status"] == "available":
        result["none_share"] = str(trial["none_share"])
        result["positive_band_shares"] = {name: decimal_text(value) for name, value in
                                          trial["positive_band_shares"].items()}
    return result


def display_positive(trial, exponent):
    result = {
        "status": trial["status"],
        "transformed_weights": {name: decimal_text(value) for name, value in trial["transformed_weights"].items()},
    }
    if trial["status"] == "available":
        result["shares"] = {name: decimal_text(value) for name, value in trial["shares"].items()}
        if exponent == "1":
            result["exact_shares"] = {name: str(value) for name, value in trial["shares"].items()}
    else:
        result["reason"] = trial["reason"]
    return result


def enumerate_subsets(counts, *, include_none=False):
    scenarios = []
    for size in range(len(counts) + 1):
        for eligible in combinations(counts, size):
            trials = {}
            for exponent in EXPONENTS:
                computed = positive_trial(counts, eligible, exponent)
                report = display_positive(computed, exponent)
                if include_none:
                    report["none_trials"] = [display_none(with_none(computed, p)) for p in NONE_PROBABILITIES]
                trials[exponent] = report
            scenarios.append({"eligible": list(eligible), "trials": trials})
    return scenarios


def band_input(counts, bounds, denominator, *, include_none=False):
    if sum(counts.values()) != denominator:
        raise ValueError("observed band counts disagree with the source denominator")
    return {
        "observed_denominator": denominator,
        "bands": {name: {"count": count, "range": bounds[name]} for name, count in counts.items()},
        "eligible_subsets": enumerate_subsets(counts, include_none=include_none),
    }


def synthetic_controls():
    counts = {"supported": 9, "excluded": 30, "zero": 0}
    eligible = ("supported", "zero", "missing", "unseen")
    mixed = positive_trial(counts, eligible, "0.9", missing=("missing",), unseen=("unseen",))
    empty = positive_trial(counts, eligible[1:], "0.9", missing=("missing",), unseen=("unseen",))
    probability = Fraction(1, 2)
    return {
        "positive_and_unsupported": {**display_positive(mixed, "0.9"), "choices": mixed["choices"]},
        "no_positive_support": {**display_positive(empty, "0.9"), "choices": empty["choices"]},
        "no_positive_support_with_none": display_none(with_none(empty, probability)),
        "ineligible_none": display_none(with_none(mixed, probability, none_eligible=False)),
        "none_with_require": display_none(with_none(mixed, probability, require_unseen=True)),
    }


def build_report():
    inventory, diphthongs = load_sources()
    features = inventory["wals"]["size_bands"]
    consonants, vowels = (
        band_input(feature["code_counts"], {key: band["range"] for key, band in feature["bands"].items()},
                   feature["observed"])
        for feature in (features["1A"], features["2A"])
    )
    movement_bands = diphthongs["size_counts"]["positive_size_bands"]
    study = diphthongs["sample"]
    positives = band_input(
        {name: movement_bands[name]["count"] for name in DIPHTHONG_BANDS},
        {name: movement_bands[name]["range"] for name in DIPHTHONG_BANDS},
        study["positive_inventory_denominator"], include_none=True,
    )
    return {
        "version": 1,
        "sources": {
            "sha256": SOURCE_PINS,
            "wals_revision": inventory["sources"]["wals_revision"],
            "wals_attribution": inventory["sources"]["attribution"]["wals"],
            "phoible_release": diphthongs["source"]["release"],
            "phoible_attribution": diphthongs["source"]["attribution"],
        },
        "trial": {
            "exponents": list(EXPONENTS),
            "none_probabilities": list(map(str, NONE_PROBABILITIES)),
            "power_precision_decimal_digits": POWER_PRECISION,
            "display_decimal_places": DISPLAY_PLACES,
        },
        "consonant_size": consonants,
        "vowel_size": vowels,
        "positive_diphthong_size": {
            **positives,
            "coded_inventory_denominator": study["coded_inventory_denominator"],
            "zero_proxy_matches_outside_trial": study["zero_proxy_matches"],
        },
        "synthetic_controls": synthetic_controls(),
    }


def report_bytes(report):
    return (json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode("utf-8")


def verify():
    report = build_report()
    if report_bytes(report) != (HERE / "results-v1.json").read_bytes():
        raise ValueError("results-v1.json: differs from the recomputed report")
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    try:
        report = verify()
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    sys.stdout.buffer.write(report_bytes(report))


if __name__ == "__main__":
    main()
