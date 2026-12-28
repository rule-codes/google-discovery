import IETF_RFC_6570

extension Google.Discovery.Document {

    func addDownload(
        _ method: Google.Discovery.Method,
        _ operation: OpenAPI.Operation,
        at key: String,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var download = operation
        download.identifier = "media"
        download.extensions = [:]
        download.parameters =
            (operation.parameters ?? []).filter { component in
                guard case .inline(let parameter) = component else { return true }
                return parameter.name != "fields"
            } + [.inline(Self.header("Range", .string))]
        download.body = nil
        let whole = OpenAPI.Component<OpenAPI.Response>.inline(
            .init(description: "", content: ["application/octet-stream": .init(schema: Self.bytes)])
        )
        download.responses = .init(["200": whole, "206": whole])
        let address = key + "?alt=media"
        try Self.insert(download, method.method, at: address, to: &paths)
        paths[address]?.extensions["x-place"] = .string(Self.place("download", of: key))
    }

    func addSimpleUpload(
        _ method: Google.Discovery.Method,
        _ operation: OpenAPI.Operation,
        _ simple: Google.Discovery.Upload.Endpoint,
        at key: String,
        places: OpenAPI.Map<String>,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var upload = operation
        upload.identifier = method.identifier + ".upload"
        let template = try Google.Discovery.Template(simple.path, method.parameters, places: places)
        upload.parameters = template.parameters.map { .inline($0) } + [.inline(Self.uploadType("media"))]
        upload.body = .inline(.init(content: Self.media(method), required: true))
        upload.servers = [.init(template: root)]
        try Self.insert(upload, method.method, at: template.key, to: &paths)
        paths[template.key]?.extensions["x-place"] = .string(Self.place("upload", of: key))
    }

    func addMultipartUpload(
        _ method: Google.Discovery.Method,
        _ operation: OpenAPI.Operation,
        _ simple: Google.Discovery.Upload.Endpoint,
        sending request: String,
        at key: String,
        places: OpenAPI.Map<String>,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var upload = operation
        upload.identifier = "multipart"
        let template = try Google.Discovery.Template(simple.path, method.parameters, places: places)
        upload.parameters = template.parameters.map { .inline($0) }
        upload.body = .inline(.init(content: ["multipart/related": .init(schema: Self.related(request))], required: true))
        upload.servers = [.init(template: root)]
        let address = template.key + "?uploadType=multipart"
        try Self.insert(upload, method.method, at: address, to: &paths)
        paths[address]?.extensions["x-place"] = .string(Self.place("upload", of: key))
    }

    func addResumableUpload(
        _ method: Google.Discovery.Method,
        _ operation: OpenAPI.Operation,
        _ resumable: Google.Discovery.Upload.Endpoint,
        at key: String,
        places: OpenAPI.Map<String>,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var session = operation
        session.identifier = method.identifier + ".resumable"
        let template = try Google.Discovery.Template(resumable.path, method.parameters, places: places)
        session.parameters =
            template.parameters.map { .inline($0) } + [
                .inline(Self.uploadType("resumable")),
                .inline(Self.header("X-Upload-Content-Type", .string)),
                .inline(Self.header("X-Upload-Content-Length", .integer, format: "int64")),
            ]
        session.body = method.request.map { name in
            .inline(.init(content: ["application/json": .init(schema: Self.reference(name))]))
        }
        session.responses = .init([
            "200": .inline(.init(description: "", headers: ["Location": Self.replied(required: true)]))
        ])
        session.servers = [.init(template: root)]
        try Self.insert(session, method.method, at: template.key, to: &paths)
        paths[template.key]?.extensions["x-place"] = .string(Self.place("resumable", of: key))
        try addResumableSend(method, operation, to: &paths)
    }

    private func addResumableSend(
        _ method: Google.Discovery.Method,
        _ operation: OpenAPI.Operation,
        to paths: inout OpenAPI.Map<OpenAPI.Item>
    ) throws(OpenAPI.Error) {
        var send = operation
        send.identifier = method.identifier + ".resumable.send"
        send.parameters = [.inline(Self.header("Content-Range", .string))]
        send.body = .inline(.init(content: Self.media(method)))
        var part = OpenAPI.Response(description: "", headers: ["Range": Self.replied()])
        part.extensions["x-success"] = .bool(true)
        var responses: OpenAPI.Map<OpenAPI.Component<OpenAPI.Response>> = ["308": .inline(part)]
        let whole: OpenAPI.Map<OpenAPI.Media>? = method.response.map { name in ["application/json": .init(schema: Self.reference(name))] }
        responses["200"] = .inline(.init(description: "", content: whole))
        responses["201"] = .inline(.init(description: "", content: whole))
        send.responses = .init(responses)
        send.servers = nil
        send.extensions = ["x-address": .string("url")]
        try Self.insert(send, .put, at: Self.sessions(method), to: &paths)
    }

    private static func place(_ word: String, of key: String) -> String {
        guard let slash = key.lastIndex(of: "/"), let mark = key[slash...].lastIndex(of: ":") else { return key + "/" + word }
        return key[..<mark] + "/" + word + key[mark...]
    }

    private static func sessions(_ method: Google.Discovery.Method) -> String {
        let named = method.identifier.split(separator: ".").dropFirst()
        let words = named.last == "insert" ? named.dropLast() : named
        let path = method.path.value.split(separator: "/")
        let version = path.prefix { $0.first == "v" && $0.dropFirst().first?.isNumber == true }
        let found = words.first.flatMap { word in path.contains(word) ? path.prefix { $0 != word } : nil }
        let before = (found ?? version).prefix { $0.first != "{" }
        return "/" + (before + ["resumable"] + words).joined(separator: "/") + ":send"
    }

    private static func media(_ method: Google.Discovery.Method) -> OpenAPI.Map<OpenAPI.Media> {
        let accept = method.upload?.accept ?? []
        return media(any: accept.contains("*/*") || !accept.contains("application/octet-stream"))
    }

    static func media(any: Bool) -> OpenAPI.Map<OpenAPI.Media> {
        var content: OpenAPI.Map<OpenAPI.Media> = ["application/octet-stream": .init(schema: bytes)]
        if any {
            content["text/plain"] = .init(schema: bytes)
            content["application/json"] = .init(schema: bytes)
        }
        return content
    }

    private static func related(_ request: String) -> JSON_Schema {
        .object(
            JSON_Schema.Object([
                .type(.one(.object)),
                .properties([.init(name: "metadata", schema: reference(request)), .init(name: "media", schema: bytes)]),
                .required(["metadata", "media"]),
            ])
        )
    }

    private static func uploadType(_ name: String) -> OpenAPI.Parameter {
        .init(
            name: "uploadType",
            place: .query,
            description: "The upload protocol: \(name).",
            required: true,
            schema: .object(JSON_Schema.Object([.type(.one(.string)), .const(.string(name))]))
        )
    }

    private static func header(_ name: String, _ type: JSON_Schema.Kind, format: String? = nil) -> OpenAPI.Parameter {
        var keywords: [JSON_Schema.Keyword] = [.type(.one(type))]
        if let format { keywords.append(.format(format)) }
        return .init(name: name, place: .header, schema: .object(JSON_Schema.Object(keywords)))
    }

    private static func replied(required: Bool? = nil) -> OpenAPI.Component<OpenAPI.Header> {
        .inline(.init(required: required, schema: .object(JSON_Schema.Object([.type(.one(.string))]))))
    }
}
