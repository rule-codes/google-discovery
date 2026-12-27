import Google_Discovery
import OpenAPI_Interface
import Testing

@Suite struct `Google.Discovery.Template Tests` {}

extension `Google.Discovery.Template Tests` {

    static func method(_ word: String, _ path: String, _ parameters: [(name: String, pattern: String?)]) -> String {
        let written = parameters.map { name, pattern in
            let pattern = pattern.map { #", "pattern": "\#($0)""# } ?? ""
            return #""\#(name)": {"type": "string", "location": "path", "description": "The \#(name)."\#(pattern)}"#
        }
        return #""\#(word)": {"id": "shop.\#(word)", "httpMethod": "GET", "path": "\#(path)", "#
            + #""parameters": {\#(written.joined(separator: ", "))}}"#
    }

    static func parameters(_ methods: String..., at path: String) throws -> [OpenAPI.Parameter] {
        let document = try OpenAPI.Document(try `Google Discovery Tests`.document("{\(methods.joined(separator: ", "))}"))
        return try `Google Discovery Tests`.parameters(document, at: path)
    }

    @Test(arguments: [
        (collection: "companies", id: "company_id"),
        (collection: "addresses", id: "address_id"),
        (collection: "boxes", id: "box_id"),
        (collection: "branches", id: "branch_id"),
        (collection: "dishes", id: "dish_id"),
        (collection: "orders", id: "order_id"),
        (collection: "series", id: "series_id"),
        (collection: "access", id: "access_id"),
        (collection: "media", id: "media_id"),
    ])
    func `an id is named after one of its collection`(collection: String, id: String) throws {
        let method = Self.method("get", "v1/{+name}", [(name: "name", pattern: "^\(collection)/[^/]+$")])
        #expect(try Self.parameters(method, at: "/v1/\(collection)/{\(id)}").map(\.name) == [id])
    }

    @Test(arguments: ["^$", "^(a|b)$", "^[^/]+x$", "^[^/]+", "[^/]+$"])
    func `a pattern that is not a path of words and ids leaves the parameter reserved`(pattern: String) throws {
        let parameters = try Self.parameters(
            Self.method("get", "v1/{+name}", [(name: "name", pattern: pattern)]),
            at: "/v1/{name}"
        )
        #expect(parameters.map(\.name) == ["name"])
        #expect(parameters.first?.reserved == true)
    }

    @Test
    func `the last id of a reserved path carries the description`() throws {
        let method = Self.method("get", "v1/{+name}", [(name: "name", pattern: "^shops/[^/]+/orders/[^/]+$")])
        let parameters = try Self.parameters(method, at: "/v1/shops/{shop_id}/orders/{order_id}")
        #expect(parameters.map(\.description) == [nil, "The name."])
    }

    @Test
    func `an id whose name is taken in the path gets a number`() throws {
        let later = Self.method(
            "get",
            "v1/{+name}/copies/{shop_id}",
            [(name: "name", pattern: "^shops/[^/]+$"), (name: "shop_id", pattern: nil)]
        )
        #expect(try Self.parameters(later, at: "/v1/shops/{shop_2_id}/copies/{shop_id}").map(\.name) == ["shop_2_id", "shop_id"])
        let earlier = Self.method(
            "get",
            "v1/shops/{shopsId}/{+name}",
            [(name: "shopsId", pattern: nil), (name: "name", pattern: "^shops/[^/]+$")]
        )
        #expect(try Self.parameters(earlier, at: "/v1/shops/{shop_id}/shops/{shop_2_id}").map(\.name) == ["shop_id", "shop_2_id"])
    }

    @Test
    func `an id keeps its plural name where the singular is taken`() throws {
        let method = Self.method(
            "get",
            "v1/shops/{shopsId}/copies/{shop_id}",
            [(name: "shopsId", pattern: nil), (name: "shop_id", pattern: nil)]
        )
        #expect(try Self.parameters(method, at: "/v1/shops/{shopsId}/copies/{shop_id}").map(\.name) == ["shopsId", "shop_id"])
    }

    @Test
    func `the first method that names a place names it for all`() throws {
        let first = Self.method("first", "v1/shops/{shopId}", [(name: "shopId", pattern: nil)])
        let second = Self.method("second", "v1/shops/{id}/orders", [(name: "id", pattern: nil)])
        let shown = Self.method("shown", "v1/{+name}:show", [(name: "name", pattern: "^shops/[^/]+$")])
        #expect(try Self.parameters(first, second, shown, at: "/v1/shops/{shopId}:show").map(\.name) == ["shopId"])
    }

    @Test
    func `a name holds only below the same collections, whatever the ids between them are called`() throws {
        let told = Self.method(
            "told",
            "v1/shops/{shopKey}/orders/{orderKey}",
            [(name: "shopKey", pattern: nil), (name: "orderKey", pattern: nil)]
        )
        let other = Self.method("other", "v1/{+name}:show", [(name: "name", pattern: "^carts/[^/]+$")])
        #expect(try Self.parameters(told, other, at: "/v1/carts/{cart_id}:show").map(\.name) == ["cart_id"])
        let same = Self.method(
            "same",
            "v1/shops/{shop}/{+name}:show",
            [(name: "shop", pattern: nil), (name: "name", pattern: "^orders/[^/]+$")]
        )
        #expect(try Self.parameters(told, same, at: "/v1/shops/{shop}/orders/{orderKey}:show").map(\.name) == ["shop", "orderKey"])
    }
}
