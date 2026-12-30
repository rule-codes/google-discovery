#if Command
    public import Command
    public import Google_Discovery
    import File_System

    extension Google.Discovery {

        public struct Command: Sendable, Hashable, Command::Command.`Protocol` {

            public var input: String

            public var output: String

            public init(
                input: String = "Tests/Fixtures/discovery.json",
                output: String = "Tests/Fixtures/openapi.json"
            ) {
                self.input = input
                self.output = output
            }
        }
    }

    extension Google.Discovery.Command {

        public static func main() async -> Never {
            await Command::Command.main(Self.self, initial: Self())
        }

        public static func generate(arguments: [String]) async throws(Failure) {
            guard arguments.contains("generate") else { return }
            var command = Self()
            try await command.run()
        }

        public static var configuration: Command::Command.Configuration {
            .init(
                name: "discovery",
                abstract: "Write the OpenAPI description of a Google API discovery document."
            )
        }

        public static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.input,
                    name: .long(.literal("input")),
                    placeholder: "file",
                    help: .init(abstract: "The discovery document (default: Tests/Fixtures/discovery.json).")
                )
                Command::Command.Option(
                    \.output,
                    name: .long(.literal("output")),
                    placeholder: "file",
                    help: .init(abstract: "The OpenAPI description to write (default: Tests/Fixtures/openapi.json).")
                )
            }
        }

        public mutating func run() async throws(Failure) {
            let value: IETF.RFC.`8259`.Value
            do {
                value = try IETF.RFC.`8259`.Decode.parse(try File(try File.Path(input)).read.bytes())
            } catch {
                throw .file(input, error)
            }
            let document: OpenAPI.Document
            let methods: Int
            do throws(OpenAPI.Error) {
                let discovery = try Google.Discovery.Document(value)
                methods = discovery.allMethods.count
                document = try OpenAPI.Document(discovery)
            } catch {
                throw .read(input, error)
            }
            let options = IETF.RFC.`8259`.Encode.Options(prettyPrint: true)
            let text = String(decoding: IETF.RFC.`8259`.Encode.encode(document.value, options: options), as: UTF8.self)
            do {
                try File(try File.Path(output)).write.atomic(text + "\n")
            } catch {
                throw .file(output, error)
            }
            print("\(methods) methods written to \(output)")
        }
    }
#endif
