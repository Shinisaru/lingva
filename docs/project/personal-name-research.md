# Step 8.2 · Evidence for generating personal names

**31 December 2026.** Two linguists independently reviewed name formation and historical transfer, then tested each other’s proposals. The first challenged the assumption that a parent-derived name always needs a known parent. The second showed that speakers can adopt a form heard in direct address. The [procedure](personal-name-generation.md) now distinguishes the historical source, the form encountered, the current naming rule and a particular person’s use of the name.

## How names are made

* [Unicode CLDR on person names](https://www.unicode.org/reports/tr35/tr35-personNames.html) covers single names, multiple surnames and chains of names derived from parents. It provides useful formatting cases. A formatting pattern alone cannot explain how a community chooses names.
* [Ìkọ̀tún on Yorùbá](https://bop.unibe.ch/linguistik-online/article/download/1633/2758?inline=1) analyzes *Babatúndé* as formed from several elements. [Oxford’s Lexicon of Greek Personal Names](https://www.lgpn.ox.ac.uk/formation-names) documents compound names and affectionate forms such as *Kleommas* from *Kleomenes*. One name part can have internal grammar. A familiar form can require more than cutting off the last syllable.
* [Iceland’s naming guidance](https://island.is/en/name-giving/icelandic-naming-convention-surnames) allows reference to either parent or both. Siblings can differ. [Oxford’s Greek examples](https://www.lgpn.ox.ac.uk/node/2178301) show a relationship expressed by a case form or a derived adjective. Forms in *-ides* also survived as independent names after losing the implication of parentage. Distinguish a live rule, a conventional name and a family name passed down intact.
* [Grant and Zelenietz, Kilenge case study, p. 9 of the PDF](https://ans-names.pitt.edu/ans/article/download/1011/1010/2024#page=9) describe referring to a person through a child’s name in a meeting. Direct address has different restrictions. A name can be replaced by another expression in a particular context. [WALS 36](https://wals.info/chapter/36) distinguishes one named person with companions from several people who share a name.

## Counterparts and actual use

The [cross-language list for Jindřich](https://www.behindthename.com/name/jindr18ich) includes English *Henry*, Italian *Enrico* and German *Heinrich*. The [historical record for Henry](https://dmnes.org/name/Henry) separately documents older forms. Neither source determines which form to use for a particular person. Czech Radio uses [*Jindřich VIII.*](https://vltava.rozhlas.cz/kralova-prizen-7884075) for the English king and retains [*Henry Ford*](https://radiozurnal.rozhlas.cz/zacalo-touhou-preletet-zeleznou-oponu-do-rakouska-slovaci-predstavuji-letajici-6207783) for the industrialist. This is a counterexample to unconditional replacement.

## What exactly was borrowed?

| Observed case | Design consequence |
| --- | --- |
| [LearnGaelic](https://learngaelic.scot/look/look.jsp?b=BM11) traces English *Hamish* to the direct address form *a Sheumais* of *Seumas*. [Scottish registrations in 2023](https://nrscotland.gov.uk/publications/babies-first-names-2023/) independently demonstrate continued use of *Hamish*. | A recipient can use the heard form as an ordinary name without adopting the donor’s grammatical rule. Registrations alone cannot identify the language a family speaks. |
| [Finnish Language Office](https://kielitoimistonohjepankki.fi/ohje/nimien-taivutus-vieraskieliset-nimet/) gives *Bachin* and *Bachiin* for *Bach*. | A visitor’s name can take local endings. Such use supplies no evidence that the community has started giving that name to children. |
| [Te Ara](https://teara.govt.nz/en/biographies/1t82/te-waharoa-wiremu-tamihana-tarapipipi) records Tarapīpipi receiving the name Wiremu Tāmihana in 1839. | A known naming occasion belongs to a person. It does not date the first adoption of either component by the community. |
| The [Dictionary of Medieval Names from European Sources](https://dmnes.org/name/John) traces a Latin form through Greek to Hebrew. | Preserve intermediaries and earlier origins separately. A remote origin does not establish direct contact. |

## How often should a name recur?

### Does a uniform draw work?

[National Records of Scotland, 2024](https://nrscotland.gov.uk/publications/babies-first-names-2024/) reports registrations, distinct first names and the share of babies with a name recorded only once within each published group. The linguist studying naming systems tested whether a uniform draw from a fixed stock can reproduce both diversity and rarity. The lead reproduced the calculation.

| Published group | Registrations | Distinct names | Trial stock | Expected distinct | Observed unshared | Uniform prediction |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Girls | 22,329 | 4,673 | 4,714 | 4,672.69 | 14% | 0.876% |
| Boys | 23,422 | 3,925 | 3,935 | 3,924.78 | 10.8% | 0.260% |

For N independent draws from M equally likely names, expected distinct names are M × (1 − (1 − 1/M)ᴺ). The probability that no other draw matches a particular draw is (1 − 1/M) raised to N − 1. Choose the integer M whose expected distinct count is closest to the observed D. This check is reproducible with Python 3.

```python
for n, d in [(22329, 4673), (23422, 3925)]:
    def expected(m):
        return m * (1 - (1 - 1/m)**n)
    m = min(range(d, 2*d + 1), key=lambda x: abs(expected(x) - d))
    print(m, round(expected(m), 2), round(100 * (1 - 1/m)**(n - 1), 3))
```

Even a stock fitted to the distinct count produces too few unshared names here. Allow unequal reuse of established names and a supply of less frequent names. A once-recorded name could be a long-established choice. The figures cannot identify the share of newly formed names.

### Can popularity change independently of the available names?

The lead compared the first 100 rows in each column of the US Social Security Administration’s [1960s](https://www.ssa.gov/oact/babynames/decades/names1960s.html) and [2010s](https://www.ssa.gov/oact/babynames/decades/names2010s.html) tables. For each column sum the first ten counts and divide by the sum of the first hundred. Compare the sets of 100 exact published names across the two periods. The [collection rules](https://www.ssa.gov/oact/babynames/background.html) combine some punctuation and spacing differences while retaining distinct spellings.

| Published group | Top 100 count in 1960s | Top ten share within 100 | Top 100 count in 2010s | Top ten share within 100 | Names common to both lists |
| --- | ---: | ---: | ---: | ---: | ---: |
| Boys | 14,158,035 | 38.72% | 8,173,430 | 18.99% | 20 |
| Girls | 10,800,976 | 25.55% | 5,771,625 | 25.19% | 5 |

In the second row, concentration is similar even though only five names remained in both lists. A name can leave a popular list and remain available. Let prominence shift independently of the survival of a name. The tables describe particular registration practices. They establish no universal group divisions, time interval, stock size or probabilities for fictional communities.
