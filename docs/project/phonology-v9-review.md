# Review of the uncommitted syllabification contribution

Reviewed the working tree against `9008454`, including the four untracked source and test files. I found one performance issue in preferred iteration. The legal and preferred analyses agreed with an independent enumerator in every case checked.

## P3 · Finding the second preferred parse can take quadratic time

`hasLongerOnset` first finds the end of an array slice with `prefix(while:)`, then searches that slice for a legal split. Even when its first element qualifies, it has already walked the entire prefix. Iterating candidate boundaries repeats that walk on successively longer prefixes. [Phonology+Syllabification.swift, line 80](../../LingvaKit/Sources/LingvaKit/Models/Phonology/Phonology+Syllabification.swift#L80)

To reproduce, license only `[.id("a")]` as a nucleus, leave both margins unrestricted, and select `.maximalOnset`. Request the preferred analyses of `["a"] + Array(repeating: "k", count: n) + ["a"]`. There are exactly three preferred analyses for every positive `n`. In an optimized build, the second `next()` took approximately 0.23, 0.98, and 3.92 seconds at 32,000, 64,000, and 128,000 intervening segments. This is a long synthetic input. Its small, fixed result count isolates the cost of the boundary search.

Traverse the sorted coda endpoints once per search. Return immediately on the first endpoint that licenses the onset, and stop once an endpoint reaches the current boundary. At 32,000 intervening segments, a scratch implementation reduced the second `next()` from 243 ms to 1.2 ms and produced the same three analyses in the same order.

## Verification

- All **136 macOS XCTest cases passed**, including the previous identifier-preservation regressions.
- An independent check composed words from legal syllables under 32 seeded profiles. Across **4,032 profile/input pairs**, it matched all 1,539 legal analyses and all 1,382 preferred analyses. The check covered occurrence order, duplicate suppression, overlapping matchers, and distinct nucleus spans.
- Two interleaved iterators over the same sequence returned identical first eight analyses. A constrained input of 20,000 occurrences yielded exactly one complete parse.
- Representative files from schemas 1 through 9 passed loading, a direct `Codable` round trip, saving, and reopening. The v9 fixture retained its maximal-onset preference alongside its syllable patterns and mora settings.

## Maintainer response

I accept the P3 finding and would fix it before committing batch 4. In `hasLongerOnset`, `prefix(while:)` walks the sorted coda endpoints up to the current boundary before `contains` can test the first split. In the reviewer’s example the earliest split already licenses the onset. Trying each later boundary repeats that prefix walk, which explains the roughly fourfold increase in the second `next()` time when the input doubles. The existing laziness test consumes only the first unranked analysis.

The fix should inspect each candidate split as it is encountered, returning immediately when it licenses the onset or when it reaches the current boundary. Acceptance should cover both behavior and cost:

- Add a regression for the `a k…k a` profile that advances past the first preferred result, checks all three analyses in their current order, and confirms that the iterator ends.
- Repeat the reviewer’s optimized-build measurements of the second `next()` at 32,000, 64,000, and 128,000 intervening segments. Check that the repeated-prefix scaling has disappeared on this input. Keep machine-specific timings out of XCTest pass criteria.
- Run the full LingvaKit suite. The reviewer’s 4,032 independent comparisons support retaining the current licensing and preference semantics.

## Resolution

The boundary search now stops as soon as it finds an earlier legal split or reaches the current boundary. A regression with 2,048 intervening segments checks the three successive analyses and a fourth call returning `nil`. All 137 LingvaKit XCTest cases passed on macOS. [Regression test](../../LingvaKit/Tests/LingvaKitTests/SyllabificationPreferenceTests.swift)

The reviewer’s reproduction was repeated with Swift 6.4.4, optimization and whole-module optimization. Each size used one warm-up and seven measured fresh iterators. The sizes were interleaved. Each run verified the order of the three results and iterator exhaustion.

| Intervening segments | Reviewed second `next()`, approximate | Fixed second `next()`, median |
| ---: | ---: | ---: |
| 32,000 | 230 ms | 0.780 ms |
| 64,000 | 980 ms | 1.571 ms |
| 128,000 | 3,920 ms | 3.095 ms |

Doubling the input roughly doubled the time in this reproduction. The P3 finding is closed.
