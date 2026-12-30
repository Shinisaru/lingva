/// Rejects a word prefix as soon as it contains a forbidden pair. For each directional
/// pair, the state is the union of offsets at which a later right endpoint is forbidden.
struct HardWordPhonotactics {
    struct State: Hashable {
        fileprivate let active: [[Window]]
    }

    fileprivate struct Window: Hashable {
        let lower: Int
        let upper: Int
    }

    private struct Observation {
        let begins: Bool
        let ends: Bool
    }

    private let matches: [Phoneme.ID: [Observation]]
    private let windows: [Window]

    init(rules: [NonlocalPhonotacticRule], inventory: [Phoneme], classes: [PhonemeClass.ID: PhonemeClass]) {
        let selectors = Set(rules.flatMap { [$0.left, $0.right] })
        let matchingIDs = Dictionary(uniqueKeysWithValues: selectors.map { selector in
            (selector, Set(inventory.lazy.filter { selector.matches($0, classes: classes) }.map(\.id)))
        })
        let effective = rules.filter { matchingIDs[$0.left]?.isEmpty == false && matchingIDs[$0.right]?.isEmpty == false }
        let ordered = effective.flatMap { rule in
            let forward = (left: rule.left, right: rule.right, window: Window(lower: rule.minimumIntervening, upper: rule.maximumIntervening))
            if rule.order == .listed || rule.left == rule.right { return [forward] }
            return [forward, (left: rule.right, right: rule.left, window: forward.window)]
        }
        matches = Dictionary(uniqueKeysWithValues: inventory.map { member in
            (member.id, ordered.map { pair in
                Observation(begins: matchingIDs[pair.left]?.contains(member.id) == true, ends: matchingIDs[pair.right]?.contains(member.id) == true)
            })
        })
        windows = ordered.map(\.window)
    }

    func advancing(_ state: State, through phoneme: Phoneme) -> State? {
        let observations = matches[phoneme.id]!
        if observations.indices.contains(where: { observations[$0].ends && state.active[$0].first?.lower == 0 }) { return nil }
        return State(active: observations.indices.map { index in
            var pending = state.active[index].compactMap(\.advanced)
            if observations[index].begins {
                let new = windows[index]
                // Every earlier window has shifted left, so a new window can only extend its tail.
                if let last = pending.last, last.meets(new) {
                    pending[pending.count - 1] = Window(lower: last.lower, upper: new.upper)
                } else {
                    pending.append(new)
                }
            }
            return pending
        })
    }

    var initial: State { .init(active: Array(repeating: [], count: windows.count)) }

    var isEmpty: Bool { windows.isEmpty }
}

extension Phonology {
    var hardWordRules: [NonlocalPhonotacticRule] {
        // Even a maximal Swift array needs two endpoint slots in addition to the gap.
        nonlocalRules.filter { $0.domain == .word && $0.effect == .forbidden && $0.minimumIntervening <= Int.max - 2 }
    }
}

private extension HardWordPhonotactics.Window {
    var advanced: Self? {
        if upper == 0 { return nil }
        // An unbounded upper limit stays unbounded, giving cyclic paths a stable state.
        return .init(lower: max(0, lower - 1), upper: upper == .max ? .max : upper - 1)
    }

    func meets(_ next: Self) -> Bool {
        upper == .max || next.lower <= upper + 1
    }
}
