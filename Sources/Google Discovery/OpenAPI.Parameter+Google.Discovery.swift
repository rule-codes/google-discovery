extension OpenAPI.Parameter {

    init(_ parameter: Google.Discovery.Parameter, named name: String) throws(OpenAPI.Error) {
        var schema = parameter.schema
        schema.description = nil
        schema.deprecated = false
        if parameter.repeated { schema = .init(.array(schema)) }
        self.init(
            name: name,
            place: parameter.place,
            description: parameter.schema.description,
            required: parameter.required || parameter.place == .path ? true : nil,
            deprecated: parameter.schema.deprecated ? true : nil,
            schema: try schema.schema(isAsked: false)
        )
    }
}
