"""Reproduce the planning estimates. Standard library only, no project input or output."""

from collections import Counter
from hashlib import sha256
from itertools import product
from math import comb, sqrt
from struct import pack

COMPACT = (2, 3, 3, 4)
WIDE = tuple(range(2, 9))


def draw(bound, seed, source, variant, purpose, slot):
    """Independent check of the proposed Step 1 encoding."""
    attempt = 0
    while True:
        fields = pack(">6Q", seed, source, variant, purpose, slot, attempt)
        digest = sha256(b"Lingva|rng1|taxonomy.families|" + fields).digest()
        value = int.from_bytes(digest[:8], "big")
        if value >= (1 << 64) % bound:
            return value % bound
        attempt += 1


def weights(breadth, retained=0):
    if type(breadth) is not int or not 0 <= breadth <= 100:
        raise ValueError("breadth must be an integer from 0 to 100")
    result = {n: 7 * (100 - breadth) * COMPACT.count(n) + 4 * breadth
              for n in WIDE if n >= retained}
    if not sum(result.values()):
        raise ValueError("no compatible automatic total")
    return result


def select(rank, distribution):
    for n, weight in distribution.items():
        rank -= weight
        if rank < 0:
            return n
    raise AssertionError()


def trial(seed, source=1, variant=0, breadth=0):
    rank = 700 * draw(4, seed, source, variant, 0, 0) + draw(700, seed, source, variant, 2, 0)
    count = select(rank, weights(breadth))
    return "".join("I" if draw(4, seed, source, variant, 1, slot) == 0 else "F"
                   for slot in range(1, count + 1))


def binomial(n, p):
    return {i: comb(n, i) * p**i * (1 - p)**(n - i) for i in range(n + 1)}


def mix(*pairs):
    result = Counter()
    for weight, distribution in pairs:
        for count, probability in distribution.items():
            result[count] += weight * probability
    assert abs(sum(result.values()) - 1) < 1e-10
    return result


def total(counts, unit):
    """Distribution of a sum of independent copies of unit, given a random count."""
    powers = [{0: 1.0}]
    for _ in range(max(counts)):
        powers.append(mix(*[(p, {k + j: q for j, q in unit.items()})
                            for k, p in powers[-1].items()]))
    return mix(*[(p, powers[n]) for n, p in counts.items()])


def stats(distribution):
    def percentile(t):
        cumulative = 0
        for count, probability in sorted(distribution.items()):
            cumulative += probability
            if cumulative >= t - 1e-12:
                return count
        raise AssertionError()
    mean = sum(k * v for k, v in distribution.items())
    return f"{mean:.2f} [{percentile(.05)}, {percentile(.95)}]"


def exposure(breadth, isolate, sources, split=.25):
    masses = {n: w / 2800 for n, w in weights(breadth).items() if w}
    roots = total({sources: 1}, masses)
    no_family = sum(p * isolate**n for n, p in roots.items())
    no_isolate = sum(p * (1 - isolate)**n for n, p in roots.items())
    # Two obligatory children of a family. Each gets two further chances
    # along a path. A child left unsplit is terminal.
    child = {1: 1.0}
    for _ in range(2):
        child = mix((1 - split, {1: 1}), (split, total({2: 1}, child)))
    per_root = mix((isolate, {1: 1}), (1 - isolate, total({2: 1}, child)))
    languages = total(roots, per_root)
    # Three equiprobable population bands, five equiprobable geographies.
    groups = mix(*[(1 / 15, {1 + k: v for k, v in binomial(2, (size + geo) / 8).items()})
                   for size, geo in product((1, 3, 5), (0, 0, 2, 2, 2))])
    dialects = total(languages, total(groups, {1: .875, 2: .125}))
    print(f"{sources} {isolate:.3f} {split:.3f} | {stats(roots)} | "
          f"{no_isolate:.2%} {no_family:.2%} "
          f"{1 - no_isolate - no_family:.2%} | "
          f"{stats(languages)} | {stats(dialects)}")


def compare():
    # Test the entire joint count and kind-count distribution.
    samples = 65536
    cells = Counter((len(x), x.count("I")) for x in map(trial, range(samples)))
    expected = {(n, i): samples * COMPACT.count(n) / len(COMPACT) * p
                for n in set(COMPACT) for i, p in binomial(n, .25).items()}
    assert set(cells) == set(expected)
    deviations = {k: abs(cells[k] - e) / sqrt(e * (1 - e / samples))
                  for k, e in expected.items()}
    assert max(deviations.values()) < 5
    print("counts by total then isolates", sorted(cells.items()))
    print("largest absolute deviation in standard errors", round(max(deviations.values()), 3))


if __name__ == "__main__":
    for seed, variant in product((0, 1, 42), (0, 1)):
        print(seed, variant, [trial(seed, s, variant) for s in (1, 2, 3)])
    assert [trial(42, s, int(s == 2)) for s in (1, 2, 3)] == ["FIFI", "FFI", "IFF"]
    compare()
    print("sources isolate split | roots | no isolates, no family, both | languages | dialects")
    previous = [0] * 2800
    for breadth in range(101):
        masses = weights(breadth)
        actual = [select(i, masses) for i in range(2800)]
        assert all(x <= y for x, y in zip(previous, actual))
        assert all(actual.count(n) == w for n, w in masses.items())
        assert sum(actual) == 8400 + 56 * breadth
        previous = actual
    for profile in (0, 50, 100):
        print("seed 42", profile, [trial(42, s, 0, profile) for s in (1, 2, 3)])
        print(profile)
        for sources in (1, 4):
            exposure(profile, .25, sources)
    print("compact sensitivity")
    for probability in (.125, .50):
        exposure(0, probability, 1)
        exposure(0, .25, 1, probability)
    for counts in ((89, 122, 201, 94, 57), (15, 100, 62)):
        for exponent in (1.0, .9, .8):
            weights = [n**exponent for n in counts]
            print(counts, exponent, [round(100*w/sum(weights), 2) for w in weights])
