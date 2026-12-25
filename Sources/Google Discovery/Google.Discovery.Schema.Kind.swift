extension Google.Discovery.Schema {

    public indirect enum Kind: Sendable, Hashable {

        case any

        case boolean

        case integer(format: String?)

        case number(format: String?)

        case string(format: String?, values: [String])

        case array(Google.Discovery.Schema)

        case object(properties: OpenAPI.Map<Google.Discovery.Schema>, additional: Google.Discovery.Schema?)

        case reference(String)
    }
}

extension Google.Discovery.Schema.Kind {

    init(_ members: Google.Discovery.Members) throws(OpenAPI.Error) {
        if let target = try members.text("$ref") {
            self = .reference(target)
            return
        }
        switch try members.text("type") {
        case "any": self = .any
        case "boolean": self = .boolean
        case "integer": self = .integer(format: try members.text("format"))
        case "number": self = .number(format: try members.text("format"))

        case "string":
            self = .string(format: try members.text("format"), values: try members.texts("enum"))

        case "array":
            guard let items = try members.value("items", Google.Discovery.Schema.init) else {
                throw members.refusal("items")
            }
            self = .array(items)

        case "object", nil:
            self = .object(
                properties: try members.values("properties", Google.Discovery.Schema.init),
                additional: try members.value("additionalProperties", Google.Discovery.Schema.init)
            )

        default: throw members.refusal("type")
        }
    }
}
