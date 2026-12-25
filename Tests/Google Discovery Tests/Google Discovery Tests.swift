import Google_Discovery
import OpenAPI_Interface
import Testing

@Suite struct `Google Discovery Tests` {}

extension `Google Discovery Tests` {

    static func value(_ text: String) throws -> IETF.RFC.`8259`.Value {
        try IETF.RFC.`8259`.Decode.parse(text.utf8.map { Byte($0) })
    }

    static func document(_ methods: String) throws -> Google.Discovery.Document {
        let text = """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/", "servicePath": "",
             "auth": {"oauth2": {"scopes": {"https://www.googleapis.com/auth/shop": {"description": "Manage"}}}},
             "resources": {"orders": {"methods": \(methods)}},
             "schemas": {"Order": {"type": "object", "properties": {
                "id": {"type": "string"},
                "count": {"type": "integer", "format": "uint32", "default": "5", "minimum": "0"}}}}}
            """
        return try Google.Discovery.Document(try value(text))
    }

    static let get = #"""
        "get": {"id": "shop.orders.get", "httpMethod": "GET", "path": "shop/v1/orders/{id}",
                "parameters": {"id": {"type": "string", "location": "path", "required": true},
                               "part": {"type": "string", "location": "query", "repeated": true}},
                "scopes": ["https://www.googleapis.com/auth/shop"], "response": {"$ref": "Order"}}
        """#

    static let insert = #"""
        "insert": {"id": "shop.orders.insert", "httpMethod": "POST", "path": "shop/v1/orders",
                   "request": {"$ref": "Order"}, "response": {"$ref": "Order"},
                   "mediaUpload": {"accept": ["image/png"], "maxSize": "1024", "protocols": {
                       "simple": {"path": "/upload/shop/v1/orders", "multipart": true},
                       "resumable": {"path": "/resumable/upload/shop/v1/orders", "multipart": true}}}}
        """#
}

extension `Google Discovery Tests` {

    @Test
    func `a method is one operation with its parameters, scopes and reply`() throws {
        let document = try OpenAPI.Document(try Self.document("{\(Self.get)}"))
        let operation = try #require(document.paths?.items["/shop/v1/orders/{id}"]?.operations[.get])
        #expect(operation.identifier == "shop.orders.get")
        #expect(operation.security == [["oauth2": ["https://www.googleapis.com/auth/shop"]]])
        #expect(operation.parameters?.count == 2)
        #expect(document.components?.schemas?.names == ["Order"])
        #expect(document.servers?.first?.template == "https://shop.googleapis.com/")
    }

    @Test
    func `the numbers that discovery writes as strings become numbers`() throws {
        let document = try OpenAPI.Document(try Self.document("{\(Self.get)}"))
        let count = try #require(document.components?.schemas?["Order"]).value["properties"]?["count"]
        #expect(count?["default"] == 5)
        #expect(count?["minimum"] == 0)
    }

    @Test
    func `a method that takes media has a second operation at the simple upload address`() throws {
        let discovery = try Self.document("{\(Self.insert)}")
        let document = try OpenAPI.Document(discovery)
        let item = try #require(document.paths?.items["/upload/shop/v1/orders"])
        #expect(item.operations[.post]?.identifier == "shop.orders.insert.upload")
        #expect(document.paths?.items["/shop/v1/orders"]?.operations[.post]?.identifier == "shop.orders.insert")
        #expect(discovery.allMethods.first?.upload?.resumable?.path == "/resumable/upload/shop/v1/orders")
    }

    static func method(_ verb: String, _ path: String, _ pattern: String) -> String {
        #"{"get": {"id": "shop.orders.get", "httpMethod": "\#(verb)", "path": "\#(path)", "#
            + #""parameters": {"name": {"type": "string", "location": "path", "required": true, "pattern": "\#(pattern)"}}}}"#
    }

    static func parameters(_ document: OpenAPI.Document, at path: String) throws -> [OpenAPI.Parameter] {
        let operation = try #require(document.paths?.items[path]?.operations[.get])
        return (operation.parameters ?? []).compactMap { component in
            guard case .inline(let parameter) = component else { return nil }
            return parameter
        }
    }

    @Test
    func `a reserved path with a fixed pattern is written as the address Google documents`() throws {
        let method = Self.method("GET", "v1/{+name}:show", "^projects/[^/]+/topics/[^/]+$")
        let document = try OpenAPI.Document(try Self.document(method))
        let parameters = try Self.parameters(document, at: "/v1/projects/{project_id}/topics/{topic_id}:show")
        #expect(parameters.map(\.name) == ["project_id", "topic_id"])
        #expect(parameters.allSatisfy { $0.reserved != true })
    }

    @Test
    func `the part of a pattern that may hold slashes keeps its name and is marked reserved`() throws {
        let method = Self.method("GET", "v1/{+name}", "^projects/[^/]+/documents/.*$")
        let document = try OpenAPI.Document(try Self.document(method))
        let parameters = try Self.parameters(document, at: "/v1/projects/{project_id}/documents/{name}")
        #expect(parameters.map { $0.reserved == true } == [false, true])
    }

    @Test
    func `a reserved path without a pattern keeps its parameter and marks it reserved`() throws {
        let method = Self.method("GET", "v1/{+name}:show", "[a-z]+")
        let document = try OpenAPI.Document(try Self.document(method))
        let parameters = try Self.parameters(document, at: "/v1/{name}:show")
        #expect(parameters.map(\.name) == ["name"])
        #expect(parameters.first?.reserved == true)
    }

    @Test
    func `the generator writes every method, the upload below its own`() throws {
        let document = try OpenAPI.Document(try Self.document("{\(Self.get), \(Self.insert)}"))
        let root = try #require(OpenAPI.Path("/shop/v1"))
        let output = try OpenAPI.Generator(document, profile: .init(namespace: "Shop", root: root)).output()
        #expect(output.record.operations["GET /shop/v1/orders/{id}"] == "orders.get(id:_:)")
        #expect(output.record.operations["POST /shop/v1/orders"] == "orders.create(_:)")
        #expect(output.record.operations["POST /upload/shop/v1/orders"] == "orders.upload.create(_:)")
        #expect(output.gaps.isEmpty)
    }

    @Test
    func `the route of a simple upload sends uploadType itself`() throws {
        let document = try OpenAPI.Document(try Self.document("{\(Self.insert)}"))
        let root = try #require(OpenAPI.Path("/shop/v1"))
        let output = try OpenAPI.Generator(document, profile: .init(namespace: "Shop", root: root)).output()
        let sources = output.types.map(\.element) + output.contracts.map(\.element)
        #expect(sources.joined().contains("HTTP.Query.Pair(\"uploadType\", \"media\")"))
        #expect(!sources.joined().contains("var uploadType"))
        #expect(OpenAPI.Generator.Coverage(output, sources: sources).isComplete)
    }

    @Test
    func `a document that is not a discovery document is refused`() throws {
        let value = try Self.value(#"{"kind": "discovery#directoryList"}"#)
        #expect(throws: OpenAPI.Error.self) { try Google.Discovery.Document(value) }
    }
}
