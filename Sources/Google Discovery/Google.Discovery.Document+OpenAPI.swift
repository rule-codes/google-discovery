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
        let method = selecting(method)
        let template = try Google.Discovery.Template(method.path, method.parameters, places: places)
        let key = template.key
        let raw = method.request.flatMap(rawBody)
        let queried = try (raw ?? []).map { name, schema throws(OpenAPI.Error) in
            try OpenAPI.Parameter(Google.Discovery.Parameter(schema, place: .query), named: name)
        }
        let parameters = (template.parameters + queried).map { OpenAPI.Component<OpenAPI.Parameter>.inline($0) }
        let operation = OpenAPI.Operation(
            description: method.description,
            identifier: method.identifier,
            parameters: parameters.isEmpty ? nil : parameters,
            body: method.request.map { name in
                .inline(
                    .init(
                        content: raw == nil ? ["application/json": .init(schema: Self.reference(name))] : Self.media(any: true),
                        required: true
                    )
                )
            },
            responses: responses(method),
            deprecated: method.deprecated ? true : nil,
            security: method.scopes.isEmpty ? nil : method.scopes.map { scope in ["oauth2": [scope]] },
            extensions: method.method == .get ? ["x-lists": .bool(method.lists)] : [:]
        )
        try Self.insert(operation, method.method, at: key, to: &paths)
        if method.download, method.response != nil { try addDownload(method, operation, at: key, to: &paths) }
        if let simple = method.upload?.simple {
            try addSimpleUpload(method, operation, simple, at: key, places: places, to: &paths)
            if simple.multipart, raw == nil, let request = method.request {
                try addMultipartUpload(method, operation, simple, sending: request, at: key, places: places, to: &paths)
            }
        }
        if let resumable = method.upload?.resumable {
            try addResumableUpload(method, operation, resumable, at: key, places: places, to: &paths)
        }
    }

    private func selecting(_ method: Google.Discovery.Method) -> Google.Discovery.Method {
        guard let fields = parameters["fields"], method.parameters["fields"] == nil,
            let name = method.response, !isEmpty(name), !isRaw(name)
        else { return method }
        var method = method
        method.parameters["fields"] = fields
        return method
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
        if let name = method.response, !isEmpty(name), !isRaw(name) {
            content["application/json"] = .init(schema: Self.reference(name))
        }
        if method.download && method.response == nil || method.response.map(isRaw) == true {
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

    private func isRaw(_ name: String) -> Bool {
        guard name == "HttpBody" || name == "GoogleApiHttpBody" else { return false }
        guard case .object(let properties, _) = schemas[name]?.kind else { return false }
        return properties.names.contains("contentType") && properties.names.contains("data")
    }

    private func rawBody(_ name: String) -> [(String, Google.Discovery.Schema)]? {
        if isRaw(name) { return [] }
        guard case .object(let properties, _) = schemas[name]?.kind else { return nil }
        var holds = false
        var queried: [(String, Google.Discovery.Schema)] = []
        for (key, schema) in properties {
            if case .reference(let target) = schema.kind, isRaw(target) {
                holds = true
            } else if case .string = schema.kind {
                queried.append((key, schema))
            } else {
                return nil
            }
        }
        return holds ? queried : nil
    }

    private func isEmpty(_ name: String) -> Bool {
        guard name == "Empty" || name == "GoogleProtobufEmpty" else { return false }
        return schemas[name]?.kind == .object(properties: [:], additional: nil)
    }
}
