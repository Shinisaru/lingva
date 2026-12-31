# Step 8.1 · Evidence for writing and spelling

**31 December 2026.** The linguists examined script transmission and spelling design independently, then challenged each other’s proposals. The transfer review asked how a reader could recover vowels a source system leaves unwritten. The spelling review asked what happens when two letters are both a single sound and a possible sequence of sounds. They agreed to test complete words, give the author transcription its own rules, and preserve intentional ambiguity in local writing. The [proposal](writing-generation.md) describes how to generate and check both outputs.

## What travels between languages?

The [Unicode script model](https://www.unicode.org/reports/tr24/) distinguishes a shared script from the particular signs a language uses. Japanese adoption of Chinese characters and development of kana illustrate the historical relationship the author wants. [Unicode chapter 18](https://www.unicode.org/versions/Unicode17.0.0/core-spec/chapter-18/) describes both. R32 limits generation to letter-based systems. The following cases exercise transfer within that scope.

* Persian initially reused letters for similar sounds when writing /p č ž g/ and later distinguished them with marks. Its short vowels could go unwritten. A recipient can accept ambiguity first and resolve only some of it later. [Encyclopaedia Iranica, Phonology and orthography](https://www.iranicaonline.org/articles/arabic-v/)
* Pashto uses the Persian variety of the script with additional distinctions. A third community can therefore receive innovations made by an intermediary. Record what the immediate source used at the time. [Skjærvø, Scripts of Modern Iranian Languages](https://www.iranicaonline.org/articles/iran-vi3-writing-systems/)
* The Māori alphabet drew on English letters. Māori uses ⟨ng⟩ and ⟨wh⟩, and vowel length has been unmarked, doubled or shown by a macron. A shared alphabet leaves room for local conventions and later alternatives. [Te Ara on the alphabet’s source](https://teara.govt.nz/en/matauranga-hangarau-information-technology/page-3) and [on vowel length](https://teara.govt.nz/en/te-reo-maori-the-maori-language/page-1)
* German ß is a distinct letter with spelling conventions. The [official German rules, §25](https://grammis.ids-mannheim.de/rechtschreibung/6180) describe its distribution and permit both STRASSE and STRAẞE for uppercase *Straße*. A blanket replacement of ß with ss would lose the authored distinction. Let each variety determine its own conventions.

These cases establish available strategies. They give no representative probability of acquiring writing, choosing a particular source or reforming an existing system.

## Why test words and their histories?

| Control | Consequence for generation |
| --- | --- |
| [New Zealand curriculum](https://newzealandcurriculum.tahurangi.education.govt.nz/5637303583.p) contrasts *wahine* and *wāhine*. [Te Taura Whiri §7.1](https://assets.nationbuilder.com/tetaurawhiri/pages/27659/attachments/original/1644789635/Guidelines_for_Maori_Language_Orthography.pdf#page=5) keeps both vowels in *toko-* + *ono* → *tokoono*. | Length can distinguish forms. Replacing every adjacent pair with a long vowel would erase a boundary the convention preserves. |
| [English spelling appendix, pp. 3 and 7](https://assets.publishing.service.gov.uk/media/5a7ccc06ed915d63cc65ce61/English_Appendix_1_-_Spelling.pdf) describes plural ⟨s⟩ in *cats* and *dogs* and the formerly pronounced initial letter in *knee*. | A stable ending can have different pronunciations. An older written form can survive a sound change. Require a separate explanation for each. |
| [Unicode chapter 7, figure 7-3](https://www.unicode.org/versions/Unicode17.0.0/core-spec/chapter-7/) gives Vietnamese Ẩ as U+1EA8 or U+0041 U+0302 U+0309. | Distinguish vowel identity and tone. Equivalent encodings must give the same reading. Counting code points cannot recover the author’s spelling units. |
| Library of Congress [Arabic §21(a)](https://www.loc.gov/catdir/cpso/romanization/arabic.pdf#page=9) separates d and h in *Adʹham*. Its [Japanese §5](https://www.loc.gov/catdir/cpso/romanization/japanese.pdf#page=13) separates n from y in *hon'yaku*. | A separator can prevent a wrong reading in an editorial rendering. Such a device can be useful to an author even if the fictional community never writes. |

## A reproducible ambiguity check

The lead enumerated 64 synthetic two-syllable pronunciations. Each syllable begins with /s/, /h/, /ʃ/ or a permitted /s/ + /h/ cluster, followed by short or long /a/. Compare ⟨sh⟩ for both choices with ⟨sh⟩ for /ʃ/ and ⟨s'h⟩ for the cluster. Independently vary whether long /a/ has a macron.

| Separate the cluster | Mark length | Distinct strings | Pronunciations sharing their string | Largest group |
| --- | --- | ---: | ---: | ---: |
| No | No | 9 | 64 | 16 |
| No | Yes | 36 | 48 | 4 |
| Yes | No | 16 | 64 | 4 |
| Yes | Yes | 64 | 0 | 1 |

A chart listing ⟨s⟩, ⟨h⟩ and ⟨sh⟩ looks unambiguous in isolation. Here even marking length leaves *shasa* open to two readings. The result depends on the permitted clusters. Do not penalize a system for combinations the language excludes. The counts measure collisions on this fixture only. They say nothing about reading speed or the frequency of these choices in real languages.

Run with Python 3 from the workspace. Each output row gives the two switches, input count and three result columns.

```python
from collections import Counter
from itertools import product

forms = list(product(["s", "h", "ʃ", "sh"], ["a", "aː"], repeat=2))
for separate, length in product([False, True], repeat=2):
    def spell(c, v):
        initial = {"ʃ": "sh", "sh": "s'h" if separate else "sh"}.get(c, c)
        return initial + ("ā" if length and v == "aː" else "a")
    counts = Counter(spell(c, v) + spell(d, w) for c, v, d, w in forms)
    print(separate, length, len(forms), len(counts),
          sum(n for n in counts.values() if n > 1), max(counts.values()))
```
