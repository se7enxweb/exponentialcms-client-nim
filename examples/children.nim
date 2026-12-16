## Lists the content below a location, page by page.
##
## ```text
## nimble children && examples/children https://www.example.com/api/content/v1 [location id, default 2] [language]
## ```
##
## A key in `EXPONENTIAL_API_KEY` is sent as the bearer token; without one the requests run as the anonymous user.

import std/[os, strutils]
import exponentialcms_client

proc main(): int =
  if paramCount() < 1:
    stderr.writeLine "usage: children <base url> [location id] [language]"
    return 2
  let location = if paramCount() > 1: parseInt(paramStr(2)) else: 2
  let client = newClient(paramStr(1),
                         language = (if paramCount() > 2: paramStr(3) else: ""),
                         bearerToken = getEnv("EXPONENTIAL_API_KEY"))
  defer: client.close()
  var cursor = none(string)
  while true:
    let page =
      try:
        client.listChildren(location, limit = some(50), cursor = cursor)
      except ExponentialError as e:
        stderr.writeLine e.msg
        return 1
    for item in page.value.items:
      echo item.id, "\t", item.classIdentifier, "\t", item.name
    if page.value.nextCursor.isNone:
      break
    cursor = page.value.nextCursor
  0

quit(main())
