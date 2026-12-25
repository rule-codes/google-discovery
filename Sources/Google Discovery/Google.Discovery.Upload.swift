extension Google.Discovery {

    public struct Upload: Sendable, Hashable {

        public var accept: [String]

        public var size: String?

        public var simple: Google.Discovery.Upload.Endpoint?

        public var resumable: Google.Discovery.Upload.Endpoint?

        public init(
            accept: [String] = [],
            size: String? = nil,
            simple: Google.Discovery.Upload.Endpoint? = nil,
            resumable: Google.Discovery.Upload.Endpoint? = nil
        ) {
            self.accept = accept
            self.size = size
            self.simple = simple
            self.resumable = resumable
        }
    }
}

extension Google.Discovery.Upload {

    init(_ value: IETF.RFC.`8259`.Value, at location: JSON_Schema.Location) throws(OpenAPI.Error) {
        let members = try Google.Discovery.Members(value, at: location)
        let protocols = try members.members("protocols")
        self.init(
            accept: try members.texts("accept"),
            size: try members.text("maxSize"),
            simple: try protocols?.value("simple", Google.Discovery.Upload.Endpoint.init),
            resumable: try protocols?.value("resumable", Google.Discovery.Upload.Endpoint.init)
        )
    }
}
