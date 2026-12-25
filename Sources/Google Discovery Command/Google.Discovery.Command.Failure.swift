#if Command
    public import Google_Discovery

    extension Google.Discovery.Command {

        public enum Failure: Swift.Error {

            case file(String, any Swift.Error)

            case read(String, OpenAPI.Error)
        }
    }

    extension Google.Discovery.Command.Failure: CustomStringConvertible {

        public var description: String {
            switch self {
            case .file(let path, let error): "\(path): \(error)"
            case .read(let path, let error): "\(path): \(error)"
            }
        }
    }
#endif
