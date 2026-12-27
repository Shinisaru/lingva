extension PhraseProsody {
    func projectingConnectedSpeech(
        _ alignment: ConnectedSpeechAlignment, wordTraces: [WordRealizationTrace], surface: [[SyllableRealization]]
    ) -> PhraseProsody {
        let syllableDestinations = alignment.syllableSources.map { sources in
            Dictionary(uniqueKeysWithValues: sources.enumerated().map { destination, source in (source, destination) })
        }
        let finalEvents = intonation.map { event in
            let anchor: PhonologicalPhrase.Anchor?
            switch event.surfaceAnchor {
            case let .syllable(word, syllable):
                anchor = syllableDestinations[word][syllable].map { .syllable(word: word, syllable: $0) }
            case .boundary, .prosodicEdge, nil:
                anchor = event.surfaceAnchor
            }
            return Event(source: event.source, surfaceAnchor: anchor)
        }
        let finalTones = alignment.syllableSources.enumerated().map { word, sources in
            sources.map { tones[word][$0] }
        }
        guard let toneTrace else { return .init(intonation: finalEvents, tones: finalTones) }
        let moraDestinations = Self.connectedMoraDestinations(alignment, wordTraces: wordTraces, surface: surface)

        func destination(for bearer: ToneBearer) -> ToneBearer? {
            switch bearer {
            case let .mora(word, syllable, mora):
                return moraDestinations[word][MoraAddress(syllableIndex: syllable, moraIndex: mora)]
            case let .syllable(word, syllable):
                return syllableDestinations[word][syllable].map { .syllable(word: word, syllable: $0) }
            }
        }

        func project(_ associations: [PhraseToneTrace.Association]) -> [PhraseToneTrace.Association] {
            associations.compactMap { association in
                destination(for: association.bearer).map { .init(bearer: $0, targets: association.targets) }
            }
        }

        // The pre-docking associations and authored links retain evidence on deleted bearers.
        let finalTrace = PhraseToneTrace(
            analysis: toneTrace.analysis, projected: toneTrace.projected, realized: project(toneTrace.realized),
            undetermined: project(toneTrace.undetermined), incompleteBearers: toneTrace.incompleteBearers.compactMap(destination(for:))
        )
        return .withToneTrace(intonation: finalEvents, tones: finalTones, toneTrace: finalTrace)
    }
}

private extension PhraseProsody {
    typealias ToneBearer = PhraseToneAnalysis.Bearer

    static func connectedMoraDestinations(
        _ alignment: ConnectedSpeechAlignment, wordTraces: [WordRealizationTrace], surface: [[SyllableRealization]]
    ) -> [[MoraAddress: ToneBearer]] {
        surface.enumerated().map { word, syllables in
            guard let moras = wordTraces[word].prosody?.moras, !moras.isEmpty else { return [:] }
            let links = Dictionary(grouping: moras, by: \.outputIndex)
            var start = 0
            return syllables.enumerated().reduce(into: [:]) { destinations, item in
                let (syllableIndex, syllable) = item
                let sourceSyllable = alignment.syllableSources[word][syllableIndex]
                let end = start + syllable.onset.count + syllable.nucleus.count + syllable.coda.count
                var moraIndex = 0
                alignment.origins[word][start..<end].forEach { origin in
                    switch origin {
                    case let .wordOutput(source) where source.word == word:
                        links[source.segment, default: []].forEach { link in
                            if link.address.syllableIndex == sourceSyllable {
                                destinations[link.address] = .mora(word: word, syllable: syllableIndex, mora: moraIndex)
                                moraIndex += 1
                            }
                        }
                    case .inserted, .wordOutput:
                        // Insertions add no mora. A moved onset no longer supports its left-word mora.
                        break
                    }
                }
                start = end
            }
        }
    }
}
