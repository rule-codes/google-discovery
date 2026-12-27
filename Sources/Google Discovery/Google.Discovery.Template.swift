import IETF_RFC_6570

extension Google.Discovery {

    struct Template {

        var key: String

        var parameters: [OpenAPI.Parameter]
    }
}

extension Google.Discovery.Template {

    private enum Piece {
        case literal(String)
        case one
        case rest
    }

    static func places(of methods: [Google.Discovery.Method]) -> OpenAPI.Map<String> {
        var places: OpenAPI.Map<String> = [:]
        for method in methods {
            var before: [Substring] = []
            for segment in method.path.value.split(separator: "/") {
                guard segment.hasPrefix("{"), segment.hasSuffix("}") else {
                    before.append(segment)
                    continue
                }
                let name = String(segment.dropFirst().dropLast().drop { $0 == "+" })
                let shape = Self.shape(before)
                let named = Self.named(name, after: before.last)
                before.append("{}")
                guard let parameter = method.parameters[name], parameter.place == .path, places[shape] == nil else { continue }
                if let pieces = Self.pieces(of: parameter.schema.pattern) {
                    guard pieces.count == 1, case .one = pieces[0] else { continue }
                }
                places[shape] = named
            }
        }
        return places
    }

    private static func shape(_ segments: some Swift.Sequence<Substring>) -> String {
        segments.map { $0.hasPrefix("{") ? "{}" : String($0) }.joined(separator: "/")
    }

    init(
        _ path: IETF.RFC.`6570`.Template,
        _ parameters: OpenAPI.Map<Google.Discovery.Parameter>,
        places: OpenAPI.Map<String> = [:]
    ) throws(OpenAPI.Error) {
        self.key = path.value.hasPrefix("/") ? path.value : "/" + path.value
        self.parameters = []
        var names = Set(parameters.filter { $0.element.place == .path }.map(\.name))
        for (name, parameter) in parameters {
            let marker = "{+\(name)}"
            guard parameter.place == .path, let range = self.key.firstRange(of: marker) else {
                var told = name
                if parameter.place == .path, let plain = self.key.firstRange(of: "{\(name)}") {
                    let before = self.key[..<plain.lowerBound]
                    let after = self.key[plain.upperBound...]
                    told = Self.named(name, after: before.split(separator: "/").last)
                    if told != name, names.contains(told) { told = name }
                    self.key = "\(before){\(told)}\(after)"
                    names.insert(told)
                }
                self.parameters.append(try OpenAPI.Parameter(parameter, named: told))
                continue
            }
            let before = self.key[..<range.lowerBound]
            let after = self.key[range.upperBound...]
            guard let pieces = Self.pieces(of: parameter.schema.pattern) else {
                var written = try OpenAPI.Parameter(parameter, named: name)
                written.reserved = true
                self.parameters.append(written)
                self.key = "\(before){\(name)}\(after)"
                continue
            }
            names.remove(name)
            var segments = before.split(separator: "/")
            var written: [String] = []
            var parts: [(name: String, isRest: Bool)] = []
            var collection = ""
            var parent =
                Self.startsWithAnyParent(pieces, preceding: before, following: after)
                ? ["parent_type", "parent_id"] : []
            for piece in pieces {
                switch piece {
                case .literal(let text):
                    written.append(text)
                    segments.append(Substring(text))
                    collection = text

                case .one, .rest:
                    let isRest = if case .rest = piece { true } else { false }
                    let named = isRest || collection.isEmpty ? nil : places[Self.shape(segments)]
                    let unnamed = parent.isEmpty ? name : parent.removeFirst()
                    let base = isRest || collection.isEmpty ? unnamed : named ?? Self.singular(collection) + "_id"
                    var told = base
                    var count = 1
                    while names.contains(told) {
                        count += 1
                        told = isRest || collection.isEmpty ? "\(base)_\(count)" : "\(Self.singular(collection))_\(count)_id"
                    }
                    names.insert(told)
                    written.append("{\(told)}")
                    segments.append("{}")
                    parts.append((told, isRest))
                    collection = ""
                }
            }
            self.key = "\(before)\(written.joined(separator: "/"))\(after)"
            for (index, part) in parts.enumerated() {
                var expanded = OpenAPI.Parameter(
                    name: part.name,
                    place: .path,
                    required: true,
                    schema: .object(JSON_Schema.Object([.type(.one(.string))]))
                )
                if index == parts.indices.last { expanded.description = parameter.schema.description }
                if part.isRest { expanded.reserved = true }
                self.parameters.append(expanded)
            }
        }
    }

    private static func startsWithAnyParent(_ pieces: [Piece], preceding: Substring, following: Substring) -> Bool {
        guard !preceding.contains("{"), pieces.count > 2 || (pieces.count == 2 && !following.isEmpty) else { return false }
        return pieces.prefix(2).allSatisfy { if case .one = $0 { true } else { false } }
    }

    private static func pieces(of pattern: String?) -> [Piece]? {
        guard let pattern, pattern.hasPrefix("^"), pattern.hasSuffix("$") else { return nil }
        var rest = pattern.dropFirst().dropLast()
        var pieces: [Piece] = []
        while !rest.isEmpty {
            if rest.hasPrefix("[^/]+") {
                pieces.append(.one)
                rest = rest.dropFirst("[^/]+".count)
            } else if rest == ".*" || rest == ".+" {
                pieces.append(.rest)
                rest = ""
            } else {
                let text = rest.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || "-_~".contains($0)) }
                guard !text.isEmpty else { return nil }
                pieces.append(.literal(String(text)))
                rest = rest.dropFirst(text.count)
            }
            guard rest.isEmpty || rest.hasPrefix("/") else { return nil }
            rest = rest.dropFirst()
        }
        return pieces.isEmpty ? nil : pieces
    }

    private static func named(_ name: String, after collection: Substring?) -> String {
        guard let collection, name == "\(collection)Id" else { return name }
        let one = Self.singular(String(collection))
        return one == collection ? name : one + "_id"
    }

    private static func singular(_ word: String) -> String {
        if word == "series" || word.hasSuffix("Series") { return word }
        if word.hasSuffix("ies") { return String(word.dropLast(3)) + "y" }
        if ["sses", "xes", "ches", "shes"].contains(where: word.hasSuffix) { return String(word.dropLast(2)) }
        if word.hasSuffix("s"), !word.hasSuffix("ss") { return String(word.dropLast()) }
        return word
    }
}
