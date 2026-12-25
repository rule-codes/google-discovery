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
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var reserved: Set<String> = []
        let path = Self.path(method.path, reserved: &reserved)
        var parameters: [OpenAPI.Component<OpenAPI.Parameter>] = []
        for (name, parameter) in method.parameters {
            var written = try OpenAPI.Parameter(parameter, named: name)
            if reserved.contains(name) { written.reserved = true }
            parameters.append(.inline(written))
        }
        let operation = OpenAPI.Operation(
            description: method.description,
            identifier: method.identifier,
            parameters: parameters.isEmpty ? nil : parameters,
            body: method.request.map { name in
                .inline(.init(content: ["application/json": .init(schema: Self.reference(name))], required: true))
            },
            responses: responses(method),
            deprecated: method.deprecated ? true : nil,
            security: method.scopes.isEmpty ? nil : method.scopes.map { scope in ["oauth2": [scope]] }
        )
        try Self.insert(operation, method.method, at: path, to: &paths)
        guard let simple = method.upload?.simple else { return }
        var upload = operation
        upload.identifier = method.identifier + ".upload"
        upload.parameters = parameters + [.inline(Self.uploadType)]
        upload.body = .inline(
            .init(content: ["application/octet-stream": .init(schema: Self.bytes)], required: true)
        )
        upload.servers = [.init(template: root)]
        let address = Self.path(simple.path, reserved: &reserved)
        try Self.insert(upload, method.method, at: address, to: &paths)
        paths[address]?.extensions["x-place"] = .string(path + "/upload")
    }

    private static var uploadType: OpenAPI.Parameter {
        .init(
            name: "uploadType",
            place: .query,
            description: "The upload protocol: media.",
            required: true,
            schema: .object(JSON_Schema.Object([.type(.one(.string)), .enum(["media"])]))
        )
    }

    private static var bytes: JSON_Schema {
        .object(JSON_Schema.Object([.type(.one(.string)), .format("binary")]))
    }

    private static func insert(
        _ operation: OpenAPI.Operation,
        _ method: OpenAPI.Method,
        at path: String,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var item = paths[path] ?? OpenAPI.Item()
        guard item.operations[method] == nil else {
            throw .unexpected(.string(path), at: JSON_Schema.Location(["paths", "\(method)"]))
        }
        item.operations[method] = operation
        paths[path] = item
    }

    private static func path(_ text: String, reserved: inout Set<String>) -> String {
        var path = text.hasPrefix("/") ? text : "/" + text
        while let open = path.firstRange(of: "{+"), let close = path[open.upperBound...].firstIndex(of: "}") {
            reserved.insert(String(path[open.upperBound..<close]))
            path.replaceSubrange(open, with: "{")
        }
        return path
    }

    private static func reference(_ name: String) -> JSON_Schema {
        .object(JSON_Schema.Object([.ref(IETF.RFC.`3986`.URI(unchecked: "#/components/schemas/" + name))]))
    }

    private func responses(_ method: Google.Discovery.Method) -> OpenAPI.Responses {
        var content: OpenAPI.Map<OpenAPI.Media> = [:]
        if let name = method.response { content["application/json"] = .init(schema: Self.reference(name)) }
        if method.download, method.response == nil {
            content["application/octet-stream"] = .init(schema: Self.bytes)
        }
        let status = content.isEmpty ? "204" : "200"
        return .init([status: .inline(.init(description: "", content: content.isEmpty ? nil : content))])
    }
}
