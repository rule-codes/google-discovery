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
        if method.download, method.response != nil { try addDownload(method, operation, at: key, to: &paths) }
        if let simple = method.upload?.simple { try addSimpleUpload(method, operation, simple, at: key, places: places, to: &paths) }
        if let resumable = method.upload?.resumable {
            try addResumableUpload(method, operation, resumable, at: key, places: places, to: &paths)
        }
    }

    static var bytes: JSON_Schema {
        .object(JSON_Schema.Object([.type(.one(.string)), .format("binary")]))
    }

    static func insert(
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

    static func reference(_ name: String) -> JSON_Schema {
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
