# Product roadmap and design backlog

The Product Manager set the sequence below. Detailed model boundaries, milestone acceptance criteria, and public APIs remain subject to design review.

| Order | Milestone | Outcome |
| --- | --- | --- |
| M1 | General linguistic modeling framework | Design and build Swift representations capable of describing linguistic structure across languages. Use documented analyses of diverse languages to drive the model and its tests. |
| M2 | Grammatical model | Build the grammar model on the framework. Define how it represents and relates grammatical units, patterns, features, and exceptions. |
| M3 | Common-word dictionary | Compile a dictionary of common words to supply lexical data for later generation. Decide coverage and sourcing before data collection. |
| M4 | Language inheritance and dialects | Extend the framework with transformations that model inherited changes and variation across related languages and dialects. |
| M5 | Generation | Build generative functionality on the framework, grammar model, dictionary, and transformation functions. |
| M6 | Lingva configuration UI | Pair generation configuration with the native macOS UI. |

Aldisch and English-to-Aldisch translation remain product decisions. See [requirements](requirements.md).

## Current design work

- Map the phenomena the framework must be able to represent and their relationships across linguistic domains. Use the resulting coverage map to choose an initial set of attested examples with documented analyses. Include cases that would expose assumptions inherited from one language.
- Identify what belongs in shared Swift abstractions, what belongs in a language-specific description, and what belongs in the later grammar model. Review the existing phonology and orthography types as candidates for reuse. Review public API compatibility before implementation.
- Draft acceptance tests alongside each representation. State the linguistic analysis and expected behavior independently of the code. Review supported cases, unsupported cases, and competing analyses before treating a milestone as complete.
