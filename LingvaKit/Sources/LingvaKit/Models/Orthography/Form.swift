public extension Orthography {
    struct Form: LngUnit {
        public let dialect: String?
        public let id: String
        public let isArchaic: Bool
        public let isVulgar: Bool
        public let spelling: String

        public init(_ spelling: String, dialect: String? = nil, archaic: Bool = false, vulgar: Bool = false) {
            self.dialect = dialect
            self.isArchaic = archaic
            self.isVulgar = vulgar
            self.spelling = spelling

            var id = spelling

            if let dialect {
                id += ".dialect(\(dialect))"
            }

            if isArchaic {
                id += ".archaic"
            }

            if isVulgar {
                id += ".vulgar"
            }

            self.id = id
        }
    }
}
