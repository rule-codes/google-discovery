public import IETF_RFC_6570

extension Google.Discovery {

    public struct Method: Sendable, Hashable {

        public var identifier: String

        public var method: OpenAPI.Method

        public var path: IETF.RFC.`6570`.Template

        public var description: String?

        public var parameters: OpenAPI.Map<Google.Discovery.Parameter>

        public var request: String?

        public var response: String?

        public var scopes: [String]

        public var upload: Google.Discovery.Upload?

        public var download: Bool

        public var deprecated: Bool

        public init(
            identifier: String,
            method: OpenAPI.Method,
            path: IETF.RFC.`6570`.Template,
            description: String? = nil,
            parameters: OpenAPI.Map<Google.Discovery.Parameter> = [:],
            request: String? = nil,
            response: String? = nil,
            scopes: [String] = [],
            upload: Google.Discovery.Upload? = nil,
            download: Bool = false,
            deprecated: Bool = false
        ) {
            self.identifier = identifier
            self.method = method
            self.path = path
            self.description = description
            self.parameters = parameters
            self.request = request
            self.response = response
            self.scopes = scopes
            self.upload = upload
            self.download = download
            self.deprecated = deprecated
        }
    }
}

extension Google.Discovery.Method {

    var lists: Bool {
        let start = identifier.lastIndex(of: ".").map(identifier.index(after:)) ?? identifier.startIndex
        let name = identifier[start...]
        return name == "list" || name == "aggregatedList"
    }

    init(_ value: IETF.RFC.`8259`.Value, at location: JSON_Schema.Location) throws(OpenAPI.Error) {
        let members = try Google.Discovery.Members(value, at: location)
        let verb = try members.require("httpMethod")
        guard let method = OpenAPI.Method(rawValue: verb.lowercased()) else { throw members.refusal("httpMethod") }
        self.init(
            identifier: try members.require("id"),
            method: method,
            path: try members.template("path"),
            description: try members.text("description"),
            parameters: try members.values("parameters", Google.Discovery.Parameter.init),
            request: try members.members("request")?.require("$ref"),
            response: try members.members("response")?.require("$ref"),
            scopes: try members.texts("scopes"),
            upload: try members.value("mediaUpload", Google.Discovery.Upload.init),
            download: try members.flag("supportsMediaDownload"),
            deprecated: try members.flag("deprecated")
        )
    }
}
