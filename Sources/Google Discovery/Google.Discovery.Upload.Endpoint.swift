extension Google.Discovery.Upload {

    public struct Endpoint: Sendable, Hashable {

        public var path: String

        public var multipart: Bool

        public init(path: String, multipart: Bool = false) {
            self.path = path
            self.multipart = multipart
        }
    }
}

extension Google.Discovery.Upload.Endpoint {

    init(_ value: IETF.RFC.`8259`.Value, at location: JSON_Schema.Location) throws(OpenAPI.Error) {
        let members = try Google.Discovery.Members(value, at: location)
        self.init(path: try members.require("path"), multipart: try members.flag("multipart"))
    }
}
