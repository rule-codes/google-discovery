#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Google_Discovery
    import Testing

    extension Allocations {

        // CEILING: Four methods and an upload are written in no more allocations than when the paths were changed in place.
        @Test
        func `OpenAPI.Document.init(_:) with plain, reserved and expanded paths and an upload`() throws {
            let text = #"""
                {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
                 "rootUrl": "https://shop.googleapis.com/",
                 "methods": {
                    "list": {"id": "shop.orders.list", "httpMethod": "GET", "path": "v1/shops/{shopsId}/orders",
                             "parameters": {"shopsId": {"type": "string", "location": "path"}}},
                    "get": {"id": "shop.orders.get", "httpMethod": "GET", "path": "v1/{+name}",
                            "parameters": {"name": {"type": "string", "location": "path", "pattern": "^shops/[^/]+/orders/[^/]+$"}}},
                    "show": {"id": "shop.orders.show", "httpMethod": "GET", "path": "v1/{+name}:show",
                             "parameters": {"name": {"type": "string", "location": "path"}}},
                    "insert": {"id": "shop.orders.insert", "httpMethod": "POST", "path": "v1/orders",
                               "mediaUpload": {"protocols": {"resumable": {"path": "/upload/v1/orders"}}}}}}
                """#
            let discovery = try Google.Discovery.Document(try IETF.RFC.`8259`.Decode.parse(text.utf8.map { Byte($0) }))
            Self.record("OpenAPI.Document.init(_:)", expected: 241) {
                do throws(OpenAPI.Error) {
                    Benchmark.consume(try OpenAPI.Document(discovery))
                } catch {
                    Issue.record(error)
                }
            }
        }
    }
#endif
