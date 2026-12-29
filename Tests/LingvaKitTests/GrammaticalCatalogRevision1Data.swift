// Captured through GrammaticalCatalog.builtIn at commit 89379e2.
// The records are sorted by key. Each definition retains its original evidence order.
let grammaticalCatalogRevision1JSON = #"""
    {
      "categories": [
        {
          "key": {"id": "adjective-inflection", "namespace": "built-in"},
          "definition": "The series of adjective forms selected by the grammatical context.",
          "label": null,
          "evidence": [
            {"id": "adjective-inflection/strong", "namespace": "built-in"},
            {"id": "adjective-inflection/weak", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "anaphor-type", "namespace": "built-in"},
          "definition": "The relation expressed by a pronominal anaphor between participants and its antecedent.",
          "label": null,
          "evidence": [
            {"id": "anaphor-type/reciprocal", "namespace": "built-in"},
            {"id": "anaphor-type/reflexive", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "animacy", "namespace": "built-in"},
          "definition": "A classification by grammatical behavior associated with life or humanness.",
          "label": null,
          "evidence": [
            {"id": "animacy/animate", "namespace": "built-in"},
            {"id": "animacy/human", "namespace": "built-in"},
            {"id": "animacy/inanimate", "namespace": "built-in"},
            {"id": "animacy/nonhuman", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "aspect", "namespace": "built-in"},
          "definition": "How a situation is viewed in its temporal development.",
          "label": null,
          "evidence": [
            {"id": "aspect/habitual", "namespace": "built-in"},
            {"id": "aspect/imperfective", "namespace": "built-in"},
            {"id": "aspect/iterative", "namespace": "built-in"},
            {"id": "aspect/perfect", "namespace": "built-in"},
            {"id": "aspect/perfective", "namespace": "built-in"},
            {"id": "aspect/progressive", "namespace": "built-in"},
            {"id": "aspect/prospective", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "case", "namespace": "built-in"},
          "definition": "The grammatical relation of a nominal expression to its surroundings.",
          "label": null,
          "evidence": [
            {"id": "case/abessive", "namespace": "built-in"},
            {"id": "case/ablative", "namespace": "built-in"},
            {"id": "case/absolutive", "namespace": "built-in"},
            {"id": "case/accusative", "namespace": "built-in"},
            {"id": "case/adessive", "namespace": "built-in"},
            {"id": "case/allative", "namespace": "built-in"},
            {"id": "case/benefactive", "namespace": "built-in"},
            {"id": "case/causal-final", "namespace": "built-in"},
            {"id": "case/comitative", "namespace": "built-in"},
            {"id": "case/comparative", "namespace": "built-in"},
            {"id": "case/considerative", "namespace": "built-in"},
            {"id": "case/dative", "namespace": "built-in"},
            {"id": "case/delative", "namespace": "built-in"},
            {"id": "case/distributive", "namespace": "built-in"},
            {"id": "case/elative", "namespace": "built-in"},
            {"id": "case/equative", "namespace": "built-in"},
            {"id": "case/ergative", "namespace": "built-in"},
            {"id": "case/essive", "namespace": "built-in"},
            {"id": "case/genitive", "namespace": "built-in"},
            {"id": "case/illative", "namespace": "built-in"},
            {"id": "case/inessive", "namespace": "built-in"},
            {"id": "case/instrumental", "namespace": "built-in"},
            {"id": "case/lative", "namespace": "built-in"},
            {"id": "case/locative", "namespace": "built-in"},
            {"id": "case/nominative", "namespace": "built-in"},
            {"id": "case/partitive", "namespace": "built-in"},
            {"id": "case/perlative", "namespace": "built-in"},
            {"id": "case/subelative", "namespace": "built-in"},
            {"id": "case/subessive", "namespace": "built-in"},
            {"id": "case/sublative", "namespace": "built-in"},
            {"id": "case/superessive", "namespace": "built-in"},
            {"id": "case/superlative", "namespace": "built-in"},
            {"id": "case/temporal", "namespace": "built-in"},
            {"id": "case/terminative", "namespace": "built-in"},
            {"id": "case/translative", "namespace": "built-in"},
            {"id": "case/vocative", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "clause-type", "namespace": "built-in"},
          "definition": "The grammatical form of a clause, which can be described independently of its communicative intent.",
          "label": null,
          "evidence": [
            {"id": "clause-type/declarative", "namespace": "built-in"},
            {"id": "clause-type/exclamative", "namespace": "built-in"},
            {"id": "clause-type/imperative", "namespace": "built-in"},
            {"id": "clause-type/interrogative", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "clusivity", "namespace": "built-in"},
          "definition": "Whether a speaker-containing group includes the addressee.",
          "label": null,
          "evidence": [
            {"id": "clusivity/exclusive", "namespace": "built-in"},
            {"id": "clusivity/inclusive", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "definiteness", "namespace": "built-in"},
          "definition": "How an expression presents the identifiability of its referent.",
          "label": null,
          "evidence": [
            {"id": "definiteness/definite", "namespace": "built-in"},
            {"id": "definiteness/indefinite", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "degree", "namespace": "built-in"},
          "definition": "Grammatical distinctions in how a property is evaluated relative to a standard or scale.",
          "label": null,
          "evidence": [
            {"id": "degree/absolute-superlative", "namespace": "built-in"},
            {"id": "degree/comparative", "namespace": "built-in"},
            {"id": "degree/equative", "namespace": "built-in"},
            {"id": "degree/positive", "namespace": "built-in"},
            {"id": "degree/superlative", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "deictic-anchor", "namespace": "built-in"},
          "definition": "Whose position defines the point of reference for a demonstrative.",
          "label": null,
          "evidence": [
            {"id": "deictic-anchor/addressee", "namespace": "built-in"},
            {"id": "deictic-anchor/both", "namespace": "built-in"},
            {"id": "deictic-anchor/speaker", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "deictic-distance", "namespace": "built-in"},
          "definition": "Distance of the referent from the selected point of reference.",
          "label": null,
          "evidence": [
            {"id": "deictic-distance/distal", "namespace": "built-in"},
            {"id": "deictic-distance/medial", "namespace": "built-in"},
            {"id": "deictic-distance/proximal", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "deictic-elevation", "namespace": "built-in"},
          "definition": "Height of the referent relative to the selected point of reference.",
          "label": null,
          "evidence": [
            {"id": "deictic-elevation/higher", "namespace": "built-in"},
            {"id": "deictic-elevation/level", "namespace": "built-in"},
            {"id": "deictic-elevation/lower", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "direction", "namespace": "built-in"},
          "definition": "Verbal marking of the actor and undergoer's relative positions in a local hierarchy.",
          "label": null,
          "evidence": [
            {"id": "direction/direct", "namespace": "built-in"},
            {"id": "direction/inverse", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "evidentiality", "namespace": "built-in"},
          "definition": "Grammatical marking of how information was acquired.",
          "label": null,
          "evidence": [
            {"id": "evidentiality/auditory", "namespace": "built-in"},
            {"id": "evidentiality/direct", "namespace": "built-in"},
            {"id": "evidentiality/indirect", "namespace": "built-in"},
            {"id": "evidentiality/inferential", "namespace": "built-in"},
            {"id": "evidentiality/nonvisual-sensory", "namespace": "built-in"},
            {"id": "evidentiality/reportative", "namespace": "built-in"},
            {"id": "evidentiality/visual", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "gender", "namespace": "built-in"},
          "definition": "Agreement-based noun classification, including systems with numbered noun classes.",
          "label": null,
          "evidence": [
            {"id": "gender/common", "namespace": "built-in"},
            {"id": "gender/feminine", "namespace": "built-in"},
            {"id": "gender/masculine", "namespace": "built-in"},
            {"id": "gender/neuter", "namespace": "built-in"},
            {"id": "gender/agreement", "namespace": "built-in"},
            {"id": "gender/numbered-classes", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "group-composition", "namespace": "built-in"},
          "definition": "How a construction forms a group in relation to a named referent.",
          "label": null,
          "evidence": [
            {"id": "group-composition/additive", "namespace": "built-in"},
            {"id": "group-composition/associative", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "honorific-marking", "namespace": "built-in"},
          "definition": "Grammatical marking of respect or familiarity in relation to a participant.",
          "label": null,
          "evidence": [
            {"id": "honorific-marking/elevating", "namespace": "built-in"},
            {"id": "honorific-marking/formal", "namespace": "built-in"},
            {"id": "honorific-marking/humble", "namespace": "built-in"},
            {"id": "honorific-marking/informal", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "logophoricity", "namespace": "built-in"},
          "definition": "Pronominal marking associated with the perspective of a reported speaker or thinker.",
          "label": null,
          "evidence": [
            {"id": "logophoricity/logophoric", "namespace": "built-in"},
            {"id": "logophoricity/plain", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "mirativity", "namespace": "built-in"},
          "definition": "Grammatical marking of discovery or unexpected realization.",
          "label": null,
          "evidence": [{"id": "mirativity/mirative", "namespace": "built-in"}]
        },
        {
          "key": {"id": "mood", "namespace": "built-in"},
          "definition": "A grammatical contrast in how a proposition or directive is presented.",
          "label": null,
          "evidence": [
            {"id": "mood/conditional", "namespace": "built-in"},
            {"id": "mood/desiderative", "namespace": "built-in"},
            {"id": "mood/imperative", "namespace": "built-in"},
            {"id": "mood/indicative", "namespace": "built-in"},
            {"id": "mood/jussive", "namespace": "built-in"},
            {"id": "mood/necessitative", "namespace": "built-in"},
            {"id": "mood/optative", "namespace": "built-in"},
            {"id": "mood/potential", "namespace": "built-in"},
            {"id": "mood/purposive", "namespace": "built-in"},
            {"id": "mood/quotative", "namespace": "built-in"},
            {"id": "mood/subjunctive", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "nominal-state", "namespace": "built-in"},
          "definition": "The form of the head noun selected by a nominal construction.",
          "label": null,
          "evidence": [
            {"id": "nominal-state/absolute", "namespace": "built-in"},
            {"id": "nominal-state/construct", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "number", "namespace": "built-in"},
          "definition": "Grammatical distinctions in quantity.",
          "label": null,
          "evidence": [
            {"id": "number/augmented", "namespace": "built-in"},
            {"id": "number/count-plural", "namespace": "built-in"},
            {"id": "number/dual", "namespace": "built-in"},
            {"id": "number/general", "namespace": "built-in"},
            {"id": "number/greater-paucal", "namespace": "built-in"},
            {"id": "number/greater-plural", "namespace": "built-in"},
            {"id": "number/minimal", "namespace": "built-in"},
            {"id": "number/paucal", "namespace": "built-in"},
            {"id": "number/plural", "namespace": "built-in"},
            {"id": "number/singular", "namespace": "built-in"},
            {"id": "number/trial", "namespace": "built-in"},
            {"id": "number/unit-augmented", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "obviation", "namespace": "built-in"},
          "definition": "Distinctions in local prominence among third persons in a discourse or construction.",
          "label": null,
          "evidence": [
            {"id": "obviation/obviative", "namespace": "built-in"},
            {"id": "obviation/proximate", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "person", "namespace": "built-in"},
          "definition": "Grammatical relation to the speech participants.",
          "label": null,
          "evidence": [
            {"id": "person/first", "namespace": "built-in"},
            {"id": "person/second", "namespace": "built-in"},
            {"id": "person/third", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "polarity", "namespace": "built-in"},
          "definition": "Grammatical marking of affirmation or negation.",
          "label": null,
          "evidence": [
            {"id": "polarity/negative", "namespace": "built-in"},
            {"id": "polarity/positive", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "reality-status", "namespace": "built-in"},
          "definition": "Grammatical marking of whether a situation is presented as realized, according to the local distribution.",
          "label": null,
          "evidence": [
            {"id": "reality-status/irrealis", "namespace": "built-in"},
            {"id": "reality-status/realis", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "relative-time", "namespace": "built-in"},
          "definition": "The temporal relation between specified events in a clause linkage construction.",
          "label": null,
          "evidence": [
            {"id": "relative-time/sequential", "namespace": "built-in"},
            {"id": "relative-time/simultaneous", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "specificity", "namespace": "built-in"},
          "definition": "Whether a form singles out a particular referent.",
          "label": null,
          "evidence": [
            {"id": "specificity/nonspecific", "namespace": "built-in"},
            {"id": "specificity/specific", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "switch-reference", "namespace": "built-in"},
          "definition": "Marking of reference continuity across linked clauses, as defined in the local analysis.",
          "label": null,
          "evidence": [
            {"id": "switch-reference/different-subject", "namespace": "built-in"},
            {"id": "switch-reference/same-subject", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "tense", "namespace": "built-in"},
          "definition": "Grammatical location in time relative to an anchor, often the moment of speech.",
          "label": null,
          "evidence": [
            {"id": "tense/future", "namespace": "built-in"},
            {"id": "tense/nonfuture", "namespace": "built-in"},
            {"id": "tense/nonpast", "namespace": "built-in"},
            {"id": "tense/past", "namespace": "built-in"},
            {"id": "tense/pluperfect", "namespace": "built-in"},
            {"id": "tense/present", "namespace": "built-in"},
            {"id": "tense/recent-past", "namespace": "built-in"},
            {"id": "tense/remote-past", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "transitivity", "namespace": "built-in"},
          "definition": "The grammatical argument pattern of a selected predicate use.",
          "label": null,
          "evidence": [
            {"id": "transitivity/intransitive", "namespace": "built-in"},
            {"id": "transitivity/transitive", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "valency-change", "namespace": "built-in"},
          "definition": "Grammatical changes to the argument pattern relative to a base predicate.",
          "label": null,
          "evidence": [
            {"id": "valency-change/applicative", "namespace": "built-in"},
            {"id": "valency-change/causative", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "verb-form", "namespace": "built-in"},
          "definition": "The grammatical form of a verb in a construction.",
          "label": null,
          "evidence": [
            {"id": "verb-form/converb", "namespace": "built-in"},
            {"id": "verb-form/finite", "namespace": "built-in"},
            {"id": "verb-form/gerundive", "namespace": "built-in"},
            {"id": "verb-form/infinitive", "namespace": "built-in"},
            {"id": "verb-form/participle", "namespace": "built-in"},
            {"id": "verb-form/supine", "namespace": "built-in"},
            {"id": "verb-form/verbal-noun", "namespace": "built-in"}
          ]
        },
        {
          "key": {"id": "voice", "namespace": "built-in"},
          "definition": "How a predicate's participants are expressed as grammatical arguments.",
          "label": null,
          "evidence": [
            {"id": "voice/active", "namespace": "built-in"},
            {"id": "voice/antipassive", "namespace": "built-in"},
            {"id": "voice/middle", "namespace": "built-in"},
            {"id": "voice/passive", "namespace": "built-in"},
            {"id": "voice/reciprocal", "namespace": "built-in"},
            {"id": "voice/reflexive", "namespace": "built-in"}
          ]
        }
      ],
      "values": [
        {
          "key": {"category": {"id": "adjective-inflection", "namespace": "built-in"}, "id": "strong", "namespace": "built-in"},
          "definition": "A form series selected in certain adjective contexts, such as a nominal without an article.",
          "label": null,
          "evidence": [{"id": "adjective-inflection/strong", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "adjective-inflection", "namespace": "built-in"}, "id": "weak", "namespace": "built-in"},
          "definition": "A form series selected in certain adjective contexts, such as a nominal with an inflected article.",
          "label": null,
          "evidence": [{"id": "adjective-inflection/weak", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "anaphor-type", "namespace": "built-in"}, "id": "reciprocal", "namespace": "built-in"},
          "definition": "A pronominal form expressing a mutual relation among participants.",
          "label": null,
          "evidence": [{"id": "anaphor-type/reciprocal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "anaphor-type", "namespace": "built-in"}, "id": "reflexive", "namespace": "built-in"},
          "definition": "A pronominal form relating a participant to itself.",
          "label": null,
          "evidence": [{"id": "anaphor-type/reflexive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "animacy", "namespace": "built-in"}, "id": "animate", "namespace": "built-in"},
          "definition": "The class typically including living beings.",
          "label": null,
          "evidence": [{"id": "animacy/animate", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "animacy", "namespace": "built-in"}, "id": "human", "namespace": "built-in"},
          "definition": "The class prototypically reserved for humans where they receive distinct marking.",
          "label": null,
          "evidence": [{"id": "animacy/human", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "animacy", "namespace": "built-in"}, "id": "inanimate", "namespace": "built-in"},
          "definition": "The contrasting class typically including objects.",
          "label": null,
          "evidence": [{"id": "animacy/inanimate", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "animacy", "namespace": "built-in"}, "id": "nonhuman", "namespace": "built-in"},
          "definition": "In a binary human contrast this can include objects. In the three-way Polish analysis it covers other animates.",
          "label": null,
          "evidence": [{"id": "animacy/nonhuman", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "aspect", "namespace": "built-in"}, "id": "habitual", "namespace": "built-in"},
          "definition": "Presents a situation as characteristic or customary.",
          "label": null,
          "evidence": [{"id": "aspect/habitual", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "aspect", "namespace": "built-in"}, "id": "imperfective", "namespace": "built-in"},
          "definition": "Allows an internal view of a situation, including ongoing or habitual situations.",
          "label": null,
          "evidence": [{"id": "aspect/imperfective", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "aspect", "namespace": "built-in"}, "id": "iterative", "namespace": "built-in"},
          "definition": "Marks repetitions within an activity.",
          "label": null,
          "evidence": [{"id": "aspect/iterative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "aspect", "namespace": "built-in"}, "id": "perfect", "namespace": "built-in"},
          "definition": "Links a prior situation to its relevance at a reference time.",
          "label": null,
          "evidence": [{"id": "aspect/perfect", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "aspect", "namespace": "built-in"}, "id": "perfective", "namespace": "built-in"},
          "definition": "Presents the situation as a whole.",
          "label": null,
          "evidence": [{"id": "aspect/perfective", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "aspect", "namespace": "built-in"}, "id": "progressive", "namespace": "built-in"},
          "definition": "Presents an event in progress.",
          "label": null,
          "evidence": [{"id": "aspect/progressive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "aspect", "namespace": "built-in"}, "id": "prospective", "namespace": "built-in"},
          "definition": "Presents an expected event relative to an earlier viewpoint. One analysis of Basque -ko.",
          "label": null,
          "evidence": [{"id": "aspect/prospective", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "abessive", "namespace": "built-in"},
          "definition": "Absence.",
          "label": null,
          "evidence": [{"id": "case/abessive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "ablative", "namespace": "built-in"},
          "definition": "Marks motion away from a source.",
          "label": null,
          "evidence": [{"id": "case/ablative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "absolutive", "namespace": "built-in"},
          "definition": "Groups the intransitive subject with the transitive object in an ergative–absolutive pattern.",
          "label": null,
          "evidence": [{"id": "case/absolutive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "accusative", "namespace": "built-in"},
          "definition": "Marks the transitive object in a nominative–accusative pattern.",
          "label": null,
          "evidence": [{"id": "case/accusative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "adessive", "namespace": "built-in"},
          "definition": "At or near something. Finnish also permits surfaces.",
          "label": null,
          "evidence": [{"id": "case/adessive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "allative", "namespace": "built-in"},
          "definition": "Marks motion toward a goal.",
          "label": null,
          "evidence": [{"id": "case/allative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "benefactive", "namespace": "built-in"},
          "definition": "Marks a beneficiary.",
          "label": null,
          "evidence": [{"id": "case/benefactive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "causal-final", "namespace": "built-in"},
          "definition": "Cause or purpose.",
          "label": null,
          "evidence": [{"id": "case/causal-final", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "comitative", "namespace": "built-in"},
          "definition": "Marks an accompanying participant.",
          "label": null,
          "evidence": [{"id": "case/comitative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "comparative", "namespace": "built-in"},
          "definition": "Marks the standard of comparison.",
          "label": null,
          "evidence": [{"id": "case/comparative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "considerative", "namespace": "built-in"},
          "definition": "Item exchanged.",
          "label": null,
          "evidence": [{"id": "case/considerative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "dative", "namespace": "built-in"},
          "definition": "Commonly marks a recipient.",
          "label": null,
          "evidence": [{"id": "case/dative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "delative", "namespace": "built-in"},
          "definition": "Off a surface.",
          "label": null,
          "evidence": [{"id": "case/delative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "distributive", "namespace": "built-in"},
          "definition": "Distribution over members or intervals.",
          "label": null,
          "evidence": [{"id": "case/distributive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "elative", "namespace": "built-in"},
          "definition": "Motion from inside.",
          "label": null,
          "evidence": [{"id": "case/elative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "equative", "namespace": "built-in"},
          "definition": "Marks the standard of likeness.",
          "label": null,
          "evidence": [{"id": "case/equative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "ergative", "namespace": "built-in"},
          "definition": "Marks the transitive subject in an ergative–absolutive pattern.",
          "label": null,
          "evidence": [{"id": "case/ergative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "essive", "namespace": "built-in"},
          "definition": "Temporary role or state.",
          "label": null,
          "evidence": [{"id": "case/essive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "genitive", "namespace": "built-in"},
          "definition": "Marks a nominal dependent such as a possessor.",
          "label": null,
          "evidence": [{"id": "case/genitive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "illative", "namespace": "built-in"},
          "definition": "Motion into an interior.",
          "label": null,
          "evidence": [{"id": "case/illative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "inessive", "namespace": "built-in"},
          "definition": "Interior location.",
          "label": null,
          "evidence": [{"id": "case/inessive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "instrumental", "namespace": "built-in"},
          "definition": "Marks the means used.",
          "label": null,
          "evidence": [{"id": "case/instrumental", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "lative", "namespace": "built-in"},
          "definition": "Marks direction toward a target.",
          "label": null,
          "evidence": [{"id": "case/lative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "locative", "namespace": "built-in"},
          "definition": "Marks location.",
          "label": null,
          "evidence": [{"id": "case/locative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "nominative", "namespace": "built-in"},
          "definition": "Typically marks subjects in a nominative–accusative pattern.",
          "label": null,
          "evidence": [{"id": "case/nominative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "partitive", "namespace": "built-in"},
          "definition": "Unbounded quantity or a Finnish nominal after a numeral.",
          "label": null,
          "evidence": [{"id": "case/partitive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "perlative", "namespace": "built-in"},
          "definition": "Path followed.",
          "label": null,
          "evidence": [{"id": "case/perlative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "subelative", "namespace": "built-in"},
          "definition": "From beneath a reference object in Lezgian.",
          "label": null,
          "evidence": [{"id": "case/subelative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "subessive", "namespace": "built-in"},
          "definition": "Below a reference object in Lezgian.",
          "label": null,
          "evidence": [{"id": "case/subessive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "sublative", "namespace": "built-in"},
          "definition": "Toward a lower location in Northeast Caucasian terminology.",
          "label": null,
          "evidence": [{"id": "case/sublative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "superessive", "namespace": "built-in"},
          "definition": "On a surface.",
          "label": null,
          "evidence": [{"id": "case/superessive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "superlative", "namespace": "built-in"},
          "definition": "Marks motion onto a surface.",
          "label": null,
          "evidence": [{"id": "case/superlative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "temporal", "namespace": "built-in"},
          "definition": "Event time.",
          "label": null,
          "evidence": [{"id": "case/temporal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "terminative", "namespace": "built-in"},
          "definition": "Spatial or temporal limit.",
          "label": null,
          "evidence": [{"id": "case/terminative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "translative", "namespace": "built-in"},
          "definition": "Result of a change.",
          "label": null,
          "evidence": [{"id": "case/translative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "case", "namespace": "built-in"}, "id": "vocative", "namespace": "built-in"},
          "definition": "Marks direct address.",
          "label": null,
          "evidence": [{"id": "case/vocative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "clause-type", "namespace": "built-in"}, "id": "declarative", "namespace": "built-in"},
          "definition": "The construction typically used for assertions, including English subject-before-verb clauses.",
          "label": null,
          "evidence": [{"id": "clause-type/declarative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "clause-type", "namespace": "built-in"}, "id": "exclamative", "namespace": "built-in"},
          "definition": "A construction such as the English exclamative with initial what and a noun phrase.",
          "label": null,
          "evidence": [{"id": "clause-type/exclamative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "clause-type", "namespace": "built-in"}, "id": "imperative", "namespace": "built-in"},
          "definition": "A directive clause pattern.",
          "label": null,
          "evidence": [{"id": "clause-type/imperative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "clause-type", "namespace": "built-in"}, "id": "interrogative", "namespace": "built-in"},
          "definition": "A construction associated with questions. Maybrat can mark a polar question with a final particle.",
          "label": null,
          "evidence": [{"id": "clause-type/interrogative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "clusivity", "namespace": "built-in"}, "id": "exclusive", "namespace": "built-in"},
          "definition": "Excludes the addressee from the speaker-containing group.",
          "label": null,
          "evidence": [{"id": "clusivity/exclusive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "clusivity", "namespace": "built-in"}, "id": "inclusive", "namespace": "built-in"},
          "definition": "Includes the addressee in the speaker-containing group.",
          "label": null,
          "evidence": [{"id": "clusivity/inclusive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "definiteness", "namespace": "built-in"}, "id": "definite", "namespace": "built-in"},
          "definition": "Presents a referent as identifiable in context.",
          "label": null,
          "evidence": [{"id": "definiteness/definite", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "definiteness", "namespace": "built-in"}, "id": "indefinite", "namespace": "built-in"},
          "definition": "Presents or introduces a referent without requiring that identification.",
          "label": null,
          "evidence": [{"id": "definiteness/indefinite", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "degree", "namespace": "built-in"}, "id": "absolute-superlative", "namespace": "built-in"},
          "definition": "Very high intensity without a stated comparison set.",
          "label": null,
          "evidence": [{"id": "degree/absolute-superlative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "degree", "namespace": "built-in"}, "id": "comparative", "namespace": "built-in"},
          "definition": "Marks that the degree differs from that of a comparison standard.",
          "label": null,
          "evidence": [{"id": "degree/comparative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "degree", "namespace": "built-in"}, "id": "equative", "namespace": "built-in"},
          "definition": "The property matches a standard.",
          "label": null,
          "evidence": [{"id": "degree/equative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "degree", "namespace": "built-in"}, "id": "positive", "namespace": "built-in"},
          "definition": "Base degree expressing the property.",
          "label": null,
          "evidence": [{"id": "degree/positive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "degree", "namespace": "built-in"}, "id": "superlative", "namespace": "built-in"},
          "definition": "The property reaches an extreme in a comparison set.",
          "label": null,
          "evidence": [{"id": "degree/superlative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-anchor", "namespace": "built-in"}, "id": "addressee", "namespace": "built-in"},
          "definition": "Distance relative to the listener.",
          "label": null,
          "evidence": [{"id": "deictic-anchor/addressee", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-anchor", "namespace": "built-in"}, "id": "both", "namespace": "built-in"},
          "definition": "Distance relative to both participants.",
          "label": null,
          "evidence": [{"id": "deictic-anchor/both", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-anchor", "namespace": "built-in"}, "id": "speaker", "namespace": "built-in"},
          "definition": "Distance relative to the speaker.",
          "label": null,
          "evidence": [{"id": "deictic-anchor/speaker", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-distance", "namespace": "built-in"}, "id": "distal", "namespace": "built-in"},
          "definition": "Distant from the reference point.",
          "label": null,
          "evidence": [{"id": "deictic-distance/distal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-distance", "namespace": "built-in"}, "id": "medial", "namespace": "built-in"},
          "definition": "At intermediate distance.",
          "label": null,
          "evidence": [{"id": "deictic-distance/medial", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-distance", "namespace": "built-in"}, "id": "proximal", "namespace": "built-in"},
          "definition": "Near the reference point.",
          "label": null,
          "evidence": [{"id": "deictic-distance/proximal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-elevation", "namespace": "built-in"}, "id": "higher", "namespace": "built-in"},
          "definition": "Above the reference point in the Andi demonstrative system.",
          "label": null,
          "evidence": [{"id": "deictic-elevation/higher", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-elevation", "namespace": "built-in"}, "id": "level", "namespace": "built-in"},
          "definition": "At the same height as the reference point.",
          "label": null,
          "evidence": [{"id": "deictic-elevation/level", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "deictic-elevation", "namespace": "built-in"}, "id": "lower", "namespace": "built-in"},
          "definition": "Below the reference point in Andi.",
          "label": null,
          "evidence": [{"id": "deictic-elevation/lower", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "direction", "namespace": "built-in"}, "id": "direct", "namespace": "built-in"},
          "definition": "The actor outranks the undergoer in the selected hierarchy.",
          "label": null,
          "evidence": [{"id": "direction/direct", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "direction", "namespace": "built-in"}, "id": "inverse", "namespace": "built-in"},
          "definition": "The undergoer outranks the actor in the selected hierarchy.",
          "label": null,
          "evidence": [{"id": "direction/inverse", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "evidentiality", "namespace": "built-in"}, "id": "auditory", "namespace": "built-in"},
          "definition": "Information obtained by hearing.",
          "label": null,
          "evidence": [{"id": "evidentiality/auditory", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "evidentiality", "namespace": "built-in"}, "id": "direct", "namespace": "built-in"},
          "definition": "Marks sensory access without specifying a sense.",
          "label": null,
          "evidence": [{"id": "evidentiality/direct", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "evidentiality", "namespace": "built-in"}, "id": "indirect", "namespace": "built-in"},
          "definition": "Indirect access without specifying report or inference.",
          "label": null,
          "evidence": [{"id": "evidentiality/indirect", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "evidentiality", "namespace": "built-in"}, "id": "inferential", "namespace": "built-in"},
          "definition": "Conclusion drawn from evidence.",
          "label": null,
          "evidence": [{"id": "evidentiality/inferential", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "evidentiality", "namespace": "built-in"}, "id": "nonvisual-sensory", "namespace": "built-in"},
          "definition": "Marks sensory access other than sight.",
          "label": null,
          "evidence": [{"id": "evidentiality/nonvisual-sensory", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "evidentiality", "namespace": "built-in"}, "id": "reportative", "namespace": "built-in"},
          "definition": "Information attributed to another source.",
          "label": null,
          "evidence": [{"id": "evidentiality/reportative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "evidentiality", "namespace": "built-in"}, "id": "visual", "namespace": "built-in"},
          "definition": "Information obtained by sight.",
          "label": null,
          "evidence": [{"id": "evidentiality/visual", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "gender", "namespace": "built-in"}, "id": "common", "namespace": "built-in"},
          "definition": "Groups nouns in contrast with neuter in a common–neuter system.",
          "label": null,
          "evidence": [{"id": "gender/common", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "gender", "namespace": "built-in"}, "id": "feminine", "namespace": "built-in"},
          "definition": "A noun class conventionally associated with female referents. It can include inanimate nouns.",
          "label": null,
          "evidence": [{"id": "gender/feminine", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "gender", "namespace": "built-in"}, "id": "masculine", "namespace": "built-in"},
          "definition": "A noun class conventionally associated with male referents. It can include inanimate nouns.",
          "label": null,
          "evidence": [{"id": "gender/masculine", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "gender", "namespace": "built-in"}, "id": "neuter", "namespace": "built-in"},
          "definition": "A noun class outside the masculine–feminine opposition.",
          "label": null,
          "evidence": [{"id": "gender/neuter", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "group-composition", "namespace": "built-in"}, "id": "additive", "namespace": "built-in"},
          "definition": "Members satisfy the same nominal description.",
          "label": null,
          "evidence": [{"id": "group-composition/additive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "group-composition", "namespace": "built-in"}, "id": "associative", "namespace": "built-in"},
          "definition": "A focal referent and associates.",
          "label": null,
          "evidence": [{"id": "group-composition/associative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "honorific-marking", "namespace": "built-in"}, "id": "elevating", "namespace": "built-in"},
          "definition": "Honors the person referred to.",
          "label": null,
          "evidence": [{"id": "honorific-marking/elevating", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "honorific-marking", "namespace": "built-in"}, "id": "formal", "namespace": "built-in"},
          "definition": "Marks polite address or listener-directed speech.",
          "label": null,
          "evidence": [{"id": "honorific-marking/formal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "honorific-marking", "namespace": "built-in"}, "id": "humble", "namespace": "built-in"},
          "definition": "Presents the speaker or an affiliated person humbly relative to another.",
          "label": null,
          "evidence": [{"id": "honorific-marking/humble", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "honorific-marking", "namespace": "built-in"}, "id": "informal", "namespace": "built-in"},
          "definition": "Marks familiar address where the grammar distinguishes it.",
          "label": null,
          "evidence": [{"id": "honorific-marking/informal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "logophoricity", "namespace": "built-in"}, "id": "logophoric", "namespace": "built-in"},
          "definition": "A dedicated report form referring to the attitude holder.",
          "label": null,
          "evidence": [{"id": "logophoricity/logophoric", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "logophoricity", "namespace": "built-in"}, "id": "plain", "namespace": "built-in"},
          "definition": "An ordinary pronoun in a system with a dedicated logophor.",
          "label": null,
          "evidence": [{"id": "logophoricity/plain", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mirativity", "namespace": "built-in"}, "id": "mirative", "namespace": "built-in"},
          "definition": "Marks an unexpected realization. In Magar the affected perspective can belong to a story character.",
          "label": null,
          "evidence": [{"id": "mirativity/mirative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "conditional", "namespace": "built-in"},
          "definition": "A verb form used for contingent or hypothetical outcomes.",
          "label": null,
          "evidence": [{"id": "mood/conditional", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "desiderative", "namespace": "built-in"},
          "definition": "Presents the subject’s desire to act.",
          "label": null,
          "evidence": [{"id": "mood/desiderative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "imperative", "namespace": "built-in"},
          "definition": "A verb form used in directives.",
          "label": null,
          "evidence": [{"id": "mood/imperative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "indicative", "namespace": "built-in"},
          "definition": "An ordinary verb form in many assertions.",
          "label": null,
          "evidence": [{"id": "mood/indicative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "jussive", "namespace": "built-in"},
          "definition": "A form licensed in directives or other governed contexts.",
          "label": null,
          "evidence": [{"id": "mood/jussive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "necessitative", "namespace": "built-in"},
          "definition": "Marks necessity or obligation.",
          "label": null,
          "evidence": [{"id": "mood/necessitative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "optative", "namespace": "built-in"},
          "definition": "Expresses a wish or proposal, including Turkish gidelim in a suggestion.",
          "label": null,
          "evidence": [{"id": "mood/optative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "potential", "namespace": "built-in"},
          "definition": "Presents ability or possibility.",
          "label": null,
          "evidence": [{"id": "mood/potential", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "purposive", "namespace": "built-in"},
          "definition": "Presents the event as a goal.",
          "label": null,
          "evidence": [{"id": "mood/purposive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "quotative", "namespace": "built-in"},
          "definition": "A mood marking reported content.",
          "label": null,
          "evidence": [{"id": "mood/quotative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "mood", "namespace": "built-in"}, "id": "subjunctive", "namespace": "built-in"},
          "definition": "A verb form licensed in contexts such as wishes or dependent clauses.",
          "label": null,
          "evidence": [{"id": "mood/subjunctive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "nominal-state", "namespace": "built-in"}, "id": "absolute", "namespace": "built-in"},
          "definition": "Independent noun form without a construct dependent.",
          "label": null,
          "evidence": [{"id": "nominal-state/absolute", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "nominal-state", "namespace": "built-in"}, "id": "construct", "namespace": "built-in"},
          "definition": "Head form requiring an immediately following dependent in the cited construction.",
          "label": null,
          "evidence": [{"id": "nominal-state/construct", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "augmented", "namespace": "built-in"},
          "definition": "A group larger than the minimum. Hdi permits one or more extra participants. A separate unit-augmented contrast can narrow this range.",
          "label": null,
          "evidence": [{"id": "number/augmented", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "count-plural", "namespace": "built-in"},
          "definition": "A distinct plural form licensed by a numeral. Bulgarian tri stola uses a different form from ordinary stolove.",
          "label": null,
          "evidence": [{"id": "number/count-plural", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "dual", "namespace": "built-in"},
          "definition": "Distinguishes exactly two referents.",
          "label": null,
          "evidence": [{"id": "number/dual", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "general", "namespace": "built-in"},
          "definition": "A specified number-neutral value. Uncertainty about number is a separate evidence state.",
          "label": null,
          "evidence": [{"id": "number/general", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "greater-paucal", "namespace": "built-in"},
          "definition": "An intermediate group larger than a paucal in the Sursurunga analysis. The boundary is locally defined.",
          "label": null,
          "evidence": [{"id": "number/greater-paucal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "greater-plural", "namespace": "built-in"},
          "definition": "A distinct form for large or exhaustive groups. Fula geseeli denotes many fields.",
          "label": null,
          "evidence": [{"id": "number/greater-plural", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "minimal", "namespace": "built-in"},
          "definition": "The smallest participant set allowed by the person distinction.",
          "label": null,
          "evidence": [{"id": "number/minimal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "paucal", "namespace": "built-in"},
          "definition": "Distinguishes a relatively small group. The boundaries are locally defined.",
          "label": null,
          "evidence": [{"id": "number/paucal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "plural", "namespace": "built-in"},
          "definition": "The general multiple category, with its range defined locally.",
          "label": null,
          "evidence": [{"id": "number/plural", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "singular", "namespace": "built-in"},
          "definition": "Typically denotes one referent.",
          "label": null,
          "evidence": [{"id": "number/singular", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "trial", "namespace": "built-in"},
          "definition": "Distinguishes exactly three referents.",
          "label": null,
          "evidence": [{"id": "number/trial", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "number", "namespace": "built-in"}, "id": "unit-augmented", "namespace": "built-in"},
          "definition": "One participant beyond the minimum for that person form.",
          "label": null,
          "evidence": [{"id": "number/unit-augmented", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "obviation", "namespace": "built-in"}, "id": "obviative", "namespace": "built-in"},
          "definition": "A secondary third person.",
          "label": null,
          "evidence": [{"id": "obviation/obviative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "obviation", "namespace": "built-in"}, "id": "proximate", "namespace": "built-in"},
          "definition": "The locally primary third person.",
          "label": null,
          "evidence": [{"id": "obviation/proximate", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "person", "namespace": "built-in"}, "id": "first", "namespace": "built-in"},
          "definition": "Includes the speaker.",
          "label": null,
          "evidence": [{"id": "person/first", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "person", "namespace": "built-in"}, "id": "second", "namespace": "built-in"},
          "definition": "Addresses the listener or listeners.",
          "label": null,
          "evidence": [{"id": "person/second", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "person", "namespace": "built-in"}, "id": "third", "namespace": "built-in"},
          "definition": "Typically refers to participants other than the speaker and addressee.",
          "label": null,
          "evidence": [{"id": "person/third", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "polarity", "namespace": "built-in"}, "id": "negative", "namespace": "built-in"},
          "definition": "Marks grammatical negation.",
          "label": null,
          "evidence": [{"id": "polarity/negative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "polarity", "namespace": "built-in"}, "id": "positive", "namespace": "built-in"},
          "definition": "The affirmative member of a grammatical contrast.",
          "label": null,
          "evidence": [{"id": "polarity/positive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "reality-status", "namespace": "built-in"}, "id": "irrealis", "namespace": "built-in"},
          "definition": "Presents a situation as unrealized in the local distribution.",
          "label": null,
          "evidence": [{"id": "reality-status/irrealis", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "reality-status", "namespace": "built-in"}, "id": "realis", "namespace": "built-in"},
          "definition": "Marks the situation as realized under the local distribution.",
          "label": null,
          "evidence": [{"id": "reality-status/realis", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "relative-time", "namespace": "built-in"}, "id": "sequential", "namespace": "built-in"},
          "definition": "A medial verb marks its event as preceding the next event in a clause chain.",
          "label": null,
          "evidence": [{"id": "relative-time/sequential", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "relative-time", "namespace": "built-in"}, "id": "simultaneous", "namespace": "built-in"},
          "definition": "Marks temporal overlap between the linked events.",
          "label": null,
          "evidence": [{"id": "relative-time/simultaneous", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "specificity", "namespace": "built-in"}, "id": "nonspecific", "namespace": "built-in"},
          "definition": "No particular referent is intended.",
          "label": null,
          "evidence": [{"id": "specificity/nonspecific", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "specificity", "namespace": "built-in"}, "id": "specific", "namespace": "built-in"},
          "definition": "The speaker has a particular referent in mind.",
          "label": null,
          "evidence": [{"id": "specificity/specific", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "switch-reference", "namespace": "built-in"}, "id": "different-subject", "namespace": "built-in"},
          "definition": "Marks disjoint subject reference in that system.",
          "label": null,
          "evidence": [{"id": "switch-reference/different-subject", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "switch-reference", "namespace": "built-in"}, "id": "same-subject", "namespace": "built-in"},
          "definition": "Marks continuity of subject reference in a canonical system.",
          "label": null,
          "evidence": [{"id": "switch-reference/same-subject", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "future", "namespace": "built-in"},
          "definition": "Typically follows the temporal anchor.",
          "label": null,
          "evidence": [{"id": "tense/future", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "nonfuture", "namespace": "built-in"},
          "definition": "Groups present and past uses against future in systems such as Dyirbal.",
          "label": null,
          "evidence": [{"id": "tense/nonfuture", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "nonpast", "namespace": "built-in"},
          "definition": "Groups present and future uses against past.",
          "label": null,
          "evidence": [{"id": "tense/nonpast", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "past", "namespace": "built-in"},
          "definition": "Typically precedes the temporal anchor.",
          "label": null,
          "evidence": [{"id": "tense/past", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "pluperfect", "namespace": "built-in"},
          "definition": "A form locating an event before a past reference point.",
          "label": null,
          "evidence": [{"id": "tense/pluperfect", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "present", "namespace": "built-in"},
          "definition": "Typically overlaps the temporal anchor.",
          "label": null,
          "evidence": [{"id": "tense/present", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "recent-past", "namespace": "built-in"},
          "definition": "A closer past interval in a remoteness contrast. Its boundaries are locally defined.",
          "label": null,
          "evidence": [{"id": "tense/recent-past", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "tense", "namespace": "built-in"}, "id": "remote-past", "namespace": "built-in"},
          "definition": "A distant past interval. Its boundaries are locally defined.",
          "label": null,
          "evidence": [{"id": "tense/remote-past", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "transitivity", "namespace": "built-in"}, "id": "intransitive", "namespace": "built-in"},
          "definition": "A use without a direct object in its argument pattern.",
          "label": null,
          "evidence": [{"id": "transitivity/intransitive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "transitivity", "namespace": "built-in"}, "id": "transitive", "namespace": "built-in"},
          "definition": "A use licensing a direct object in the grammatical argument pattern.",
          "label": null,
          "evidence": [{"id": "transitivity/transitive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "valency-change", "namespace": "built-in"}, "id": "applicative", "namespace": "built-in"},
          "definition": "Introduces an object relative to the base argument pattern.",
          "label": null,
          "evidence": [{"id": "valency-change/applicative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "valency-change", "namespace": "built-in"}, "id": "causative", "namespace": "built-in"},
          "definition": "Adds a causing participant and relates the causing and caused events. Japanese ik-ase-ta illustrates a morphological causative.",
          "label": null,
          "evidence": [{"id": "valency-change/causative", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "verb-form", "namespace": "built-in"}, "id": "converb", "namespace": "built-in"},
          "definition": "A dependent verbal form typically used adverbially.",
          "label": null,
          "evidence": [{"id": "verb-form/converb", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "verb-form", "namespace": "built-in"}, "id": "finite", "namespace": "built-in"},
          "definition": "A form that can serve as the main verb of a clause and typically carries tense, mood or agreement.",
          "label": null,
          "evidence": [{"id": "verb-form/finite", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "verb-form", "namespace": "built-in"}, "id": "gerundive", "namespace": "built-in"},
          "definition": "Verbal adjective used, for example, in the Latin obligation construction with laudandus.",
          "label": null,
          "evidence": [{"id": "verb-form/gerundive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "verb-form", "namespace": "built-in"}, "id": "infinitive", "namespace": "built-in"},
          "definition": "A nonfinite form often used as a complement.",
          "label": null,
          "evidence": [{"id": "verb-form/infinitive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "verb-form", "namespace": "built-in"}, "id": "participle", "namespace": "built-in"},
          "definition": "A verbal form used in constructions such as modifiers and compound tenses.",
          "label": null,
          "evidence": [{"id": "verb-form/participle", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "verb-form", "namespace": "built-in"}, "id": "supine", "namespace": "built-in"},
          "definition": "A specialized nonfinite form whose distribution is defined locally.",
          "label": null,
          "evidence": [{"id": "verb-form/supine", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "verb-form", "namespace": "built-in"}, "id": "verbal-noun", "namespace": "built-in"},
          "definition": "A verbal form with nominal distribution. A derived noun can be a separate lexeme.",
          "label": null,
          "evidence": [{"id": "verb-form/verbal-noun", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "voice", "namespace": "built-in"}, "id": "active", "namespace": "built-in"},
          "definition": "Gives the baseline pattern of grammatical arguments.",
          "label": null,
          "evidence": [{"id": "voice/active", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "voice", "namespace": "built-in"}, "id": "antipassive", "namespace": "built-in"},
          "definition": "Demotes or suppresses the transitive patient-like object.",
          "label": null,
          "evidence": [{"id": "voice/antipassive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "voice", "namespace": "built-in"}, "id": "middle", "namespace": "built-in"},
          "definition": "Marks a construction with a centrally involved or affected subject, as defined locally.",
          "label": null,
          "evidence": [{"id": "voice/middle", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "voice", "namespace": "built-in"}, "id": "passive", "namespace": "built-in"},
          "definition": "Demotes or suppresses the corresponding active subject.",
          "label": null,
          "evidence": [{"id": "voice/passive", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "voice", "namespace": "built-in"}, "id": "reciprocal", "namespace": "built-in"},
          "definition": "Verbal marking gives participants mutual roles.",
          "label": null,
          "evidence": [{"id": "voice/reciprocal", "namespace": "built-in"}]
        },
        {
          "key": {"category": {"id": "voice", "namespace": "built-in"}, "id": "reflexive", "namespace": "built-in"},
          "definition": "Verbal marking associates the initiating and affected roles with the same participant. One reading of Imbabura Quechua -ri.",
          "label": null,
          "evidence": [{"id": "voice/reflexive", "namespace": "built-in"}]
        }
      ],
      "evidence": [
        {
          "key": {"id": "adjective-inflection/strong", "namespace": "built-in"},
          "source": "https://grammis.ids-mannheim.de/kontrastive-grammatik/3627",
          "language": "German",
          "locator": "IDS, Flexion der Adjektive",
          "claim": "The series used in German mit frischem Mut without an article."
        },
        {
          "key": {"id": "adjective-inflection/weak", "namespace": "built-in"},
          "source": "https://grammis.ids-mannheim.de/kontrastive-grammatik/3627",
          "language": "German",
          "locator": "IDS, Flexion der Adjektive",
          "claim": "The series used after the inflected article in German mit dem frischen Mut."
        },
        {
          "key": {"id": "anaphor-type/reciprocal", "namespace": "built-in"},
          "source": "https://wals.info/chapter/106",
          "language": "English",
          "locator": "WALS 106, §2.2",
          "claim": "Members of a group stand in a mutual relation in the selected use of each other."
        },
        {
          "key": {"id": "anaphor-type/reflexive", "namespace": "built-in"},
          "source": "https://wals.info/chapter/106",
          "language": "English",
          "locator": "WALS 106, §2.2",
          "claim": "A participant acts on itself in the selected use of themselves."
        },
        {
          "key": {"id": "animacy/animate", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Animacy.html",
          "language": "Czech",
          "locator": "UD Animacy Anim",
          "claim": "The class typically including living beings, as in Czech masculine inflection."
        },
        {
          "key": {"id": "animacy/human", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Animacy.html",
          "language": "Polish",
          "locator": "UD Animacy Hum",
          "claim": "The class prototypically reserved for humans where they receive distinct marking."
        },
        {
          "key": {"id": "animacy/inanimate", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Animacy.html",
          "language": "Czech and Polish",
          "locator": "UD Animacy Inan",
          "claim": "The contrasting class typically including objects, as in Czech and Polish."
        },
        {
          "key": {"id": "animacy/nonhuman", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Animacy.html",
          "language": "Polish",
          "locator": "UD Animacy Nhum",
          "claim": "In a binary human contrast this can include objects. In the three-way Polish analysis it covers other animates."
        },
        {
          "key": {"id": "aspect/habitual", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Aspect.html",
          "language": "Irish",
          "locator": "UD Aspect, Hab",
          "claim": "Presents a situation as characteristic or customary, as in Irish bíonn."
        },
        {
          "key": {"id": "aspect/imperfective", "namespace": "built-in"},
          "source": "https://wals.info/chapter/65",
          "language": "Rendille",
          "locator": "WALS 65, example 1",
          "claim": "Allows an internal view of a situation, including ongoing or habitual situations."
        },
        {
          "key": {"id": "aspect/iterative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Aspect.html",
          "language": "Hungarian",
          "locator": "UD Aspect, Iter",
          "claim": "Marks repetitions within an activity, as in Hungarian ütöget for repeated hitting. Can be derivational."
        },
        {
          "key": {"id": "aspect/perfect", "namespace": "built-in"},
          "source": "https://wals.info/chapter/68",
          "language": "English",
          "locator": "WALS 68 §1",
          "claim": "Links a prior situation to its relevance at a reference time, as in English has read. Distinct from perfective."
        },
        {
          "key": {"id": "aspect/perfective", "namespace": "built-in"},
          "source": "https://wals.info/chapter/65",
          "language": "Rendille",
          "locator": "WALS 65, example 1",
          "claim": "Presents the situation as a whole."
        },
        {
          "key": {"id": "aspect/progressive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Aspect.html",
          "language": "Turkish",
          "locator": "UD Aspect, Prog",
          "claim": "Presents an event in progress, as in Turkish gidiyor."
        },
        {
          "key": {"id": "aspect/prospective", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Aspect.html",
          "language": "Basque",
          "locator": "UD Aspect, Prosp",
          "claim": "Presents an expected event relative to an earlier viewpoint. One analysis of Basque -ko."
        },
        {
          "key": {"id": "case/abessive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Abe",
          "claim": "Absence, as in Finnish rahatta ‘without money’."
        },
        {
          "key": {"id": "case/ablative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "Case, Abl",
          "claim": "Marks motion away from a source."
        },
        {
          "key": {"id": "case/absolutive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Basque",
          "locator": "Case, Abs",
          "claim": "Groups the intransitive subject with the transitive object in an ergative–absolutive pattern."
        },
        {
          "key": {"id": "case/accusative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Czech",
          "locator": "Case, Acc",
          "claim": "Marks the transitive object in a nominative–accusative pattern."
        },
        {
          "key": {"id": "case/adessive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Ade",
          "claim": "At or near something. Finnish also permits surfaces."
        },
        {
          "key": {"id": "case/allative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Hungarian",
          "locator": "Case, All",
          "claim": "Marks motion toward a goal."
        },
        {
          "key": {"id": "case/benefactive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Basque",
          "locator": "UD Case Ben",
          "claim": "Beneficiary in the Basque example."
        },
        {
          "key": {"id": "case/causal-final", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Hungarian",
          "locator": "UD Case Cau",
          "claim": "Cause or purpose, as in Hungarian tejért."
        },
        {
          "key": {"id": "case/comitative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Estonian",
          "locator": "Case, Com",
          "claim": "Marks an accompanying participant."
        },
        {
          "key": {"id": "case/comparative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Marathi",
          "locator": "UD Case Cmp",
          "claim": "Standard of comparison in the Marathi analysis."
        },
        {
          "key": {"id": "case/considerative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Warlpiri",
          "locator": "UD Case Cns",
          "claim": "Item exchanged, such as food in Warlpiri miyiwanawana."
        },
        {
          "key": {"id": "case/dative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "German",
          "locator": "Case, Dat",
          "claim": "Commonly marks a recipient."
        },
        {
          "key": {"id": "case/delative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Hungarian",
          "locator": "UD Case Del",
          "claim": "Off a surface, as in Hungarian asztalról."
        },
        {
          "key": {"id": "case/distributive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Hungarian",
          "locator": "UD Case Dis",
          "claim": "Distribution over members or intervals, like Hungarian hetenként."
        },
        {
          "key": {"id": "case/elative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Ela",
          "claim": "Motion from inside, as in Finnish talosta."
        },
        {
          "key": {"id": "case/equative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Turkish",
          "locator": "UD Case Equ",
          "claim": "Standard of likeness in the Turkish analysis."
        },
        {
          "key": {"id": "case/ergative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Basque",
          "locator": "Case, Erg",
          "claim": "Marks the transitive subject in an ergative–absolutive pattern."
        },
        {
          "key": {"id": "case/essive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Ess",
          "claim": "Temporary role or state, as in Finnish lapsena."
        },
        {
          "key": {"id": "case/genitive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Czech",
          "locator": "Case, Gen",
          "claim": "Marks a nominal dependent such as a possessor."
        },
        {
          "key": {"id": "case/illative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Ill",
          "claim": "Motion into an interior, as in Finnish taloon."
        },
        {
          "key": {"id": "case/inessive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Ine",
          "claim": "Interior location, as in Finnish talossa."
        },
        {
          "key": {"id": "case/instrumental", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Czech",
          "locator": "Case, Ins",
          "claim": "Marks the means used."
        },
        {
          "key": {"id": "case/lative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Basque",
          "locator": "UD Case Lat",
          "claim": "Direction toward a target in the Basque analysis."
        },
        {
          "key": {"id": "case/locative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Czech",
          "locator": "Case, Loc",
          "claim": "Marks location."
        },
        {
          "key": {"id": "case/nominative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Czech",
          "locator": "Case, Nom",
          "claim": "Typically marks subjects in a nominative–accusative pattern."
        },
        {
          "key": {"id": "case/partitive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Par",
          "claim": "Unbounded quantity or a Finnish nominal after a numeral."
        },
        {
          "key": {"id": "case/perlative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Warlpiri",
          "locator": "UD Case Per",
          "claim": "Path followed, as in Warlpiri yurutuwana."
        },
        {
          "key": {"id": "case/subelative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Lezgian",
          "locator": "UD Case Sbe",
          "claim": "From beneath a reference object in Lezgian."
        },
        {
          "key": {"id": "case/subessive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Lezgian",
          "locator": "UD Case Sub",
          "claim": "Below a reference object in Lezgian."
        },
        {
          "key": {"id": "case/sublative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Northeast Caucasian descriptions",
          "locator": "UD Case Sbl",
          "claim": "Toward a lower location in Northeast Caucasian terminology."
        },
        {
          "key": {"id": "case/superessive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Hungarian",
          "locator": "UD Case Sup",
          "claim": "On a surface, as in Hungarian asztalon."
        },
        {
          "key": {"id": "case/superlative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Dargwa",
          "locator": "UD Case Spl",
          "claim": "Onto a surface in the Dargwa analysis."
        },
        {
          "key": {"id": "case/temporal", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Hungarian",
          "locator": "UD Case Tem",
          "claim": "Event time, as in Hungarian éjfélkor ‘at midnight’."
        },
        {
          "key": {"id": "case/terminative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Estonian",
          "locator": "UD Case Ter",
          "claim": "Spatial or temporal limit, as in Estonian jõeni."
        },
        {
          "key": {"id": "case/translative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Finnish",
          "locator": "UD Case Tra",
          "claim": "Result of a change, as in Finnish pitkäksi."
        },
        {
          "key": {"id": "case/vocative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Case.html",
          "language": "Czech",
          "locator": "Case, Voc",
          "claim": "Marks direct address."
        },
        {
          "key": {"id": "clause-type/declarative", "namespace": "built-in"},
          "source": "https://dictionary.cambridge.org/grammar/british-grammar/clause",
          "language": "English",
          "locator": "Cambridge, clause types",
          "claim": "The construction typically used for assertions, including English subject-before-verb clauses."
        },
        {
          "key": {"id": "clause-type/exclamative", "namespace": "built-in"},
          "source": "https://dictionary.cambridge.org/grammar/british-grammar/clause",
          "language": "English",
          "locator": "Cambridge, clause types",
          "claim": "A construction such as the English exclamative with initial what and a noun phrase."
        },
        {
          "key": {"id": "clause-type/imperative", "namespace": "built-in"},
          "source": "https://dictionary.cambridge.org/grammar/british-grammar/clause",
          "language": "English",
          "locator": "Cambridge, clause types",
          "claim": "A directive clause pattern, as in an English clause beginning with a base-form verb."
        },
        {
          "key": {"id": "clause-type/interrogative", "namespace": "built-in"},
          "source": "https://wals.info/chapter/116",
          "language": "Maybrat",
          "locator": "WALS 116, example 1",
          "claim": "A construction associated with questions. Maybrat can mark a polar question with a final particle."
        },
        {
          "key": {"id": "clusivity/exclusive", "namespace": "built-in"},
          "source": "https://wals.info/chapter/39",
          "language": "Lavukaleve",
          "locator": "Chapter 39, §1.5, example 4",
          "claim": "The exclusive pronoun distinguishes el in the dual and e in the plural."
        },
        {
          "key": {"id": "clusivity/inclusive", "namespace": "built-in"},
          "source": "https://wals.info/chapter/39",
          "language": "Lavukaleve",
          "locator": "Chapter 39, §1.5, example 4",
          "claim": "The inclusive pronoun distinguishes mel in the dual and me in the plural."
        },
        {
          "key": {"id": "definiteness/definite", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Definite.html",
          "language": "Arabic",
          "locator": "Definite, Def",
          "claim": "Presents a referent as identifiable in context."
        },
        {
          "key": {"id": "definiteness/indefinite", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Definite.html",
          "language": "Arabic",
          "locator": "Definite, Ind",
          "claim": "Presents or introduces a referent without requiring that identification."
        },
        {
          "key": {"id": "degree/absolute-superlative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Degree.html",
          "language": "Spanish",
          "locator": "UD Degree Abs",
          "claim": "Very high intensity without a stated comparison set, as in Spanish guapísimo."
        },
        {
          "key": {"id": "degree/comparative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Degree.html",
          "language": "English",
          "locator": "UD Degree Cmp",
          "claim": "The degree differs from that of a standard, as in younger."
        },
        {
          "key": {"id": "degree/equative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Degree.html",
          "language": "Estonian",
          "locator": "UD Degree Equ",
          "claim": "The property matches a standard, as in Estonian pikkune for matching height."
        },
        {
          "key": {"id": "degree/positive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Degree.html",
          "language": "English",
          "locator": "UD Degree Pos",
          "claim": "Base degree expressing the property, as in English young."
        },
        {
          "key": {"id": "degree/superlative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Degree.html",
          "language": "English",
          "locator": "UD Degree Sup",
          "claim": "The property reaches an extreme in a comparison set, as in youngest."
        },
        {
          "key": {"id": "deictic-anchor/addressee", "namespace": "built-in"},
          "source": "https://wals.info/chapter/41",
          "language": "Japanese",
          "locator": "Diessel, WALS 41, table 3",
          "claim": "Distance relative to the listener, as in the spatial use of Japanese sono."
        },
        {
          "key": {"id": "deictic-anchor/both", "namespace": "built-in"},
          "source": "https://wals.info/chapter/41",
          "language": "Japanese",
          "locator": "Diessel, WALS 41, table 3",
          "claim": "Distance relative to both participants, as in Japanese ano for something distant from both."
        },
        {
          "key": {"id": "deictic-anchor/speaker", "namespace": "built-in"},
          "source": "https://wals.info/chapter/41",
          "language": "Japanese",
          "locator": "Diessel, WALS 41, table 3",
          "claim": "Distance relative to the speaker, as in the spatial use of Japanese kono."
        },
        {
          "key": {"id": "deictic-distance/distal", "namespace": "built-in"},
          "source": "https://wals.info/chapter/41",
          "language": "Hunzib",
          "locator": "Diessel, WALS 41, table 2",
          "claim": "Distant from the reference point, as in Hunzib əg."
        },
        {
          "key": {"id": "deictic-distance/medial", "namespace": "built-in"},
          "source": "https://wals.info/chapter/41",
          "language": "Hunzib",
          "locator": "Diessel, WALS 41, table 2",
          "claim": "At intermediate distance, as in Hunzib bəl."
        },
        {
          "key": {"id": "deictic-distance/proximal", "namespace": "built-in"},
          "source": "https://wals.info/chapter/41",
          "language": "Hunzib",
          "locator": "Diessel, WALS 41, table 2",
          "claim": "Near the reference point, as in Hunzib bəd."
        },
        {
          "key": {"id": "deictic-elevation/higher", "namespace": "built-in"},
          "source": "https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full",
          "language": "Andi",
          "locator": "Forker, table 5",
          "claim": "Above the reference point in the Andi demonstrative system."
        },
        {
          "key": {"id": "deictic-elevation/level", "namespace": "built-in"},
          "source": "https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full",
          "language": "Andi",
          "locator": "Forker, table 5",
          "claim": "At the same height as the reference point in Andi."
        },
        {
          "key": {"id": "deictic-elevation/lower", "namespace": "built-in"},
          "source": "https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2020.01712/full",
          "language": "Andi",
          "locator": "Forker, table 5",
          "claim": "Below the reference point in Andi."
        },
        {
          "key": {"id": "direction/direct", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Voice.html",
          "language": "Plains Cree",
          "locator": "UD Voice, Dir, Plains Cree example",
          "claim": "In Niwīcihānānak, -ā- marks direct direction. The speaker's group helps the other participants."
        },
        {
          "key": {"id": "direction/inverse", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Voice.html",
          "language": "Plains Cree",
          "locator": "UD Voice, Inv, Plains Cree example",
          "claim": "In Niwīcihikonānak, -iko- marks inverse direction. The other participants help the speaker's group."
        },
        {
          "key": {"id": "evidentiality/auditory", "namespace": "built-in"},
          "source": "https://wals.info/chapter/77",
          "language": "Koasati",
          "locator": "WALS 77, example 2",
          "claim": "Information obtained by hearing, as in Koasati -ha."
        },
        {
          "key": {"id": "evidentiality/direct", "namespace": "built-in"},
          "source": "https://wals.info/chapter/77",
          "language": "Kewa",
          "locator": "WALS 77, example 4",
          "claim": "General sensory access, as in Kewa -ha, without requiring a named sense."
        },
        {
          "key": {"id": "evidentiality/indirect", "namespace": "built-in"},
          "source": "https://wals.info/chapter/77",
          "language": "Dutch",
          "locator": "WALS 77, example 7",
          "claim": "Indirect access without specifying report or inference, as in the Dutch evidential use of moeten in this analysis."
        },
        {
          "key": {"id": "evidentiality/inferential", "namespace": "built-in"},
          "source": "https://wals.info/chapter/77",
          "language": "Khalkha",
          "locator": "WALS 77, example 5",
          "claim": "Conclusion drawn from evidence, as in Khalkha biz."
        },
        {
          "key": {"id": "evidentiality/nonvisual-sensory", "namespace": "built-in"},
          "source": "https://wals.info/chapter/77",
          "language": "Tuyuca",
          "locator": "WALS 77, example 3",
          "claim": "Sensory access other than sight. Tuyuca covers hearing a motor and feeling pain."
        },
        {
          "key": {"id": "evidentiality/reportative", "namespace": "built-in"},
          "source": "https://wals.info/chapter/77",
          "language": "Lezgian",
          "locator": "WALS 77, example 6",
          "claim": "Information attributed to another source, as in Lezgian -lda."
        },
        {
          "key": {"id": "evidentiality/visual", "namespace": "built-in"},
          "source": "https://wals.info/chapter/77",
          "language": "Fasu",
          "locator": "WALS 77, example 1",
          "claim": "Information obtained by sight, as in Fasu a-…-re."
        },
        {
          "key": {"id": "gender/agreement", "namespace": "built-in"},
          "source": "https://wals.info/chapter/30",
          "language": "Russian",
          "locator": "WALS 30, example 1",
          "claim": "Three noun classes condition different forms of the same verb."
        },
        {
          "key": {"id": "gender/common", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Gender.html",
          "language": "Swedish",
          "locator": "Gender, Com",
          "claim": "Groups nouns in contrast with neuter in a common–neuter system."
        },
        {
          "key": {"id": "gender/feminine", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Gender.html",
          "language": "German",
          "locator": "Gender, Fem",
          "claim": "A noun class conventionally associated with female referents. It can include inanimate nouns."
        },
        {
          "key": {"id": "gender/masculine", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Gender.html",
          "language": "Czech",
          "locator": "Gender, Masc",
          "claim": "A noun class conventionally associated with male referents. It can include inanimate nouns."
        },
        {
          "key": {"id": "gender/neuter", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Gender.html",
          "language": "Czech",
          "locator": "Gender, Neut",
          "claim": "A noun class outside the masculine–feminine opposition."
        },
        {
          "key": {"id": "gender/numbered-classes", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/NounClass.html",
          "language": "Swahili",
          "locator": "List of noun classes in Swahili, Bantu9 and Bantu10",
          "claim": "Numbered noun classes can control agreement. Classes 9 and 10 show distinct agreement even when the noun is unchanged."
        },
        {
          "key": {"id": "group-composition/additive", "namespace": "built-in"},
          "source": "https://wals.info/chapter/36",
          "language": "Hungarian",
          "locator": "WALS 36, ex. 3",
          "claim": "Members satisfy the same nominal description, as in Hungarian toll-ak for pens."
        },
        {
          "key": {"id": "group-composition/associative", "namespace": "built-in"},
          "source": "https://wals.info/chapter/36",
          "language": "Hungarian",
          "locator": "WALS 36, ex. 3",
          "claim": "A focal referent and associates, as in Hungarian Pál-ék. Avoid reading this as several people named Pál."
        },
        {
          "key": {"id": "honorific-marking/elevating", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Polite.html",
          "language": "Japanese",
          "locator": "UD Polite, Elev",
          "claim": "Honors the person referred to, as in Japanese nasaru."
        },
        {
          "key": {"id": "honorific-marking/formal", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Polite.html",
          "language": "Japanese",
          "locator": "UD Polite, Form",
          "claim": "Polite address or speech directed to the listener. Japanese ikimasen contrasts with ikanai."
        },
        {
          "key": {"id": "honorific-marking/humble", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Polite.html",
          "language": "Japanese",
          "locator": "UD Polite, Humb",
          "claim": "Presents the speaker or an affiliated person humbly relative to another, as in Japanese itasu."
        },
        {
          "key": {"id": "honorific-marking/informal", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Polite.html",
          "language": "German",
          "locator": "UD Polite, Infm",
          "claim": "The familiar member of a grammatical address contrast, as in German du gehst."
        },
        {
          "key": {"id": "logophoricity/logophoric", "namespace": "built-in"},
          "source": "https://semanticsarchive.net/Archive/DMxMDIxN/.The%20Interpretation%20of%20the%20Logophoric%20Pronoun%20in%20Ewe.pdf#page=2",
          "language": "Ewe",
          "locator": "Pearson, exx. 1–4",
          "claim": "A dedicated report form referring to the attitude holder, as with Ewe yè."
        },
        {
          "key": {"id": "logophoricity/plain", "namespace": "built-in"},
          "source": "https://semanticsarchive.net/Archive/DMxMDIxN/.The%20Interpretation%20of%20the%20Logophoric%20Pronoun%20in%20Ewe.pdf#page=2",
          "language": "Ewe",
          "locator": "Pearson, exx. 1–4",
          "claim": "Ordinary pronoun in a system with a dedicated logophor. Ewe e can still refer to the reported speaker."
        },
        {
          "key": {"id": "mirativity/mirative", "namespace": "built-in"},
          "source": "https://sealang.net/archives/ltba/pdf/LTBA-30.2.151.pdf#page=28",
          "language": "Magar",
          "locator": "Grunow-Hårsta, examples 62–63",
          "claim": "Marks an unexpected realization. In Magar the affected perspective can belong to a story character."
        },
        {
          "key": {"id": "mood/conditional", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Czech",
          "locator": "Mood, Cnd",
          "claim": "A verb form used for contingent or hypothetical outcomes."
        },
        {
          "key": {"id": "mood/desiderative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Japanese",
          "locator": "UD Mood, Des",
          "claim": "Presents the subject’s desire to act, as in Japanese tabetai."
        },
        {
          "key": {"id": "mood/imperative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Czech",
          "locator": "Mood, Imp",
          "claim": "A verb form used in directives."
        },
        {
          "key": {"id": "mood/indicative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Czech",
          "locator": "Mood, Ind",
          "claim": "An ordinary verb form in many assertions."
        },
        {
          "key": {"id": "mood/jussive", "namespace": "built-in"},
          "source": "https://corpus.quran.com/documentation/mood.jsp",
          "language": "Quranic Arabic",
          "locator": "Quranic Arabic Corpus, 112:3",
          "claim": "A form licensed in directives or other governed contexts. Quranic Arabic also selects it after negative lam."
        },
        {
          "key": {"id": "mood/necessitative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Turkish",
          "locator": "UD Mood, Nec",
          "claim": "Marks necessity or obligation, as in Turkish gitmeli."
        },
        {
          "key": {"id": "mood/optative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Turkish",
          "locator": "UD Mood, Opt",
          "claim": "Expresses a wish or proposal, including Turkish gidelim in a suggestion."
        },
        {
          "key": {"id": "mood/potential", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Turkish",
          "locator": "UD Mood, Pot",
          "claim": "Presents ability or possibility, as in Turkish gidebilir."
        },
        {
          "key": {"id": "mood/purposive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Arabana",
          "locator": "UD Mood, Prp",
          "claim": "Presents the event as a goal, as in Arabana manilhiku."
        },
        {
          "key": {"id": "mood/quotative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "Estonian",
          "locator": "UD Mood, Qot",
          "claim": "A mood marking reported content, as in Estonian tulevat. Some analyses treat the contrast as evidential."
        },
        {
          "key": {"id": "mood/subjunctive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Mood.html",
          "language": "French",
          "locator": "Mood, Sub",
          "claim": "A verb form licensed in contexts such as wishes or dependent clauses."
        },
        {
          "key": {"id": "nominal-state/absolute", "namespace": "built-in"},
          "source": "https://pluto.huji.ac.il/~edit/papers/Construct%20State%20EHLL.pdf#page=1",
          "language": "Modern Hebrew",
          "locator": "Doron & Meir, exx. 1–3",
          "claim": "Independent noun form without a construct dependent, as in Modern Hebrew glima ‘gown’."
        },
        {
          "key": {"id": "nominal-state/construct", "namespace": "built-in"},
          "source": "https://pluto.huji.ac.il/~edit/papers/Construct%20State%20EHLL.pdf#page=1",
          "language": "Modern Hebrew",
          "locator": "Doron & Meir, exx. 1–3",
          "claim": "Head form requiring an immediately following dependent in the cited construction, as in glimat ha-melex ‘the king’s gown’."
        },
        {
          "key": {"id": "number/augmented", "namespace": "built-in"},
          "source": "https://www.jcu.edu.au/__data/assets/pdf_file/0004/789700/Number-systems-in-grammar-Position-paper.pdf#page=9",
          "language": "Hdi",
          "locator": "Aikhenvald §3, table 3",
          "claim": "A group larger than the minimum. Hdi permits one or more extra participants. A separate unit-augmented contrast can narrow this range."
        },
        {
          "key": {"id": "number/count-plural", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Number.html",
          "language": "Bulgarian",
          "locator": "UD Number Count",
          "claim": "A distinct plural form licensed by a numeral. Bulgarian tri stola uses a different form from ordinary stolove."
        },
        {
          "key": {"id": "number/dual", "namespace": "built-in"},
          "source": "https://wals.info/chapter/39",
          "language": "Lavukaleve",
          "locator": "Chapter 39, §1.5, example 4",
          "claim": "The forms el and mel each denote a group of two."
        },
        {
          "key": {"id": "number/general", "namespace": "built-in"},
          "source": "https://www.jcu.edu.au/__data/assets/pdf_file/0004/789700/Number-systems-in-grammar-Position-paper.pdf#page=4",
          "language": "Turkana",
          "locator": "Aikhenvald §2, ex. 8",
          "claim": "An attested number-neutral form such as Turkana a-kwap. Unknown number remains a separate evidence state."
        },
        {
          "key": {"id": "number/greater-paucal", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Number.html",
          "language": "Sursurunga",
          "locator": "UD Number Grpa",
          "claim": "An intermediate group larger than a paucal in the Sursurunga analysis. The boundary is locally defined."
        },
        {
          "key": {"id": "number/greater-plural", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Number.html",
          "language": "Fula",
          "locator": "UD Number Grpl",
          "claim": "A distinct form for large or exhaustive groups. Fula geseeli denotes many fields."
        },
        {
          "key": {"id": "number/minimal", "namespace": "built-in"},
          "source": "https://openresearch-repository.anu.edu.au/server/api/core/bitstreams/3ad62b52-5e1c-415a-814f-1b120f07eb92/content#page=18",
          "language": "Äiwoo",
          "locator": "Næss, table 2",
          "claim": "Smallest participant set allowed by the person distinction. Äiwoo iuji includes two people."
        },
        {
          "key": {"id": "number/paucal", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Number.html",
          "language": "Warlpiri",
          "locator": "Number, Pauc",
          "claim": "Distinguishes a relatively small group. The boundaries are locally defined."
        },
        {
          "key": {"id": "number/plural", "namespace": "built-in"},
          "source": "https://wals.info/chapter/39",
          "language": "English, Hmong Njua and Lavukaleve",
          "locator": "Chapter 39, §§1.3 and 1.5",
          "claim": "English plural admits two in the pronoun comparison. Hmong Njua and Lavukaleve use plural for more than two."
        },
        {
          "key": {"id": "number/singular", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Number.html",
          "language": "English",
          "locator": "Number, Sing",
          "claim": "Typically denotes one referent."
        },
        {
          "key": {"id": "number/trial", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Number.html",
          "language": "Biak",
          "locator": "Number, Tri",
          "claim": "Distinguishes exactly three referents."
        },
        {
          "key": {"id": "number/unit-augmented", "namespace": "built-in"},
          "source": "https://openresearch-repository.anu.edu.au/server/api/core/bitstreams/3ad62b52-5e1c-415a-814f-1b120f07eb92/content#page=18",
          "language": "Äiwoo",
          "locator": "Næss, table 2",
          "claim": "One participant beyond the minimum for that person form."
        },
        {
          "key": {"id": "obviation/obviative", "namespace": "built-in"},
          "source": "https://www.edu.gov.on.ca/eng/document/curricul/ojibwe.pdf#page=23",
          "language": "Western Ojibwe",
          "locator": "Ojibwe and Cree, PDF p. 23",
          "claim": "A secondary third person, as in Western Ojibwe Fredan with an obviative suffix."
        },
        {
          "key": {"id": "obviation/proximate", "namespace": "built-in"},
          "source": "https://www.edu.gov.on.ca/eng/document/curricul/ojibwe.pdf#page=23",
          "language": "Western Ojibwe",
          "locator": "Ojibwe and Cree, PDF p. 23",
          "claim": "The locally primary third person, as with John in the Western Ojibwe example."
        },
        {
          "key": {"id": "person/first", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Person.html",
          "language": "Czech",
          "locator": "Person, 1",
          "claim": "Includes the speaker."
        },
        {
          "key": {"id": "person/second", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Person.html",
          "language": "Czech",
          "locator": "Person, 2",
          "claim": "Addresses the listener or listeners."
        },
        {
          "key": {"id": "person/third", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Person.html",
          "language": "Czech",
          "locator": "Person, 3",
          "claim": "Typically refers to participants other than the speaker and addressee."
        },
        {
          "key": {"id": "polarity/negative", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Polarity.html",
          "language": "Czech",
          "locator": "Polarity, Neg",
          "claim": "Marks grammatical negation."
        },
        {
          "key": {"id": "polarity/positive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Polarity.html",
          "language": "Czech",
          "locator": "Polarity, Pos",
          "claim": "The affirmative member of a grammatical contrast."
        },
        {
          "key": {"id": "reality-status/irrealis", "namespace": "built-in"},
          "source": "https://www.cabeceras.org/ldm_publications/Nanti_reality_status_LiTy_v5.pdf#page=14",
          "language": "Nanti",
          "locator": "Michael, Nanti, table 2",
          "claim": "Marks the situation as unrealized. Nanti uses a prefix and suffix with locally conditioned forms."
        },
        {
          "key": {"id": "reality-status/realis", "namespace": "built-in"},
          "source": "https://www.cabeceras.org/ldm_publications/Nanti_reality_status_LiTy_v5.pdf#page=14",
          "language": "Nanti",
          "locator": "Michael, Nanti, table 2",
          "claim": "Marks the situation as realized under the local distribution, as in Nanti realis inflection."
        },
        {
          "key": {"id": "relative-time/sequential", "namespace": "built-in"},
          "source": "https://kups.ub.uni-koeln.de/9757/1/Suter-HuonCompMorph.pdf#page=157",
          "language": "Huon Tip systems",
          "locator": "Suter, p. 157 of PDF",
          "claim": "A medial verb marks its event as preceding the next event in a clause chain, as in Huon Tip systems."
        },
        {
          "key": {"id": "relative-time/simultaneous", "namespace": "built-in"},
          "source": "https://www.degruyterbrill.com/document/doi/10.1515/9780824842581-011/pdf?licenseType=open-access#page=18",
          "language": "Enga",
          "locator": "Papuan Languages, p. 183",
          "claim": "Marks temporal overlap between the linked events. Enga -o also marks same subject."
        },
        {
          "key": {"id": "specificity/nonspecific", "namespace": "built-in"},
          "source": "https://wals.info/chapter/38",
          "language": "Futuna-Aniwa",
          "locator": "Dryer, WALS 38, ex. 9",
          "claim": "No particular referent is intended, as with Futuna-Aniwa sa for any fish in a negative clause."
        },
        {
          "key": {"id": "specificity/specific", "namespace": "built-in"},
          "source": "https://wals.info/chapter/38",
          "language": "Futuna-Aniwa",
          "locator": "Dryer, WALS 38, ex. 9",
          "claim": "The speaker has a particular referent in mind. Futuna-Aniwa ta can occur for a particular rock introduced indefinitely."
        },
        {
          "key": {"id": "switch-reference/different-subject", "namespace": "built-in"},
          "source": "https://era.ed.ac.uk/server/api/core/bitstreams/39fc994c-8faf-4a41-aeee-4ecdc52e4723/content#page=10",
          "language": "Mojave",
          "locator": "Stirling, example 1b",
          "claim": "Marks disjoint subject reference in that system, as in Mojave -m."
        },
        {
          "key": {"id": "switch-reference/same-subject", "namespace": "built-in"},
          "source": "https://era.ed.ac.uk/server/api/core/bitstreams/39fc994c-8faf-4a41-aeee-4ecdc52e4723/content#page=10",
          "language": "Mojave",
          "locator": "Stirling, example 1a",
          "claim": "Marks continuity of subject reference in a canonical system, as in Mojave -k."
        },
        {
          "key": {"id": "tense/future", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Tense.html",
          "language": "Spanish",
          "locator": "Tense, Fut",
          "claim": "Typically follows the temporal anchor."
        },
        {
          "key": {"id": "tense/nonfuture", "namespace": "built-in"},
          "source": "https://www.cs.brandeis.edu/~cs112/cs112-2004/newReadings/TenseAspect.pdf#page=9",
          "language": "Dyirbal",
          "locator": "Tense and Aspect, p. 9",
          "claim": "Groups present and past uses against future in systems such as Dyirbal."
        },
        {
          "key": {"id": "tense/nonpast", "namespace": "built-in"},
          "source": "https://arts-sciences.buffalo.edu/content/dam/arts-sciences/linguistics/AlumniDissertations/Nishiyama%20dissertation.pdf#page=30",
          "language": "Japanese",
          "locator": "Nishiyama, p. 30 of PDF",
          "claim": "Groups present and future uses against past, as in Japanese verbal -(r)u."
        },
        {
          "key": {"id": "tense/past", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Tense.html",
          "language": "English",
          "locator": "Tense, Past",
          "claim": "Typically precedes the temporal anchor."
        },
        {
          "key": {"id": "tense/pluperfect", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Tense.html",
          "language": "Portuguese",
          "locator": "UD Tense, Pqp",
          "claim": "A form locating an event before a past reference point, as in Portuguese estivera."
        },
        {
          "key": {"id": "tense/present", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Tense.html",
          "language": "English",
          "locator": "Tense, Pres",
          "claim": "Typically overlaps the temporal anchor."
        },
        {
          "key": {"id": "tense/recent-past", "namespace": "built-in"},
          "source": "https://wals.info/chapter/66",
          "language": "Yagua",
          "locator": "WALS 66, table 1",
          "claim": "A closer past interval in a remoteness contrast. Yagua -jásiy covers a few hours earlier."
        },
        {
          "key": {"id": "tense/remote-past", "namespace": "built-in"},
          "source": "https://wals.info/chapter/66",
          "language": "Yagua",
          "locator": "WALS 66, table 1",
          "claim": "A distant past interval. Yagua -jada includes a legendary past use."
        },
        {
          "key": {"id": "transitivity/intransitive", "namespace": "built-in"},
          "source": "https://apics-online.info/surveys/22",
          "language": "Tok Pisin",
          "locator": "APiCS 22 §6.2, example 16",
          "claim": "A use without a direct object in its argument pattern, as in Tok Pisin kuk."
        },
        {
          "key": {"id": "transitivity/transitive", "namespace": "built-in"},
          "source": "https://apics-online.info/surveys/22",
          "language": "Tok Pisin",
          "locator": "APiCS 22 §6.2, examples 15–17",
          "claim": "A use licensing a direct object, as in Tok Pisin kuk-im. Other transitive verbs such as gat lack this suffix."
        },
        {
          "key": {"id": "valency-change/applicative", "namespace": "built-in"},
          "source": "https://wals.info/chapter/109",
          "language": "Tukang Besi",
          "locator": "WALS 109, example 1",
          "claim": "Introduces an object relative to the base pattern. Tukang Besi -ako introduces a beneficiary in the cited use."
        },
        {
          "key": {"id": "valency-change/causative", "namespace": "built-in"},
          "source": "https://wals.info/chapter/111",
          "language": "Japanese",
          "locator": "WALS 111, example 1",
          "claim": "Adds a causing participant and relates the causing and caused events. Japanese ik-ase-ta illustrates a morphological causative."
        },
        {
          "key": {"id": "verb-form/converb", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/VerbForm.html",
          "language": "Czech",
          "locator": "VerbForm, Conv",
          "claim": "A dependent verbal form typically used adverbially."
        },
        {
          "key": {"id": "verb-form/finite", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/VerbForm.html",
          "language": "English",
          "locator": "VerbForm, Fin",
          "claim": "A form that can serve as the main verb of a clause and typically carries tense, mood or agreement."
        },
        {
          "key": {"id": "verb-form/gerundive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/VerbForm.html",
          "language": "Latin",
          "locator": "UD VerbForm, Gdv",
          "claim": "Verbal adjective used, for example, in the Latin obligation construction with laudandus."
        },
        {
          "key": {"id": "verb-form/infinitive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/VerbForm.html",
          "language": "German",
          "locator": "VerbForm, Inf",
          "claim": "A nonfinite form often used as a complement."
        },
        {
          "key": {"id": "verb-form/participle", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/VerbForm.html",
          "language": "English",
          "locator": "VerbForm, Part",
          "claim": "A verbal form used in constructions such as modifiers and compound tenses."
        },
        {
          "key": {"id": "verb-form/supine", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/VerbForm.html",
          "language": "Swedish and Slavic languages",
          "locator": "UD VerbForm, Sup",
          "claim": "A specialized nonfinite form. Swedish ätit follows ha in the perfect. Retain the distinct local distribution of Slavic supines."
        },
        {
          "key": {"id": "verb-form/verbal-noun", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/VerbForm.html",
          "language": "Czech",
          "locator": "UD VerbForm, Vnoun",
          "claim": "A form with nominal distribution, as in Czech dělání. A derived noun can have a separate lexeme."
        },
        {
          "key": {"id": "voice/active", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Voice.html",
          "language": "Czech",
          "locator": "Voice, Act",
          "claim": "Gives the baseline pattern of grammatical arguments."
        },
        {
          "key": {"id": "voice/antipassive", "namespace": "built-in"},
          "source": "https://wals.info/chapter/108",
          "language": "Chukchi",
          "locator": "WALS 108, example 1",
          "claim": "Demotes or suppresses the transitive patient-like object, as in the Chukchi carrying example."
        },
        {
          "key": {"id": "voice/middle", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Voice.html",
          "language": "Ancient Greek",
          "locator": "Voice, Mid",
          "claim": "Marks a construction with a centrally involved or affected subject, as defined locally."
        },
        {
          "key": {"id": "voice/passive", "namespace": "built-in"},
          "source": "https://universaldependencies.org/u/feat/Voice.html",
          "language": "Czech",
          "locator": "Voice, Pass",
          "claim": "Demotes or suppresses the corresponding active subject."
        },
        {
          "key": {"id": "voice/reciprocal", "namespace": "built-in"},
          "source": "https://wals.info/chapter/106",
          "language": "Kolyma Yukaghir",
          "locator": "WALS 106, example 2",
          "claim": "Verbal marking gives participants mutual roles, as with Kolyma Yukaghir n’e-."
        },
        {
          "key": {"id": "voice/reflexive", "namespace": "built-in"},
          "source": "https://wals.info/chapter/106",
          "language": "Imbabura Quechua",
          "locator": "WALS 106, example 3a",
          "claim": "Verbal marking associates the initiating and affected roles with the same participant. One reading of Imbabura Quechua -ri."
        }
      ]
    }
    """#
