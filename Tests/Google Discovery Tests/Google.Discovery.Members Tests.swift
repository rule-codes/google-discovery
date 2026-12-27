import Google_Discovery
import Testing

@Suite struct `Google.Discovery.Members Tests` {}

extension `Google.Discovery.Members Tests` {

    static func refusal(_ members: String) throws -> OpenAPI.Error? {
        let value = try `Google Discovery Tests`.value(
            """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/", \(members)}
            """
        )
        return #expect(throws: OpenAPI.Error.self) { try Google.Discovery.Document(value) }
    }

    @Test
    func `a value that is no object is refused where it stands`() throws {
        #expect(throws: OpenAPI.Error.unexpected("shop", at: JSON_Schema.Location())) {
            try Google.Discovery.Document("shop")
        }
        #expect(
            try Self.refusal(#""schemas": {"Order": 1}"#) == .unexpected(1, at: JSON_Schema.Location(["schemas", "Order"]))
        )
    }

    @Test
    func `a member that must be there is named when it is missing`() throws {
        let empty = try `Google Discovery Tests`.value("{}")
        #expect(throws: OpenAPI.Error.missing("kind", at: JSON_Schema.Location())) { try Google.Discovery.Document(empty) }
        #expect(
            try Self.refusal(#""schemas": {"Orders": {"type": "array"}}"#)
                == .missing("items", at: JSON_Schema.Location(["schemas", "Orders"]))
        )
    }

    @Test(
        arguments: [
            (members: #""revision": 1"#, value: "1", place: ["revision"]),
            (members: #""parameters": 1"#, value: "1", place: ["parameters"]),
            (
                members: #""parameters": {"alt": {"type": "string", "location": "header"}}"#, value: #""header""#,
                place: ["parameters", "alt", "location"]
            ),
            (members: #""schemas": {"Order": {"type": "date"}}"#, value: #""date""#, place: ["schemas", "Order", "type"]),
            (
                members: #""schemas": {"Order": {"type": "string", "enum": "OPEN"}}"#, value: #""OPEN""#,
                place: ["schemas", "Order", "enum"]
            ),
            (
                members: #""schemas": {"Order": {"type": "string", "enum": [1]}}"#, value: "[1]",
                place: ["schemas", "Order", "enum"]
            ),
            (
                members: #""schemas": {"Order": {"type": "string", "readOnly": "yes"}}"#, value: #""yes""#,
                place: ["schemas", "Order", "readOnly"]
            ),
            (
                members: #""methods": {"get": {"id": "get", "httpMethod": "FETCH", "path": "v1"}}"#, value: #""FETCH""#,
                place: ["methods", "get", "httpMethod"]
            ),
            (
                members: #""methods": {"get": {"id": "get", "httpMethod": "GET", "path": "v1/{"}}"#, value: #""v1/{""#,
                place: ["methods", "get", "path"]
            ),
        ]
    )
    func `a member with a value it may not have is refused with the value and its place`(
        members: String,
        value: String,
        place: [String]
    ) throws {
        let value = try `Google Discovery Tests`.value(value)
        #expect(try Self.refusal(members) == .unexpected(value, at: JSON_Schema.Location(place)))
    }
}
