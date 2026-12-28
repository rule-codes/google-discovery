extension Google.Discovery.Schema {

    func schema(isAsked: Bool) throws(OpenAPI.Error) -> JSON_Schema {
        var described = value
        if isAsked, !required.isEmpty, var object = described.object {
            object["required"] = .array(.init(required.map { .string($0) }))
            described = .object(object)
        }
        do throws(JSON_Schema.Error) {
            return try JSON_Schema(described)
        } catch {
            throw .schema(error, at: JSON_Schema.Location())
        }
    }

    var references: Set<String> {
        switch kind {
        case .reference(let name): [name]
        case .array(let items): items.references

        case .object(let properties, let additional):
            properties.reduce(into: additional?.references ?? []) { $0.formUnion($1.element.references) }

        case .any, .boolean, .integer, .number, .string: []
        }
    }

    private var required: [String] {
        guard case .object(let properties, _) = kind else { return [] }
        return properties.compactMap { name, property in
            guard let description = property.description?.lowercased() else { return nil }
            return description.hasPrefix("required.") || description.hasPrefix("required:") ? name : nil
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
            members = Self.scalar("string", format: written(format))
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

    private func written(_ format: String?) -> String? {
        switch format {
        case "google-datetime": return "date-time"

        case "byte":
            let words = description?.lowercased() ?? ""
            return words.contains("base64url") || words.contains("url-safe base64") ? "base64url" : format

        default: return format
        }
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
