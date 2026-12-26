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

## Method names

The generator names each call by the HTTP method of the Google method, and for a GET the reading states from Google's own method id whether it is a list (`x-lists`), so the reply is not guessed at.

| Google method id ends in | HTTP | Name in the chain |
|---|---|---|
| `list`, `aggregatedList` | GET | `list` |
| `get`, and any other GET without a `:verb` (`getRating`, `stream`) | GET | `get`, under its path words (`videos.getRating.get`) |
| `insert`, `create` | POST | `create` |
| `update` | PUT | `replace` |
| `create` | PUT (Pub/Sub topics, subscriptions, snapshots) | `replace` |
| `patch` | PATCH | `update` |
| `delete` | DELETE | `delete` |
| a `:verb` path (`publish`, `getIamPolicy`, `listRevisions`, `batchGet`, `batchGetStats`) | any | the verb, with the profile's `"spelling": {"verb": ":"}`; without it the verb joins the path word (`videosBatchGetStats.get`) |
| a POST on a last path word after a parameter | POST | that word |

A POST at a word that is no parameter, such as YouTube's `videos/rate`, is `create` under the word (`videos.rate.create`). A package gives an operation another name with its profile's `operations`.

## Empty replies

Google answers a method that has nothing to tell with `{}`, its message `Empty` (`google.protobuf.Empty`). Such a reply is written as a `200` without a body, so the call returns nothing. A reply of another message without properties, such as Pub/Sub's `SeekResponse`, keeps its schema, because Google reserves it for properties to come.

## Required properties

A discovery document says only in prose that a property is required: its description begins with `Required.` or `REQUIRED:`. The reading states it in `required` for a message that methods take as their request and nothing else uses, such as Pub/Sub's `PublishRequest`, so `publish` cannot be called without its messages. A message that is also a reply or part of another message, such as `Subscription`, keeps every property optional, because an update sends a part of it.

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
