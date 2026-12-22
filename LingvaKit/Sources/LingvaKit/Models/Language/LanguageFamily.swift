import Foundation
    
public struct LanguageFamily: Codable, Equatable, Identifiable {
    public let id: String
    public let members: [Language]

    public init(id: String, members: [Language]) {
        self.id = id
        self.members = members
    }

    public var name: String { id }
}
