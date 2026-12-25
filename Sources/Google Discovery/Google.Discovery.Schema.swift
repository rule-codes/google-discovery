extension Google.Discovery {

    public struct Schema: Sendable, Hashable {

        public var kind: Kind

        public var description: String?

        public var `default`: String?

        public var minimum: String?

        public var maximum: String?

        public var pattern: String?

        public var readOnly: Bool

        public var deprecated: Bool

        public init(
            _ kind: Kind,
            description: String? = nil,
            default: String? = nil,
            minimum: String? = nil,
            maximum: String? = nil,
            pattern: String? = nil,
            readOnly: Bool = false,
            deprecated: Bool = false
        ) {
            self.kind = kind
            self.description = description
            self.default = `default`
            self.minimum = minimum
            self.maximum = maximum
            self.pattern = pattern
            self.readOnly = readOnly
            self.deprecated = deprecated
        }
    }
}

extension Google.Discovery.Schema {

    init(_ value: IETF.RFC.`8259`.Value, at location: JSON_Schema.Location) throws(OpenAPI.Error) {
        let members = try Google.Discovery.Members(value, at: location)
        self.init(
            try Kind(members),
            description: try members.text("description"),
            default: try members.text("default"),
            minimum: try members.text("minimum"),
            maximum: try members.text("maximum"),
            pattern: try members.text("pattern"),
            readOnly: try members.flag("readOnly"),
            deprecated: try members.flag("deprecated")
        )
    }
}
