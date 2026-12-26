public import Version

extension Google.Discovery {

    public struct Document: Sendable, Hashable {

        public var name: String

        public var version: Version.Opaque

        public var revision: Version.Opaque?

        public var title: String

        public var description: String?

        public var documentation: String?

        public var root: String

        public var service: String

        public var parameters: OpenAPI.Map<Google.Discovery.Parameter>

        public var schemas: OpenAPI.Map<Google.Discovery.Schema>

        public var scopes: OpenAPI.Map<String>

        public var methods: OpenAPI.Map<Google.Discovery.Method>

        public var resources: OpenAPI.Map<Google.Discovery.Resource>

        public init(
            name: String,
            version: Version.Opaque,
            title: String,
            root: String,
            service: String = "",
            revision: Version.Opaque? = nil,
            description: String? = nil,
            documentation: String? = nil,
            parameters: OpenAPI.Map<Google.Discovery.Parameter> = [:],
            schemas: OpenAPI.Map<Google.Discovery.Schema> = [:],
            scopes: OpenAPI.Map<String> = [:],
            methods: OpenAPI.Map<Google.Discovery.Method> = [:],
            resources: OpenAPI.Map<Google.Discovery.Resource> = [:]
        ) {
            self.name = name
            self.version = version
            self.revision = revision
            self.title = title
            self.description = description
            self.documentation = documentation
            self.root = root
            self.service = service
            self.parameters = parameters
            self.schemas = schemas
            self.scopes = scopes
            self.methods = methods
            self.resources = resources
        }
    }
}

extension Google.Discovery.Document {

    public init(_ value: IETF.RFC.`8259`.Value) throws(OpenAPI.Error) {
        let members = try Google.Discovery.Members(value, at: JSON_Schema.Location())
        guard try members.require("kind") == "discovery#restDescription" else {
            throw members.refusal("kind")
        }
        let auth = try members.members("auth")
        let oauth = try auth?.members("oauth2")
        var scopes: OpenAPI.Map<String> = [:]
        for (name, scope) in try oauth?.map("scopes") ?? [:] {
            let fields = try Google.Discovery.Members(scope, at: members.location.appending(name))
            scopes[name] = try fields.text("description") ?? ""
        }
        self.init(
            name: try members.require("name"),
            version: Version.Opaque(try members.require("version")),
            title: try members.require("title"),
            root: try members.require("rootUrl"),
            service: try members.text("servicePath") ?? "",
            revision: try members.text("revision").map { Version.Opaque($0) },
            description: try members.text("description"),
            documentation: try members.text("documentationLink"),
            parameters: try members.values("parameters", Google.Discovery.Parameter.init),
            schemas: try members.values("schemas", Google.Discovery.Schema.init),
            scopes: scopes,
            methods: try members.values("methods", Google.Discovery.Method.init),
            resources: try members.values("resources", Google.Discovery.Resource.init)
        )
    }

    public var allMethods: [Google.Discovery.Method] {
        methods.map(\.element) + resources.flatMap { _, resource in resource.allMethods }
    }
}
