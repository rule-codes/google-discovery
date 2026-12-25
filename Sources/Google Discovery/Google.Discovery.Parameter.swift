extension Google.Discovery {

    public struct Parameter: Sendable, Hashable {

        public var schema: Google.Discovery.Schema

        public var place: OpenAPI.Parameter.Place

        public var required: Bool

        public var repeated: Bool

        public init(
            _ schema: Google.Discovery.Schema,
            place: OpenAPI.Parameter.Place,
            required: Bool = false,
            repeated: Bool = false
        ) {
            self.schema = schema
            self.place = place
            self.required = required
            self.repeated = repeated
        }
    }
}

extension Google.Discovery.Parameter {

    init(_ value: IETF.RFC.`8259`.Value, at location: JSON_Schema.Location) throws(OpenAPI.Error) {
        let members = try Google.Discovery.Members(value, at: location)
        let place: OpenAPI.Parameter.Place
        switch try members.require("location") {
        case "query": place = .query
        case "path": place = .path
        default: throw members.refusal("location")
        }
        self.init(
            try Google.Discovery.Schema(value, at: location),
            place: place,
            required: try members.flag("required"),
            repeated: try members.flag("repeated")
        )
    }
}
