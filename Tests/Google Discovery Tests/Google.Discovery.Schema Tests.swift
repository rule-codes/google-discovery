import Google_Discovery
import OpenAPI_Interface
import Testing

@Suite struct `Google.Discovery.Schema Tests` {}

extension `Google.Discovery.Schema Tests` {

    static func document(_ schemas: String, methods: String = "{}") throws -> OpenAPI.Document {
        let value = try `Google Discovery Tests`.value(
            """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/", "methods": \(methods), "schemas": \(schemas)}
            """
        )
        return try OpenAPI.Document(try Google.Discovery.Document(value))
    }

    @Test(arguments: [
        (discovery: #"{"type": "any", "description": "Anything."}"#, written: #"{"description": "Anything."}"#),
        (discovery: #"{"type": "boolean", "default": "true"}"#, written: #"{"type": "boolean", "default": true}"#),
        (
            discovery: #"{"type": "integer", "format": "int32", "minimum": "1", "maximum": "10"}"#,
            written: #"{"type": "integer", "format": "int32", "minimum": 1, "maximum": 10}"#
        ),
        (
            discovery: #"{"type": "number", "format": "double", "default": "0.5"}"#,
            written: #"{"type": "number", "format": "double", "default": 0.5}"#
        ),
        (discovery: #"{"type": "integer", "default": "many"}"#, written: #"{"type": "integer", "default": "many"}"#),
        (
            discovery: #"{"type": "string", "format": "google-datetime", "readOnly": true, "deprecated": true}"#,
            written: #"{"type": "string", "format": "date-time", "readOnly": true, "deprecated": true}"#
        ),
        (
            discovery: #"{"type": "string", "format": "byte", "pattern": "^a$", "default": "5", "description": "A code."}"#,
            written: #"{"type": "string", "format": "byte", "description": "A code.", "default": "5", "pattern": "^a$"}"#
        ),
        (
            discovery: #"{"type": "array", "items": {"$ref": "Order", "description": "One."}}"#,
            written: ##"{"type": "array", "items": {"$ref": "#/components/schemas/Order", "description": "One."}}"##
        ),
    ])
    func `each form of a schema is written with exactly its own members`(discovery: String, written: String) throws {
        let document = try Self.document(#"{"Order": \#(discovery)}"#)
        let expected = try `Google Discovery Tests`.value(written)
        #expect(document.value["components"]?["schemas"]?["Order"] == expected)
    }

    @Test
    func `a schema that JSON Schema refuses is refused with its error`() throws {
        let refusal = #expect(throws: OpenAPI.Error.self) { try Self.document(#"{"Order": {"$ref": "an order"}}"#) }
        #expect(
            refusal
                == .schema(.keyword(name: "$ref", value: .string("#/components/schemas/an order")), at: JSON_Schema.Location())
        )
    }

    @Test
    func `a message that another message holds is not read as only a request`() throws {
        let methods = #"""
            {"create": {"id": "create", "httpMethod": "POST", "path": "v1/orders",
                        "request": {"$ref": "Order"}, "response": {"$ref": "Page"}},
             "tag": {"id": "tag", "httpMethod": "POST", "path": "v1/tags", "request": {"$ref": "Tags"}}}
            """#
        let document = try Self.document(
            #"""
            {"Order": {"type": "object", "properties": {"id": {"type": "string", "description": "Required. The name."}}},
             "Page": {"type": "object", "properties": {"items": {"type": "array", "items": {"$ref": "Order"}}}},
             "Tags": {"type": "array", "items": {"type": "string"}, "description": "Required. The tags."}}
            """#,
            methods: methods
        )
        let schemas = try #require(document.value["components"]?["schemas"])
        #expect(schemas["Order"]?["properties"]?["id"] != nil)
        #expect(schemas["Order"]?["required"] == nil)
        let tags = try `Google Discovery Tests`.value(
            #"{"type": "array", "items": {"type": "string"}, "description": "Required. The tags."}"#
        )
        #expect(schemas["Tags"] == tags)
    }
}
