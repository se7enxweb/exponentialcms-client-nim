# Changelog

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
