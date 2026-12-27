extension OpenAPI.Document {

    public init(_ discovery: Google.Discovery.Document) throws(OpenAPI.Error) {
        var paths: OpenAPI.Map<OpenAPI.Item> = [:]
        let places = Google.Discovery.Template.places(of: discovery.allMethods)
        for method in discovery.allMethods { try discovery.add(method, places: places, to: &paths) }
        var schemas: OpenAPI.Map<JSON_Schema> = [:]
        let asked = discovery.asked
        for (name, schema) in discovery.schemas { schemas[name] = try schema.schema(isAsked: asked.contains(name)) }
        var parameters: OpenAPI.Map<OpenAPI.Component<OpenAPI.Parameter>> = [:]
        for (name, parameter) in discovery.parameters {
            parameters[name] = .inline(try OpenAPI.Parameter(parameter, named: name))
        }
        var schemes: OpenAPI.Map<OpenAPI.Component<OpenAPI.Security.Scheme>>?
        if !discovery.scopes.isEmpty {
            let flows = OpenAPI.Security.Flows(authorizationCode: .init(scopes: discovery.scopes))
            schemes = ["oauth2": .inline(.init(.oauth(flows)))]
        }
        var extensions: OpenAPI.Map<IETF.RFC.`8259`.Value> = [:]
        if let revision = discovery.revision { extensions["x-google-revision"] = .string(revision.value) }
        self.init(
            version: Version.Semantic(major: 3, minor: 0, patch: 3),
            info: .init(
                title: discovery.title,
                version: .init(discovery.version.value),
                description: discovery.description
            ),
            servers: [.init(template: discovery.root + discovery.service)],
            paths: .init(paths),
            components: .init(schemas: schemas, parameters: parameters, schemes: schemes),
            documentation: try discovery.documentation.map { link throws(OpenAPI.Error) in
                .init(url: try discovery.address(link))
            },
            extensions: extensions
        )
    }
}
