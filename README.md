# google-discovery

Use this package when you read the discovery document of a Google API, and want it as an OpenAPI description to generate a client from.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/google-discovery", branch: "main")`
- `.product(name: "Google Discovery", package: "google-discovery")`
- `.product(name: "Google Discovery Command", package: "google-discovery")`, which needs `traits: ["Command"]` on the `.package` line

## Products

- `Google Discovery` (library): the document of the Google API Discovery Service, version 1, and its reading into an `OpenAPI.Document`
- `Google Discovery Command` (library), the command `Google.Discovery.Command.main()`, which writes the OpenAPI description of a discovery document

## Traits

- `Command`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Media upload

Discovery names two upload protocols for a method that takes media: simple and resumable. The reading writes the simple protocol with `uploadType=media` as a second operation at the upload address, which sends the bytes alone as `application/octet-stream`. The `multipart` form of it, which sends the metadata and the bytes together as `multipart/related`, and the resumable protocol are not written; `Google.Discovery.Method.upload` still names them.

## Interface

### Google_Discovery

- `Google.Discovery` (enum)
- `Google.Discovery.Document` (struct)
- `Google.Discovery.Method` (struct)
- `Google.Discovery.Parameter` (struct)
- `Google.Discovery.Resource` (struct)
- `Google.Discovery.Schema` (struct)
- `Google.Discovery.Schema.Kind` (enum)
- `Google.Discovery.Upload` (struct)
- `Google.Discovery.Upload.Endpoint` (struct)

### Google_Discovery_Command

- `Google.Discovery.Command` (struct)
- `Google.Discovery.Command.Failure` (enum)
