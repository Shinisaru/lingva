/// The phrase tone tier and the association of each authored intonational event to surface occurrences.
public struct PhraseProsody: Equatable, Sendable {
    public struct Event: Equatable, Sendable {
        public let source: PhonologicalPhrase.Event
        /// A deleted source syllable leaves its event displaced.
        public let surfaceAnchor: PhonologicalPhrase.Anchor?

        public init(source: PhonologicalPhrase.Event, surfaceAnchor: PhonologicalPhrase.Anchor?) {
            self.source = source
            self.surfaceAnchor = surfaceAnchor
        }
    }

    public enum Tone: Equatable, Sendable {
        case specified(String)
        case toneless
        /// No single syllable-level category is available. Authored contours and mora tones are in `toneTrace`.
        case unannotated
        /// A tone is attested, but its complete output depends on missing lexical or following context.
        case undetermined
    }

    public let intonation: [Event]
    public let toneTrace: PhraseToneTrace?
    /// Indexed first by word occurrence, then by surface syllable occurrence within that word.
    public let tones: [[Tone]]

    public init(intonation: [Event], tones: [[Tone]]) {
        self.init(intonation: intonation, tones: tones, toneTrace: nil)
    }

    init(phrase: PhonologicalPhrase, forms: [PhonologicalForm], wordTraces: [WordRealizationTrace],
         profile: PhrasePhonology?, openRight: Bool, includeLexicalToneTrace: Bool = false) {
        let events = Self.project(phrase.intonation, in: wordTraces)
        let hasLexicalTones = includeLexicalToneTrace && forms.contains { !$0.moraTones.isEmpty || !$0.syllableTones.isEmpty }
        let analysis = phrase.toneAnalysis ?? (hasLexicalTones ? PhraseToneAnalysis() : nil)
        if let analysis {
            let result = PhraseToneTrace.realize(
                analysis, in: phrase, forms: forms, traces: wordTraces, rules: profile?.toneRules ?? [], openRight: openRight
            )
            self.init(intonation: events, tones: result.tones, toneTrace: result.trace)
            return
        }
        let lexical = wordTraces.map { trace in
            trace.syllables.indices.map { index -> Tone in
                switch trace.prosody?.syllableTones[index] {
                case let .specified(id): .specified(id)
                case .toneless: .toneless
                case nil: .unannotated
                }
            }
        }
        let rules = Dictionary(grouping: profile?.toneRules ?? [], by: \.target)
        var surface = lexical
        // Every junction reads the same projected lexical tier, including the first syllable of the next word.
        lexical.indices.forEach { word in
            guard let last = lexical[word].indices.last, case let .specified(target) = lexical[word][last],
                  let candidates = rules[target] else { return }
            let following: Tone
            if word == lexical.count - 1 {
                guard openRight else { return }
                following = .unannotated
            } else {
                // A break or an empty intervening word ends the local process.
                guard phrase.boundaries[word] == .word, let first = lexical[word + 1].first else { return }
                if first == .unannotated {
                    // Only an original host without lexical mora annotations could supply a missing syllable tone.
                    guard let source = wordTraces[word + 1].alignment.syllableSources[0],
                          !forms[word + 1].moraTones.keys.contains(where: { $0.syllableIndex == source }) else { return }
                }
                following = first
            }
            switch following {
            case let .specified(trigger):
                if let rule = candidates.first(where: { $0.following == trigger }) {
                    surface[word][last] = .specified(rule.output)
                }
            case .unannotated, .undetermined:
                if candidates.contains(where: { $0.output != target }) { surface[word][last] = .undetermined }
            case .toneless: break
            }
        }
        self.init(intonation: events, tones: surface)
    }

    private init(intonation: [Event], tones: [[Tone]], toneTrace: PhraseToneTrace?) {
        self.intonation = intonation
        self.toneTrace = toneTrace
        self.tones = tones
    }

    public static func withToneTrace(intonation: [Event], tones: [[Tone]], toneTrace: PhraseToneTrace) -> Self {
        Self(intonation: intonation, tones: tones, toneTrace: toneTrace)
    }
}

private extension PhraseProsody {
    static func project(_ events: [PhonologicalPhrase.Event], in wordTraces: [WordRealizationTrace]) -> [Event] {
        var syllableMaps: [Int: [Int: Int]] = [:]
        return events.map { event in
            let anchor: PhonologicalPhrase.Anchor?
            switch event.anchor {
            case .boundary, .prosodicEdge:
                anchor = event.anchor
            case let .syllable(word, syllable):
                if syllableMaps[word] == nil {
                    let sources = wordTraces[word].alignment.syllableSources
                    syllableMaps[word] = sources.enumerated().reduce(into: [:]) { offsets, occurrence in
                        if let source = occurrence.element { offsets[source] = occurrence.offset }
                    }
                }
                anchor = syllableMaps[word]?[syllable].map { .syllable(word: word, syllable: $0) }
            }
            return Event(source: event, surfaceAnchor: anchor)
        }
    }
}
