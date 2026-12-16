## The Nim client of the Exponential content REST API (`/api/content/v1`), generated from the kernel's headless
## contract (OpenAPI 3.1, `schema/exponential-core.openapi.json`).
##
## ```nim
## import exponentialcms_client
##
## let client = newClient("https://www.example.com/api/content/v1", language = "eng-GB")
## let page = client.listChildren(2, limit = some(10), sort = some(Sort.PUBLISHED))
## for item in page.value.items:
##   echo item.id, " ", item.name
## ```
##
## Compile with `-d:ssl` for https addresses.

import std/[json, options]
import ./exponentialcms_client/[decode, models, operations, transport]

export json, options, decode, models, operations, transport

proc fieldAs*[T](content: Content; name: string; _: typedesc[T]): Option[T] =
  ## Reads the field `name` of a content as a value type of the contract (`Image`, `RichText`, `Price`,
  ## `seq[ContentReference]` ...), `string`, `int`, `float`, `bool` or `JsonNode`; none when the content has no such
  ## field or it is null. A field that is not a `T` raises `DecodeError`.
  mixin decodeValue
  if content.fields.isNil or content.fields.kind != JObject:
    return none(T)
  let node = content.fields.getOrDefault(name)
  if node.isNil or node.kind == JNull:
    return none(T)
  some(decodeValue(node, T, "$.fields." & name))
