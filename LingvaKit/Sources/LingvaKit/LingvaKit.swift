public protocol StringIdentifiable: Identifiable where ID == String {}

public protocol IPARepresentable {
    var ipaString: String { get }
}

public extension RawRepresentable where Self: StringIdentifiable, RawValue == String {
    var id: String { rawValue }
}

public extension IPARepresentable where Self: StringIdentifiable {
    var ipaString: String { id }
}

public typealias LngUnit = Codable & Equatable & Hashable & StringIdentifiable

public typealias IPAUnit = LngUnit & IPARepresentable
