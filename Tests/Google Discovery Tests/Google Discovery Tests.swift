import Google_Discovery
import IETF_RFC_6570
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

    static let download = #"""
        "get": {"id": "shop.orders.get", "httpMethod": "GET", "path": "shop/v1/orders/{id}",
                "parameters": {"id": {"type": "string", "location": "path", "required": true}},
                "supportsMediaDownload": true, "response": {"$ref": "Order"}}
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
        #expect(discovery.allMethods.first?.upload?.resumable?.path.value == "/resumable/upload/shop/v1/orders")
    }

    @Test
    func `the uploads of a method with a verb stand under their word with that verb`() throws {
        let verb =
            #""insert": {"id": "shop.orders.take", "httpMethod": "POST", "path": "shop/v1/orders:take", "#
            + #""mediaUpload": {"protocols": {"simple": {"path": "/upload/shop/v1/orders:take"}, "#
            + #""resumable": {"path": "/resumable/upload/shop/v1/orders:take"}}}}"#
        let document = try OpenAPI.Document(try Self.document("{\(verb)}"))
        let root = try #require(OpenAPI.Path("/shop/v1"))
        var profile = OpenAPI.Generator.Profile(namespace: "Shop", root: root)
        profile.spelling = .init(verb: ":")
        let output = try OpenAPI.Generator(document, profile: profile).output()
        #expect(output.record.operations["POST /upload/shop/v1/orders:take"] == "orders.upload.take(_:)")
        #expect(output.record.operations["POST /resumable/upload/shop/v1/orders:take"] != nil)
    }

    @Test
    func `the send of an upload whose words are not in its path stands below the version`() throws {
        let method =
            #""upload": {"id": "shop.media.upload", "httpMethod": "POST", "path": "v1/files", "#
            + #""mediaUpload": {"protocols": {"resumable": {"path": "/resumable/upload/v1/files"}}}}"#
        let document = try OpenAPI.Document(try Self.document("{\(method)}"))
        #expect(document.paths?.items["/v1/resumable/media/upload:send"] != nil)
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
    func `an id told apart from a pattern takes the name another method uses at its place`() throws {
        let plain =
            #""get": {"id": "shop.orders.get", "httpMethod": "GET", "path": "v1/shops/{shopId}/orders/{orderId}", "#
            + #""parameters": {"shopId": {"type": "string", "location": "path", "required": true}, "#
            + #""orderId": {"type": "string", "location": "path", "required": true, "pattern": "^[^/]+$"}}}"#
        let shown =
            #""show": {"id": "shop.orders.show", "httpMethod": "GET", "path": "v1/{+resource}:show", "#
            + #""parameters": {"resource": {"type": "string", "location": "path", "required": true, "#
            + #""pattern": "^shops/[^/]+/orders/[^/]+$"}}}"#
        let document = try OpenAPI.Document(try Self.document("{\(plain), \(shown)}"))
        let parameters = try Self.parameters(document, at: "/v1/shops/{shopId}/orders/{orderId}:show")
        #expect(parameters.map(\.name) == ["shopId", "orderId"])
    }

    @Test
    func `an id named after its plural collection takes the singular name, at every method`() throws {
        let told =
            #""get": {"id": "shop.orders.get", "httpMethod": "GET", "path": "v1/shops/{shopsId}/timeSeries/{timeSeriesId}", "#
            + #""parameters": {"shopsId": {"type": "string", "location": "path", "required": true}, "#
            + #""timeSeriesId": {"type": "string", "location": "path", "required": true}}}"#
        let shown =
            #""show": {"id": "shop.orders.show", "httpMethod": "GET", "path": "v1/{+resource}:show", "#
            + #""parameters": {"resource": {"type": "string", "location": "path", "required": true, "#
            + #""pattern": "^shops/[^/]+/timeSeries/[^/]+$"}}}"#
        let document = try OpenAPI.Document(try Self.document("{\(told), \(shown)}"))
        let parameters = try Self.parameters(document, at: "/v1/shops/{shop_id}/timeSeries/{timeSeriesId}:show")
        #expect(parameters.map(\.name) == ["shop_id", "timeSeriesId"])
    }

    @Test(arguments: ["GoogleApiHttpBody", "Carrier"])
    func `an HttpBody, alone or carried by the request, is sent and received as bytes`(request: String) throws {
        let value = try Self.value(
            """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/", "servicePath": "",
             "resources": {"orders": {"methods": {"invoke": {
                "id": "shop.orders.invoke", "httpMethod": "POST", "path": "v1/orders",
                "request": {"$ref": "\(request)"}, "response": {"$ref": "GoogleApiHttpBody"}}}}},
             "schemas": {
                "Carrier": {"type": "object", "properties": {"model": {"type": "string"}, "httpBody": {"$ref": "GoogleApiHttpBody"}}},
                "GoogleApiHttpBody": {"type": "object", "properties": {"contentType": {"type": "string"}, "data": {"type": "string"}}}}}
            """
        )
        let document = try OpenAPI.Document(try Google.Discovery.Document(value))
        let operation = try #require(document.value["paths"]?["/v1/orders"]?["post"])
        #expect(operation["requestBody"]?["content"]?["application/octet-stream"]?["schema"]?["format"] == "binary")
        #expect(operation["requestBody"]?["content"]?["application/json"]?["schema"]?["format"] == "binary")
        #expect(operation["responses"]?["200"]?["content"]?["application/octet-stream"]?["schema"]?["format"] == "binary")
        #expect((operation["parameters"]?.array?.compactMap { $0["name"]?.string } ?? []) == (request == "Carrier" ? ["model"] : []))
    }

    @Test
    func `the address a resumable send stands under holds no parameter`() throws {
        let method =
            #""insert": {"id": "shop.orders.insert", "httpMethod": "POST", "path": "shops/{+shopId}/orders", "#
            + #""parameters": {"shopId": {"type": "string", "location": "path", "required": true, "pattern": "^[^/]+$"}}, "#
            + #""mediaUpload": {"accept": ["*/*"], "protocols": {"resumable": {"path": "/resumable/upload/shops/{+shopId}/orders"}}}}"#
        let document = try OpenAPI.Document(try Self.document("{\(method)}"))
        #expect(document.paths?.items["/shops/resumable/orders:send"]?.operations[.put] != nil)
    }

    @Test(
        arguments: [
            (path: "v1/{+name}", pattern: "^[^/]+/[^/]+/sinks/[^/]+$", written: "/v1/{parent_type}/{parent_id}/sinks/{sink_id}"),
            (path: "v1/{+name}/sinks", pattern: "^[^/]+/[^/]+$", written: "/v1/{parent_type}/{parent_id}/sinks"),
            (path: "v1/{+name}", pattern: "^[^/]+/[^/]+$", written: "/v1/{name}/{name_2}"),
        ]
    )
    func `two words before the first collection name a parent of any kind`(path: String, pattern: String, written: String) throws {
        let document = try OpenAPI.Document(try Self.document(Self.method("GET", path, pattern)))
        let names = written.split(separator: "/").filter { $0.hasPrefix("{") }.map { String($0.dropFirst().dropLast()) }
        #expect(try Self.parameters(document, at: written).map(\.name) == names)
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
    func `a method that answers with media too has a second call that asks for the bytes`() throws {
        let document = try OpenAPI.Document(try Self.document("{\(Self.download)}"))
        let root = try #require(OpenAPI.Path("/shop/v1"))
        let output = try OpenAPI.Generator(document, profile: .init(namespace: "Shop", root: root)).output()
        let sources = output.types.map(\.element) + output.contracts.map(\.element)
        #expect(output.record.operations["GET /shop/v1/orders/{id}"] == "orders.get(id:)")
        #expect(output.record.operations["GET /shop/v1/orders/{id}?alt=media"] == "orders.download.media(id:_:)")
        #expect(sources.joined().contains("HTTP.Query.Pair(\"alt\", \"media\")"))
        #expect(output.gaps.isEmpty)
    }

    @Test
    func `a resumable upload starts a session and sends to the address it gives`() throws {
        let any = Self.insert.replacing("image/png", with: "*/*")
        let document = try OpenAPI.Document(try Self.document("{\(any)}"))
        let root = try #require(OpenAPI.Path("/shop/v1"))
        let profile = OpenAPI.Generator.Profile(namespace: "Shop", root: root, spelling: .init(verb: ":"))
        let output = try OpenAPI.Generator(document, profile: profile).output()
        let sources = (output.types.map(\.element) + output.contracts.map(\.element)).joined()
        #expect(output.record.operations["POST /resumable/upload/shop/v1/orders"] == "orders.resumable.create(_:_:)")
        #expect(output.record.operations["PUT /shop/v1/resumable/orders:send"] != nil)
        #expect(sources.contains("case status308"))
        #expect(sources.contains("HTTP.Body.Media"))
        #expect(output.gaps.isEmpty)
    }

    @Test
    func `a simple upload that takes parts has an operation that sends the request and the media as one`() throws {
        let document = try OpenAPI.Document(try Self.document("{\(Self.insert)}"))
        let root = try #require(OpenAPI.Path("/shop/v1"))
        let output = try OpenAPI.Generator(document, profile: .init(namespace: "Shop", root: root)).output()
        let sources = (output.types.map(\.element) + output.contracts.map(\.element)).joined()
        #expect(output.record.operations["POST /upload/shop/v1/orders?uploadType=multipart"] == "orders.upload.multipart(_:)")
        #expect(sources.contains("HTTP.Query.Pair(\"uploadType\", \"multipart\")"))
        #expect(sources.contains("HTTP.Body.Multipart.Related<Shop.Order>"))
        #expect(output.gaps.isEmpty)
    }

    @Test
    func `an upload in parts takes the parameters of its upload address`() throws {
        let nested = Self.insert
            .replacing("shop/v1/orders", with: "shop/v1/{shop}/orders")
            .replacing(
                #""request":"#,
                with: #""parameters": {"shop": {"type": "string", "location": "path", "required": true}}, "request":"#
            )
        let document = try OpenAPI.Document(try Self.document("{\(nested)}"))
        let item = try #require(document.paths?.items["/upload/shop/v1/{shop}/orders?uploadType=multipart"])
        #expect(item.operations[.post]?.parameters?.count == 1)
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

    static func record(
        _ name: String,
        _ root: String,
        _ resources: String
    ) throws -> OpenAPI.Map<String> {
        let text = """
            {"kind": "discovery#restDescription", "name": "\(name)", "version": "v1", "title": "\(name)",
             "rootUrl": "https://\(name).googleapis.com/", "servicePath": "", "resources": \(resources),
             "schemas": {
                "Topic": {"type": "object", "properties": {"name": {"type": "string"}}},
                "Page": {"type": "object", "properties": {
                    "items": {"type": "array", "items": {"$ref": "Topic"}}, "nextPageToken": {"type": "string"}}}}}
            """
        let document = try OpenAPI.Document(try Google.Discovery.Document(try value(text)))
        let profile = OpenAPI.Generator.Profile(
            namespace: "Shop",
            root: try #require(OpenAPI.Path(root)),
            spelling: .init(verb: ":")
        )
        return try OpenAPI.Generator(document, profile: profile).output().record.operations
    }

    @Test
    func `Pub-Sub's list is list, its get is get and its publish keeps its name`() throws {
        let parent = #""parameters": {"project": {"type": "string", "location": "path", "required": true, "pattern": "^projects/[^/]+$"}}"#
        let topic = #""parameters": {"topic": {"type": "string", "location": "path", "required": true, "pattern": "^projects/[^/]+/topics/[^/]+$"}}"#
        let record = try Self.record(
            "pubsub",
            "/v1",
            #"""
            {"projects": {"resources": {"topics": {"methods": {
                "list": {"id": "pubsub.projects.topics.list", "httpMethod": "GET", "path": "v1/{+project}/topics",
                         \#(parent), "response": {"$ref": "Page"}},
                "get": {"id": "pubsub.projects.topics.get", "httpMethod": "GET", "path": "v1/{+topic}",
                        \#(topic), "response": {"$ref": "Topic"}},
                "publish": {"id": "pubsub.projects.topics.publish", "httpMethod": "POST", "path": "v1/{+topic}:publish",
                            \#(topic), "request": {"$ref": "Topic"}, "response": {"$ref": "Topic"}}}}}}}
            """#
        )
        #expect(record["GET /v1/projects/{project_id}/topics"] == "projects.topics.list(projectId:)")
        #expect(record["GET /v1/projects/{project_id}/topics/{topic_id}"] == "projects.topics.get(projectId:topicId:)")
        #expect(record["POST /v1/projects/{project_id}/topics/{topic_id}:publish"] == "projects.topics.publish(projectId:topicId:_:)")
    }

    @Test
    func `YouTube's list is list, its getRating is a get under its word and its update replaces`() throws {
        let record = try Self.record(
            "youtube",
            "/youtube/v3",
            #"""
            {"videos": {"methods": {
                "list": {"id": "youtube.videos.list", "httpMethod": "GET", "path": "youtube/v3/videos",
                         "response": {"$ref": "Topic"}},
                "getRating": {"id": "youtube.videos.getRating", "httpMethod": "GET",
                              "path": "youtube/v3/videos/getRating", "response": {"$ref": "Page"}},
                "update": {"id": "youtube.videos.update", "httpMethod": "PUT", "path": "youtube/v3/videos",
                           "request": {"$ref": "Topic"}, "response": {"$ref": "Topic"}}}}}
            """#
        )
        #expect(record["GET /youtube/v3/videos"] == "videos.list()")
        #expect(record["GET /youtube/v3/videos/getRating"] == "videos.getRating.get()")
        #expect(record["PUT /youtube/v3/videos"] == "videos.replace(_:)")
    }

    @Test(arguments: [
        (schema: #"{"id": "Empty", "type": "object", "properties": {}}"#, holds: false),
        (schema: #"{"id": "Empty", "type": "object", "properties": {"id": {"type": "string"}}}"#, holds: true),
    ])
    func `a reply of Google's empty message is a reply without a body`(schema: String, holds: Bool) throws {
        let value = try Self.value(
            """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/", "servicePath": "",
             "resources": {"orders": {"methods": {"delete": {
                "id": "shop.orders.delete", "httpMethod": "DELETE", "path": "v1/orders", "response": {"$ref": "Empty"}}}}},
             "schemas": {"Empty": \(schema)}}
            """
        )
        let document = try OpenAPI.Document(try Google.Discovery.Document(value))
        let reply = document.value["paths"]?["/v1/orders"]?["delete"]?["responses"]?["200"]
        #expect(reply != nil)
        #expect((reply?["content"] != nil) == holds)
    }

    @Test
    func `a property that Google calls required is so in a message that is only a request`() throws {
        let value = try Self.value(
            """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/", "servicePath": "",
             "resources": {"orders": {"methods": {
                "update": {"id": "shop.orders.update", "httpMethod": "PUT", "path": "v1/order",
                           "request": {"$ref": "UpdateRequest"}, "response": {"$ref": "Order"}},
                "create": {"id": "shop.orders.create", "httpMethod": "POST", "path": "v1/order",
                           "request": {"$ref": "Order"}, "response": {"$ref": "Order"}}}}},
             "schemas": {
                "UpdateRequest": {"id": "UpdateRequest", "type": "object", "properties": {
                    "order": {"$ref": "Order", "description": "Required. The order."},
                    "mask": {"type": "string", "description": "REQUIRED: The fields."},
                    "note": {"type": "string", "description": "Optional. Required only in May."}}},
                "Order": {"id": "Order", "type": "object", "properties": {
                    "id": {"type": "string", "description": "Required. The name."}}}}}
            """
        )
        let schemas = try OpenAPI.Document(try Google.Discovery.Document(value)).value["components"]?["schemas"]
        #expect(schemas?["UpdateRequest"]?["required"]?.array?.compactMap(\.string) == ["order", "mask"])
        #expect(schemas?["Order"] != nil)
        #expect(schemas?["Order"]?["required"] == nil)
    }

    @Test
    func `a document that is not a discovery document is refused`() throws {
        let value = try Self.value(#"{"kind": "discovery#directoryList"}"#)
        #expect(throws: OpenAPI.Error.self) { try Google.Discovery.Document(value) }
    }

    @Test
    func `a document's revision, link, parameters, methods, enumerations and maps are written`() throws {
        let value = try Self.value(
            """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop", "revision": "20260101",
             "rootUrl": "https://shop.googleapis.com/", "documentationLink": "https://cloud.google.com/shop",
             "parameters": {"alt": {"type": "string", "location": "query"}},
             "methods": {"put": {"id": "shop.put", "httpMethod": "PUT", "path": "v1/shops/{shop}",
                "parameters": {"shop": {"type": "string", "location": "path", "required": true}},
                "mediaUpload": {"protocols": {"simple": {"path": "/upload/v1/shops/{shop}"}}}}},
             "schemas": {"Order": {"type": "object", "properties": {"state": {"type": "string", "enum": ["OPEN"]}},
                "additionalProperties": {"type": "string"}}}}
            """
        )
        let discovery = try Google.Discovery.Document(value)
        #expect(discovery.allMethods.map(\.identifier) == ["shop.put"])
        let document = try OpenAPI.Document(discovery)
        #expect(document.value["x-google-revision"] == "20260101")
        #expect(document.value["externalDocs"]?["url"] == "https://cloud.google.com/shop")
        #expect(document.components?.parameters?.names == ["alt"])
        #expect(document.value["paths"]?["/upload/v1/shops/{shop}"]?["put"]?["parameters"]?.array?.count == 2)
        let order = try #require(document.components?.schemas?["Order"]).value
        #expect(order["properties"]?["state"]?["enum"] == ["OPEN"])
        #expect(order["additionalProperties"]?["type"] == "string")
    }
}
