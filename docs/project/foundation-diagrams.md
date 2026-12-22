# LingvaKit foundation diagrams

These UML-style diagrams put the language description first. The [core linguistic model](core-linguistic-model.md) defines the relationships and records the independent test. Boxes name concepts, and arrows name relationships. Omitted relationship counts are unspecified. [Mermaid class diagram notation](https://mermaid.js.org/syntax/classDiagram.html) · [Mermaid flowchart notation](https://mermaid.js.org/syntax/flowchart.html)

## Language model

```mermaid
classDiagram
    direction LR
    class Description["Language description"]
    class Variety["Language or variety"]
    class Unit["Linguistic unit"]
    class Category["Linguistic category"]
    class Relation["Linguistic relationship"]
    class Rule["Linguistic rule"]
    class Context["Applicable context"]

    Description --> Variety : describes
    Description --> Unit : defines
    Description --> Category : defines
    Description --> Relation : specifies
    Description --> Rule : states
    Relation --> Unit : relates units
    Relation --> Category : can assign a category or value
    Rule --> Unit : may refer to units or classes of units
    Rule --> Category : may refer to categories and values
    Rule --> Context : can narrow where it applies
```

A **unit** is something the language description distinguishes, such as a sound or a word. A **relationship** connects particular units, such as a specific plural form to its dictionary entry. A **rule** says when a pattern applies and what it predicts, requires, allows, or prohibits. It may refer to a particular unit or to a class such as nouns. A language description can stand on its own. The diagram does not choose how the later grammar model will evaluate rules.

### When two rules fit the same example

The forms below belong to a toy language. They are illustrative test data.

| Rule | When it applies | What it says | Plural of `tal` | Plural of `ban` |
| --- | --- | --- | --- | --- |
| A | Any noun stem | Add `-s`. | `tals` | `bans` |
| B | Any noun stem | Add `-s` if it ends in `l` and `-en` otherwise. | `tals` | `banen` |

“Append `-s` to a noun stem to form its plural” and “A noun’s plural is its stem followed by `-s`” can both state rule A. One rule can carry both explanations or source notes. Rules A and B make different predictions, so they remain separate even though both fit `tals`. In this comparison they are alternatives. The example alone neither selects one nor makes both active. The framework does not need to decide rule equivalence automatically.

## Optional examples and source notes

These supporting concepts let someone attach examples and references to a description or a rule. A single example can illustrate more than one rule.

### Evidence and location

```mermaid
classDiagram
    direction LR
    class Source["Source"]
    class Citation["Citation locator"]
    class Attestation["Attested example"]
    class Representation["Evidence representation"]
    class ObservedOccurrence["Observed occurrence"]
    class Anchor["Evidence anchor"]

    Citation --> "1" Source : points into
    Attestation --> Citation : documented at
    Attestation --> Representation : recorded or transcribed in
    ObservedOccurrence --> Attestation : occurs in
    ObservedOccurrence --> "0..*" Anchor : anchored at
    Anchor --> "1" Representation : locates a region in
```

A citation locator can identify an example on a page. An evidence anchor locates material within a representation, such as a span in the published transcription or an interval in a recording. The same example can have more than one representation. We can cite a form from a paper even if we lack the original recording or enough information to specify its time range. Several occurrences can share an anchor, and identical wording can occur at different locations.

## Worked example — Chintang

The two examples below are separate occurrences in the same published description. The four boxes connected by thin arrows in each group represent phonological words, or units in the authors’ account of the sound pattern. The thin arrows show their order. Each group belongs to one grammatical word. Thick arrows show the host of the prefix `u-`. Dashed arrows identify the same described morpheme across two separate prefix occurrences. The diagram shows the segmental labels needed for this comparison and omits phonetic detail. [Bickel et al., §6.1, examples 50 and 50′](https://www.eva.mpg.de/documents/Linguistic%20Society%20of%20America%2C%20MUSE/Bickel_Prefix_Language_2007_1554937.pdf#page=24)

```mermaid
flowchart LR
    subgraph A["Example 50a · one grammatical word"]
        A1["kha"] --> A2["u"] --> A3["ya"] --> A4["cepte"]
        UA["u- occurrence in 50a"] --- A2
        UA == has prosodic host ==> A3
    end
    subgraph B["Example 50b · one grammatical word"]
        B1["ya"] --> B2["kha"] --> B3["u"] --> B4["cepte"]
        UB["u- occurrence in 50b"] --- B3
        UB == has prosodic host ==> B4
    end

    UA -. instantiates .-> U["Morpheme u-"]
    UB -. instantiates .-> U
```

The unlabeled lines connect each prefix occurrence to the phonological word bearing its corresponding material. In both forms, the distinct parts of the stem are `ya` and `cept`. In 50b those parts are separated by the prefixes. The stem’s evidence therefore excludes `kha`, `u`, and the final suffix `e`. Each host edge records what happened in one example. The general pattern proposed by the authors is that these prefixes select a phonological word as their host. The two example relationships and that general rule belong at different levels. [Bickel et al., §6.1, rule 48 and examples 50′](https://www.eva.mpg.de/documents/Linguistic%20Society%20of%20America%2C%20MUSE/Bickel_Prefix_Language_2007_1554937.pdf#page=25)

| Question for the model | Expected answer |
| --- | --- |
| How many words does each published example have? | One grammatical word and four phonological words under the cited analysis. The answer depends on which layer the query asks for. |
| Where does `u-` attach? | To the phonological word containing `ya` in 50a, and the one containing `cept-e` in 50b. |
| Could a host in 50a be assigned to the prefix occurrence in 50b? | No. This hosting claim requires endpoints within the same analyzed grammatical-word occurrence. |
| Could `ya` in 50b be assigned as the host in 50b? | Its endpoint would be within scope, but it would contradict the cited analysis. The fixture has to catch that error separately. |
