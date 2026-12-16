# Package

version       = "0.0.1"
author        = "7x (se7enx.com)"
description   = "Client of the Exponential CMS content REST API, generated from the kernel's headless contract (OpenAPI 3.1)"
license       = "MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later"
srcDir        = "src"

# Dependencies

requires "nim >= 2.0.0"

task test, "Runs the tests (the client tests against the mock when MOCK_URL is set)":
  exec "nim c -r -d:ssl --hints:off tests/test_client.nim"

task children, "Builds the example that lists the content below a location":
  exec "nim c -d:ssl --hints:off -o:examples/children examples/children.nim"
