extension Google.Discovery.Document {

    func address(_ text: String) throws(OpenAPI.Error) -> IETF.RFC.`3986`.URI {
        do throws(IETF.RFC.`3986`.Error) {
            return try IETF.RFC.`3986`.URI(text)
        } catch {
            throw .unexpected(.string(text), at: JSON_Schema.Location(["documentationLink"]))
        }
    }

    func add(
        _ method: Google.Discovery.Method,
        places: OpenAPI.Map<String>,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        let template = try Google.Discovery.Template(method.path, method.parameters, places: places)
        let key = template.key
        let parameters = template.parameters.map { OpenAPI.Component<OpenAPI.Parameter>.inline($0) }
        let operation = OpenAPI.Operation(
            description: method.description,
            identifier: method.identifier,
            parameters: parameters.isEmpty ? nil : parameters,
            body: method.request.map { name in
                .inline(.init(content: ["application/json": .init(schema: Self.reference(name))], required: true))
            },
            responses: responses(method),
            deprecated: method.deprecated ? true : nil,
            security: method.scopes.isEmpty ? nil : method.scopes.map { scope in ["oauth2": [scope]] },
            extensions: method.method == .get ? ["x-lists": .bool(method.lists)] : [:]
        )
        try Self.insert(operation, method.method, at: key, to: &paths)
        guard let simple = method.upload?.simple else { return }
        var upload = operation
        upload.identifier = method.identifier + ".upload"
        let simpleTemplate = try Google.Discovery.Template(simple.path, method.parameters, places: places)
        upload.parameters = simpleTemplate.parameters.map { .inline($0) } + [.inline(Self.uploadType)]
        upload.body = .inline(
            .init(content: ["application/octet-stream": .init(schema: Self.bytes)], required: true)
        )
        upload.servers = [.init(template: root)]
        let address = simpleTemplate.key
        try Self.insert(upload, method.method, at: address, to: &paths)
        paths[address]?.extensions["x-place"] = .string(key + "/upload")
    }

    private static var uploadType: OpenAPI.Parameter {
        .init(
            name: "uploadType",
            place: .query,
            description: "The upload protocol: media.",
            required: true,
            schema: .object(JSON_Schema.Object([.type(.one(.string)), .const("media")]))
        )
    }

    private static var bytes: JSON_Schema {
        .object(JSON_Schema.Object([.type(.one(.string)), .format("binary")]))
    }

    private static func insert(
        _ operation: OpenAPI.Operation,
        _ method: OpenAPI.Method,
        at key: String,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var item = paths[key] ?? OpenAPI.Item()
        guard item.operations[method] == nil else {
            throw .unexpected(.string(key), at: JSON_Schema.Location(["paths", "\(method)"]))
        }
        item.operations[method] = operation
        paths[key] = item
    }

    private static func reference(_ name: String) -> JSON_Schema {
        .object(JSON_Schema.Object([.ref(IETF.RFC.`3986`.URI(unchecked: "#/components/schemas/" + name))]))
    }

    private func responses(_ method: Google.Discovery.Method) -> OpenAPI.Responses {
        var content: OpenAPI.Map<OpenAPI.Media> = [:]
        if let name = method.response, !isEmpty(name) { content["application/json"] = .init(schema: Self.reference(name)) }
        if method.download, method.response == nil {
            content["application/octet-stream"] = .init(schema: Self.bytes)
        }
        let status = content.isEmpty && method.response == nil ? "204" : "200"
        return .init([status: .inline(.init(description: "", content: content.isEmpty ? nil : content))])
    }

    var asked: Set<String> {
        let methods = allMethods
        let shared = schemas.reduce(into: Set(methods.compactMap(\.response))) { $0.formUnion($1.element.references) }
        return Set(methods.compactMap(\.request)).subtracting(shared)
    }

    private func isEmpty(_ name: String) -> Bool {
        guard name == "Empty" || name == "GoogleProtobufEmpty" else { return false }
        return schemas[name]?.kind == .object(properties: [:], additional: nil)
    }
}
