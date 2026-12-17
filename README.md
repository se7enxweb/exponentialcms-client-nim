# exponentialcms-client (Nim)

The Nim client of the [Exponential](https://github.com/se7enxweb/exponential) content REST API
(`/api/content/v1`), generated from the kernel's headless contract: the OpenAPI 3.1 document every installation serves
at `/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`, with
its source commit and schema hash in `schema/SOURCE.json`).

Nim 2 on the standard library alone: `std/httpclient` for the requests (https with `-d:ssl`, OpenSSL and the
system's root certificates), `std/json` for the answers, an object type for every schema of the contract with a
decoder that names where a value is not what the contract says, `Option` for every value that may be null or absent,
and an exception type for every kind of error answer, carrying the RFC 9457 problem details.

Nothing in `src/exponentialcms_client/models.nim` and `operations.nim` is written by hand: `scripts/generate.sh`
generates them from the contract, and CI fails when the committed code differs from what the contract generates. The
Contract workflow takes the kernel's current contract every day, validates it as OpenAPI 3.1, regenerates the client
and opens a pull request.

## Install

Nim 2.2 (the current release line) and 2.0 are supported and tested on Linux, macOS and Windows.

In your project's `.nimble` file:

```nim
requires "https://github.com/se7enxweb/exponentialcms-client-nim#v0.0.1"
```

then `nimble build` (or `nimble install -d` for the dependencies alone). With Nimble before 0.28,
`nimble install https://github.com/se7enxweb/exponentialcms-client-nim@#v0.0.1` installs it globally as well; Nimble
0.28 installs a package by URL only through a project's `requires`, until the package is in the Nimble package list.

The package is `exponentialcms_client`. Compile with `-d:ssl` to reach https addresses.

## Use

```nim
import std/os
import exponentialcms_client

let client = newClient("https://www.example.com/api/content/v1",
                       language = "eng-GB",
                       bearerToken = getEnv("EXPONENTIAL_API_KEY"))
defer: client.close()

let page = client.listChildren(2, limit = some(10), sort = some(Sort.PUBLISHED))
for item in page.value.items:
  echo item.id, " ", item.name, " (", item.classIdentifier, ")"
  let image = item.fieldAs("image", Image)
  if image.isSome:
    echo "  image ", image.get.url.get("")

try:
  echo client.getContent(57).value.name
except NotFoundError:
  echo "not there, or not readable"
```

- Every operation of the contract is a proc on `Client`: the required parameters come first, the optional ones are
  `Option`s that default to `none` (`limit`, `offset`, `cursor`, `sort`, `order`, `lang`, `imageAliases`,
  `ifNoneMatch` ...): `client.search("hello", parentLocationId = some(2))`.
- A proc gives an `ApiResponse[T]`: `value` (an object of the contract, `ContentPage`, `Content`, `Version` ...)
  and `meta` (`ETag`, `X-Exponential-Schema`, `X-Exponential-Cache-Tags`, `X-Request-Id`,
  `X-RateLimit-Remaining`, `Retry-After`).
- `newClient` takes the base URL, the language and image aliases every request reads unless it sets its own, the
  bearer token (a personal API key `expk_...` or an OAuth2 access token; without one the requests run as the
  anonymous user), the user agent, a timeout and a proxy.
- An error answer raises a subtype of `ExponentialError`: `NotFoundError`, `UnauthorizedError`, `ForbiddenError`,
  `BadRequestError`, `RateLimitedError` (`retryAfter`), `DisabledError`, `ServerError`, `NotModifiedError` (304
  to `ifNoneMatch`) ..., with `status`, `problem` (`code`, `title`, `detail`, `requestId`), `body` and `meta`.
  A 2xx answer that is not what the contract says is `InvalidResponseError`; a failure below HTTP is
  `TransportError`, with the error of std/httpclient as `parent`. With a bearer token, redirects are not followed,
  so the token never goes to another host (a 3xx is `UnexpectedStatusError`).
- The fields of a content are a `JsonNode` keyed by the attribute identifier; `fieldAs(content, name, T)` reads one
  as a value type of the contract (`Image`, `RichText`, `Price`, `seq[ContentReference]` ...) or as `string`,
  `int`, `float`, `bool`. Field names are the contract's JSON names (`remoteId`, `mainLocationId`); the one
  that is a Nim keyword is in backticks (``problem.`type```), and the schema `Option` is `OptionValue`, next to
  `std/options`. A value of an enum this client does not know yet is `unknown`.
- A `Client` is not thread-safe; give each thread its own.

The example lists the content below a location, page by page:

```sh
nimble children
examples/children https://www.example.com/api/content/v1 2 eng-GB
```

Every answer carries the server's schema hash (`X-Exponential-Schema`); `meta.schemaMatches` compares it with
`schemaHash`, the hash this client was generated from, to know when the client should be regenerated.

## Tests

`nimble test` runs the decoding and address tests. The client tests run against a mock of the API:

```sh
python3 tests/mock_server.py mock-port.txt &
MOCK_URL=http://127.0.0.1:$(cat mock-port.txt) nimble test
```

CI runs them with Nim 2.2 and 2.0 on Linux, macOS and Windows, runs the example against the mock, builds the
documentation and builds a project that requires the client by its URL at the commit being tested.

## Your own classes

This client covers the kernel's core contract: the operations and value types every installation has. A class's
content comes as `Content` with its fields as JSON values. For typed objects of your site's own classes, point the
generator at its document: `scripts/generate.sh` with `schema/exponential-core.openapi.json` replaced by
`https://www.example.com/api/openapi.json`.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- Zig: [exponentialcms-client-zig](https://github.com/se7enxweb/exponentialcms-client-zig), native on std.http.Client and std.json
- A Flutter reader app built on the Dart client: [exponentialcms-example-flutter](https://github.com/se7enxweb/exponentialcms-example-flutter)

## Versions

The first version is 0.0.1 (`version` in `exponentialcms_client.nimble`). A version is a tag `v<version>` on `main`
with a GitHub release; a published version is never changed or replaced. The supported Nim releases are the current
line and the one before; they move up in a new version.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See [LICENSING.md](LICENSING.md).
