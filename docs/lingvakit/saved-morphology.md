# Saved morphology

Use `LanguageConfiguration.save(to:)` and `LanguageConfiguration.load(from:)` to save and reopen the morphology authored for a variety. A paradigm is stored with its dictionary entry, and an explicitly selected cell is stored with the reading word’s lexical reference. The shared word structure carries named realization rules, their scoped exceptions, and derivation links. Clause descriptions reuse that same word structure.

An omitted paradigm stays absent. An explicitly empty paradigm stays empty. An available cell with no linked forms keeps the form unknown, while an unavailable cell records a use that the entry does not permit. Several linked forms stay distinct, and form, cell, and sense IDs retain their entry-local scope.

## Run the example

Set `example=SavedMorphology` in the [example build commands](README.md#run-the-examples). The [public Swift example](examples/SavedMorphology.swift) writes a temporary file by default. To retain the file, pass an output path inside the workspace.

```sh
.build/guide-examples/SavedMorphology .build/saved-morphology.json
```

The example reopens *mice* with its plural selection and replacement exception. A deliberately regularized test candidate fits the regular rule, and the replacement blocks that candidate. The example also reopens *wrote* in the past cell of WRITE and follows the separate entry WRITER to its direct base WRITE.

The file stores the author's declarations. Loading reconstructs and validates the word structure and its linked descriptions. Each call to `checkRealization` or `checkRealizationWithExceptions` recomputes the comparison using the reloaded reading. Derivation lookups use indexes rebuilt from the stored links. Saved readings still require the supported detailed segment coverage.

## Configuration versions

The writer chooses the smallest supported schema version that holds the entry. A description requires version 24 or later. Named feature rules and grammatical catalog usage require version 25 or later. Authored paradigms, cell selections, realization rules and exceptions, and derivation links require version 26. In a collection, the highest minimum among the entries determines the header. Saving an entry separately uses that entry’s own minimum again.

Keep the header and fields together. A reader that supports only through version 25 rejects a version 26 file. Version 26 fields also produce an error under an older header, even when supplied as JSON null.
