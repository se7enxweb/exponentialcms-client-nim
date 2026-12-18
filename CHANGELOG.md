# Changelog

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json` (schema
  `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with
  the editorial, media and access feature sets. The scripts take `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and
  eztags fields carry `<field>_tags`.
- Added: Every operation of the contract is generated, not only GET: POST, PUT, PATCH and DELETE, with the request
  body as the `payload` argument, a `<OperationId>Body` of `Option`s sent as JSON without the ones that are `none`.
  List parameters are `seq`s, sent comma separated; validation keywords, unions of several shapes and values of
  several types (as `JsonNode`), path-level parameters and enum values that are not Nim names (`on-demand`) are
  known to the generator.
- Added: `resolve(client, alias)` sends the alias as `urlAlias` and as the deprecated `path` (a kernel before the
  6.0.15 contract knows only `path`).
- Added: Tests: a POST with a JSON body, a POST without one, a comma separated list with a 403 problem, `/resolve`
  with `urlAlias` and `path`.

## 0.0.1

- Added: The Nim client of the content REST API `/api/content/v1`, generated from the kernel's core contract
  (OpenAPI 3.1, schema da5fb4df49c5): an object type with a std/json decoder for every schema, and a proc with the
  required parameters as arguments and the optional ones as `Option`s for every operation.
- Added: Transport on std/httpclient (https with `-d:ssl`): the base URL, language, image aliases and bearer token
  of the client, `ApiResponse[T]` with the headers of the answer, an exception type for every kind of error answer
  with the RFC 9457 problem details and `Retry-After`, `NotModifiedError` for `ifNoneMatch`; with a bearer token
  redirects are not followed.
- Added: `fieldAs`, which reads a field of a content as a value type of the contract.
- Added: The Nimble package `exponentialcms_client` (Nim 2.2 and 2.0) and the example `children`, which lists the
  content below a location page by page.
- Added: CI validates the contract, checks that the generated client is current, runs the tests against a mock of the
  API with Nim 2.2 and 2.0 on Linux, macOS and Windows, builds the documentation and installs the client into a
  project with `nimble install`; the Contract workflow regenerates the client from the kernel's current contract and
  opens a pull request.
