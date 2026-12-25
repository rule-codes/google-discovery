extension Google.Discovery {

    public struct Resource: Sendable, Hashable {

        public var methods: OpenAPI.Map<Google.Discovery.Method>

        public var resources: OpenAPI.Map<Google.Discovery.Resource>

        public init(
            methods: OpenAPI.Map<Google.Discovery.Method> = [:],
            resources: OpenAPI.Map<Google.Discovery.Resource> = [:]
        ) {
            self.methods = methods
            self.resources = resources
        }
    }
}

extension Google.Discovery.Resource {

    init(_ value: IETF.RFC.`8259`.Value, at location: JSON_Schema.Location) throws(OpenAPI.Error) {
        let members = try Google.Discovery.Members(value, at: location)
        self.init(
            methods: try members.values("methods", Google.Discovery.Method.init),
            resources: try members.values("resources", Google.Discovery.Resource.init)
        )
    }

    public var allMethods: [Google.Discovery.Method] {
        methods.map(\.element) + resources.flatMap { _, resource in resource.allMethods }
    }
}
