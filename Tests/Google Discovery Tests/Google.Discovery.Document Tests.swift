import Google_Discovery
import OpenAPI_Interface
import Testing

@Suite struct `Google.Discovery.Document Tests` {}

extension `Google.Discovery.Document Tests` {

    static func written(_ members: String) throws -> IETF.RFC.`8259`.Value {
        let value = try `Google Discovery Tests`.value(
            """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/", \(members)}
            """
        )
        return try OpenAPI.Document(try Google.Discovery.Document(value)).value
    }

    static func operation(_ method: String, _ schemas: String = "{}", at path: String = "/v1/orders") throws -> IETF.RFC.`8259`.Value {
        let written = try written(#""methods": {"call": \#(method)}, "schemas": \#(schemas)"#)
        return try #require(written["paths"]?[path]?["get"] ?? written["paths"]?[path]?["post"])
    }

    @Test
    func `a method is written with exactly what discovery says of it`() throws {
        let operation = try Self.operation(
            #"""
            {"id": "shop.orders.get", "httpMethod": "GET", "path": "v1/orders", "description": "Reads.", "deprecated": true,
             "parameters": {"part": {"type": "string", "location": "query", "repeated": true, "deprecated": true},
                            "view": {"type": "string", "location": "query", "required": true}}}
            """#
        )
        let expected = try `Google Discovery Tests`.value(
            #"""
            {"description": "Reads.", "operationId": "shop.orders.get",
             "parameters": [
                {"name": "part", "in": "query", "deprecated": true, "schema": {"type": "array", "items": {"type": "string"}}},
                {"name": "view", "in": "query", "required": true, "schema": {"type": "string"}}],
             "responses": {"204": {"description": ""}}, "deprecated": true, "x-lists": false}
            """#
        )
        #expect(operation == expected)
    }

    @Test
    func `a parameter of the path is required though discovery does not say so`() throws {
        let operation = try Self.operation(
            #"""
            {"id": "shop.orders.get", "httpMethod": "GET", "path": "v1/{order}",
             "parameters": {"order": {"type": "string", "location": "path"}}}
            """#,
            at: "/v1/{order}"
        )
        #expect(operation["parameters"]?.array?.first?["required"] == true)
        #expect(operation["deprecated"] == nil)
    }

    @Test(arguments: [
        (identifier: "list", lists: true),
        (identifier: "aggregatedList", lists: true),
        (identifier: "shop.orders.list", lists: true),
        (identifier: "shop.orders.aggregatedList", lists: true),
        (identifier: "shop.orders.playlist", lists: false),
        (identifier: "shop.list.get", lists: false),
    ])
    func `a method lists when the last word of its identifier says so`(identifier: String, lists: Bool) throws {
        let operation = try Self.operation(#"{"id": "\#(identifier)", "httpMethod": "GET", "path": "v1/orders"}"#)
        #expect(operation["x-lists"]?.bool == lists)
    }

    @Test
    func `scopes are written with their description, and no scheme stands without them`() throws {
        let scoped = try Self.written(#""auth": {"oauth2": {"scopes": {"shop": {"description": "Manage"}, "read": {}}}}"#)
        let scopes = scoped["components"]?["securitySchemes"]?["oauth2"]?["flows"]?["authorizationCode"]?["scopes"]
        let expected = try `Google Discovery Tests`.value(#"{"shop": "Manage", "read": ""}"#)
        #expect(scopes == expected)
        #expect(try Self.written(#""revision": "1""#)["components"]?["securitySchemes"] == nil)
    }

    @Test
    func `a link that is no address is refused`() {
        #expect(throws: OpenAPI.Error.unexpected("not a link", at: JSON_Schema.Location(["documentationLink"]))) {
            try Self.written(#""documentationLink": "not a link""#)
        }
    }

    @Test
    func `two methods with one verb and one path are refused`() {
        let method = #"{"id": "shop.get", "httpMethod": "GET", "path": "v1/orders"}"#
        #expect(throws: OpenAPI.Error.unexpected("/v1/orders", at: JSON_Schema.Location(["paths", "get"]))) {
            try Self.written(#""methods": {"get": \#(method), "read": \#(method)}"#)
        }
    }

    @Test
    func `a download is a second call only beside a reply of its own`() throws {
        let method = #""id": "shop.get", "httpMethod": "GET", "path": "v1/orders", "supportsMediaDownload": true"#
        let alone = try Self.written(#""methods": {"get": {\#(method)}}"#)
        let content = alone["paths"]?["/v1/orders"]?["get"]?["responses"]?["200"]?["content"]?["application/octet-stream"]
        #expect(content?["schema"]?["format"] == "binary")
        #expect(alone["paths"]?["/v1/orders?alt=media"] == nil)
        let beside = try Self.written(
            #""methods": {"get": {\#(method), "response": {"$ref": "Order"}}}, "schemas": {"Order": {"type": "object"}}"#
        )
        #expect(beside["paths"]?["/v1/orders"]?["get"]?["responses"]?["200"]?["content"]?["application/octet-stream"] == nil)
        let parameters = beside["paths"]?["/v1/orders?alt=media"]?["get"]?["parameters"]?.array
        #expect(parameters?.compactMap { $0["name"]?.string } == ["Range"])
    }

    @Test
    func `the system parameter fields stands on each call that answers with a message`() throws {
        let get = #""id": "shop.get", "httpMethod": "GET", "path": "v1/orders", "supportsMediaDownload": true"#
        let written = try Self.written(
            #"""
            "parameters": {"fields": {"type": "string", "location": "query"}, "alt": {"type": "string", "location": "query"}},
            "methods": {
                "get": {\#(get), "response": {"$ref": "Order"}},
                "delete": {"id": "shop.delete", "httpMethod": "DELETE", "path": "v1/orders"},
                "cancel": {"id": "shop.cancel", "httpMethod": "POST", "path": "v1/orders", "response": {"$ref": "Empty"}}
            },
            "schemas": {"Order": {"type": "object"}, "Empty": {"type": "object"}}
            """#
        )
        func names(_ path: String, _ method: String) -> [String] {
            written["paths"]?[path]?[method]?["parameters"]?.array?.compactMap { $0["name"]?.string } ?? []
        }
        #expect(names("/v1/orders", "get") == ["fields"])
        #expect(names("/v1/orders", "delete") == [])
        #expect(names("/v1/orders", "post") == [])
        #expect(names("/v1/orders?alt=media", "get") == ["Range"])
    }

    @Test(arguments: [
        (name: "HttpBody", schema: #"{"type": "object", "properties": {"contentType": {"type": "string"}, "data": {"type": "string"}}}"#, isRaw: true),
        (name: "Note", schema: #"{"type": "object", "properties": {"contentType": {"type": "string"}, "data": {"type": "string"}}}"#, isRaw: false),
        (name: "HttpBody", schema: #"{"type": "string"}"#, isRaw: false),
    ])
    func `only an HttpBody with a type and data is bytes`(name: String, schema: String, isRaw: Bool) throws {
        let operation = try Self.operation(
            #"{"id": "send", "httpMethod": "POST", "path": "v1/orders", "request": {"$ref": "\#(name)"}, "response": {"$ref": "\#(name)"}}"#,
            #"{"\#(name)": \#(schema)}"#
        )
        #expect((operation["requestBody"]?["content"]?["application/octet-stream"] != nil) == isRaw)
        #expect((operation["responses"]?["200"]?["content"]?["application/octet-stream"] != nil) == isRaw)
    }

    @Test
    func `a resumable upload states the type and the length of what follows`() throws {
        let written = try Self.written(
            #"""
            "methods": {"insert": {"id": "shop.insert", "httpMethod": "POST", "path": "v1/orders",
                "mediaUpload": {"protocols": {"resumable": {"path": "/upload/v1/orders"}}}}}
            """#
        )
        let expected = try `Google Discovery Tests`.value(
            #"""
            [{"name": "uploadType", "in": "query", "description": "The upload protocol: resumable.", "required": true,
              "schema": {"type": "string", "const": "resumable"}},
             {"name": "X-Upload-Content-Type", "in": "header", "schema": {"type": "string"}},
             {"name": "X-Upload-Content-Length", "in": "header", "schema": {"type": "integer", "format": "int64"}}]
            """#
        )
        #expect(written["paths"]?["/upload/v1/orders"]?["post"]?["parameters"] == expected)
    }

    @Test(arguments: [
        (description: "A base64url encoded string.", format: "base64url"),
        (description: "Encoded with URL-safe Base64 (RFC 4648 section 5).", format: "base64url"),
        (description: "The bytes.", format: "byte"),
    ])
    func `bytes are base64url where the description says so`(description: String, format: String) throws {
        let written = try Self.written(
            #""schemas": {"Part": {"type": "object", "properties": {"data": {"type": "string", "format": "byte", "description": "\#(description)"}}}}"#
        )
        #expect(written["components"]?["schemas"]?["Part"]?["properties"]?["data"]?["format"]?.string == format)
    }

    @Test(arguments: [
        (accept: #"["message/*"]"#, typed: true),
        (accept: #"["*/*"]"#, typed: true),
        (accept: #"["video/*", "application/octet-stream"]"#, typed: false),
    ])
    func `an upload states its media type where the method refuses bytes of no type`(accept: String, typed: Bool) throws {
        let written = try Self.written(
            #"""
            "methods": {"call": {"id": "shop.orders.insert", "httpMethod": "POST", "path": "v1/orders", "supportsMediaUpload": true,
              "mediaUpload": {"accept": \#(accept), "protocols": {"simple": {"path": "/upload/v1/orders"}}}}}
            """#
        )
        let content = written["paths"]?["/upload/v1/orders"]?["post"]?["requestBody"]?["content"]
        #expect(content?["application/octet-stream"] != nil)
        #expect((content?["text/plain"] != nil) == typed)
    }
}
