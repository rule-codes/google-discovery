extension Google.Discovery.Schema {

    var schema: JSON_Schema {
        get throws(OpenAPI.Error) {
            do throws(JSON_Schema.Error) {
                return try JSON_Schema(value)
            } catch {
                throw .schema(error, at: JSON_Schema.Location())
            }
        }
    }

    private var value: IETF.RFC.`8259`.Value {
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = []
        switch kind {
        case .any: break
        case .boolean: members = Self.scalar("boolean", format: nil)
        case .integer(let format): members = Self.scalar("integer", format: format)
        case .number(let format): members = Self.scalar("number", format: format)

        case .string(let format, let values):
            members = Self.scalar("string", format: format == "google-datetime" ? "date-time" : format)
            if !values.isEmpty {
                members.append((key: "enum", value: .array(.init(values.map { .string($0) }))))
            }

        case .array(let items):
            members = Self.scalar("array", format: nil)
            members.append((key: "items", value: items.value))

        case .object(let properties, let additional):
            members = Self.scalar("object", format: nil)
            if !properties.isEmpty {
                let fields = properties.map { (key: $0.name, value: $0.element.value) }
                members.append((key: "properties", value: .object(.init(fields))))
            }
            if let additional { members.append((key: "additionalProperties", value: additional.value)) }

        case .reference(let name):
            members.append((key: "$ref", value: .string("#/components/schemas/" + name)))
        }
        if let description { members.append((key: "description", value: .string(description))) }
        if let `default` { members.append((key: "default", value: typed(`default`))) }
        if let minimum { members.append((key: "minimum", value: typed(minimum))) }
        if let maximum { members.append((key: "maximum", value: typed(maximum))) }
        if let pattern { members.append((key: "pattern", value: .string(pattern))) }
        if readOnly { members.append((key: "readOnly", value: .bool(true))) }
        if deprecated { members.append((key: "deprecated", value: .bool(true))) }
        return .object(.init(members))
    }

    private static func scalar(_ type: String, format: String?) -> [(key: String, value: IETF.RFC.`8259`.Value)] {
        var members: [(key: String, value: IETF.RFC.`8259`.Value)] = [(key: "type", value: .string(type))]
        if let format { members.append((key: "format", value: .string(format))) }
        return members
    }

    private func typed(_ text: String) -> IETF.RFC.`8259`.Value {
        switch kind {
        case .boolean, .integer, .number:
            do {
                return try IETF.RFC.`8259`.Decode.parse(text.utf8.map { Byte($0) })
            } catch {
                return .string(text)
            }

        default: return .string(text)
        }
    }
}
