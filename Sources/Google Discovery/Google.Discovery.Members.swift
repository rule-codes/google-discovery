import IETF_RFC_6570

extension Google.Discovery {

    struct Members {

        let object: IETF.RFC.`8259`.Object

        let location: JSON_Schema.Location

        init(_ value: IETF.RFC.`8259`.Value, at location: JSON_Schema.Location) throws(OpenAPI.Error) {
            guard let object = value.object else { throw .unexpected(value, at: location) }
            self.object = object
            self.location = location
        }
    }
}

extension Google.Discovery.Members {

    func refusal(_ name: String) -> OpenAPI.Error {
        guard let value = object[name] else { return .missing(name, at: location) }
        return .unexpected(value, at: location.appending(name))
    }

    func text(_ name: String) throws(OpenAPI.Error) -> String? {
        guard let value = object[name] else { return nil }
        guard let text = value.string else { throw refusal(name) }
        return text
    }

    func require(_ name: String) throws(OpenAPI.Error) -> String {
        guard let text = try text(name) else { throw .missing(name, at: location) }
        return text
    }

    func template(_ name: String) throws(OpenAPI.Error) -> IETF.RFC.`6570`.Template {
        let text = try require(name)
        do throws(IETF.RFC.`6570`.Error) {
            return try IETF.RFC.`6570`.Template(text)
        } catch {
            throw refusal(name)
        }
    }

    func flag(_ name: String) throws(OpenAPI.Error) -> Bool {
        guard let value = object[name] else { return false }
        guard let flag = value.bool else { throw refusal(name) }
        return flag
    }

    func texts(_ name: String) throws(OpenAPI.Error) -> [String] {
        guard let value = object[name] else { return [] }
        guard let array = value.array else { throw refusal(name) }
        var texts: [String] = []
        for element in array {
            guard let text = element.string else { throw refusal(name) }
            texts.append(text)
        }
        return texts
    }

    func map(_ name: String) throws(OpenAPI.Error) -> OpenAPI.Map<IETF.RFC.`8259`.Value> {
        guard let value = object[name] else { return [:] }
        guard let members = value.object else { throw refusal(name) }
        var map: OpenAPI.Map<IETF.RFC.`8259`.Value> = [:]
        for member in members { map[member.key] = member.value }
        return map
    }

    func members(_ name: String) throws(OpenAPI.Error) -> Self? {
        guard let value = object[name] else { return nil }
        return try Self(value, at: location.appending(name))
    }

    func value<Element>(
        _ name: String,
        _ make: (IETF.RFC.`8259`.Value, JSON_Schema.Location) throws(OpenAPI.Error) -> Element
    ) throws(OpenAPI.Error) -> Element? {
        guard let value = object[name] else { return nil }
        return try make(value, location.appending(name))
    }

    func values<Element>(
        _ name: String,
        _ make: (IETF.RFC.`8259`.Value, JSON_Schema.Location) throws(OpenAPI.Error) -> Element
    ) throws(OpenAPI.Error) -> OpenAPI.Map<Element> {
        var values: OpenAPI.Map<Element> = [:]
        let place = location.appending(name)
        for (member, value) in try map(name) { values[member] = try make(value, place.appending(member)) }
        return values
    }
}
