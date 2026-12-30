#if Command
    import Testing

    import Command
    import File_System
    import File_System_Test_Support
    import Google_Discovery_Command

    @Suite
    struct `Google.Discovery.Command Tests` {
        @Test
        func `writes the description of a discovery document`() async throws {
            try await File.Directory.temporary { (directory: File.Directory) async throws(any Swift.Error) in
                let root = String(directory.path)
                try File(try File.Path(root + "/discovery.json")).write.atomic(
                    """
                    {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
                     "rootUrl": "https://shop.googleapis.com/",
                     "methods": {"ping": {"id": "shop.ping", "httpMethod": "GET", "path": "v1/ping"}}}
                    """
                )
                var command = Google.Discovery.Command(input: root + "/discovery.json", output: root + "/openapi.json")
                try await command.run()
                #expect(File(try File.Path(root + "/openapi.json")).stat.exists)
            }
        }

        @Test
        func `takes the document and the description from the command line`() throws {
            let command = try Command::Command.parse(
                Google.Discovery.Command.self,
                from: ["--input", "discovery.json", "--output", "openapi.json"],
                initial: Google.Discovery.Command()
            )
            #expect(command == Google.Discovery.Command(input: "discovery.json", output: "openapi.json"))
            #expect(Google.Discovery.Command.configuration.name == "discovery")
        }

        @Test
        func `reads the default document only when the arguments ask to generate`() async {
            await #expect(throws: Never.self) { try await Google.Discovery.Command.generate(arguments: ["generator"]) }
            let failure = await #expect(throws: Google.Discovery.Command.Failure.self) {
                try await Google.Discovery.Command.generate(arguments: ["generator", "generate"])
            }
            #expect(failure?.description.hasPrefix("Tests/Fixtures/discovery.json: ") == true)
        }

        @Test
        func `names the file it cannot read`() async {
            var command = Google.Discovery.Command(input: "missing/discovery.json")
            let failure = await #expect(throws: Google.Discovery.Command.Failure.self) { try await command.run() }
            #expect(failure?.description.hasPrefix("missing/discovery.json: ") == true)
        }

        static let shop = """
            {"kind": "discovery#restDescription", "name": "shop", "version": "v1", "title": "Shop",
             "rootUrl": "https://shop.googleapis.com/",
             "methods": {"ping": {"id": "shop.ping", "httpMethod": "GET", "path": "v1/ping"}}}
            """

        @Test
        func `says how many methods it wrote, and where`() async throws {
            try await File.Directory.temporary { (directory: File.Directory) async throws(any Swift.Error) in
                let root = String(directory.path)
                try File(try File.Path(root + "/discovery.json")).write.atomic(Self.shop)
                let result = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) { [root = root as String] () async throws(any Swift.Error) in
                    var command = Google.Discovery.Command(input: root + "/discovery.json", output: root + "/openapi.json")
                    try await command.run()
                }
                let said = result.map { String(decoding: $0.standardOutputContent, as: UTF8.self) }
                #expect(said == "1 methods written to \(root)/openapi.json\n")
            }
        }

        @Test
        func `names the document it cannot read as discovery`() async throws {
            try await File.Directory.temporary { (directory: File.Directory) async throws(any Swift.Error) in
                let input = String(directory.path) + "/discovery.json"
                try File(try File.Path(input)).write.atomic("{}")
                var command = Google.Discovery.Command(input: input)
                let failure = await #expect(throws: Google.Discovery.Command.Failure.self) { try await command.run() }
                guard case .read(let path, .missing("kind", _)) = failure else {
                    Issue.record("\(String(describing: failure))")
                    return
                }
                #expect(path == input)
                #expect(failure?.description.hasPrefix(input + ": ") == true)
            }
        }

        @Test
        func `names the file it cannot write`() async throws {
            try await File.Directory.temporary { (directory: File.Directory) async throws(any Swift.Error) in
                let root = String(directory.path)
                try File(try File.Path(root + "/discovery.json")).write.atomic(Self.shop)
                let output = root + "/missing/openapi.json"
                var command = Google.Discovery.Command(input: root + "/discovery.json", output: output)
                let failure = await #expect(throws: Google.Discovery.Command.Failure.self) { try await command.run() }
                #expect(failure?.description.hasPrefix(output + ": ") == true)
            }
        }
    }
#endif
