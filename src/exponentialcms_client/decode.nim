## The decoders of the values every model is made of: strings, numbers, booleans, sequences, options and raw JSON.
## The decoders of the models themselves are generated into `models.nim`; all of them are `decodeValue`, chosen by
## the type asked for: `decodeValue(node, seq[ContentReference], "$")`.
##
## A value that is not what the contract says raises `DecodeError`, naming where in the document it is
## (`$.items[0].location.id`). A field the contract lets be null or absent is an `Option`; an absent field of
## another type is an error.

import std/[json, options]

type
  DecodeError* = object of ValueError
    ## A JSON value that is not what the contract says.

proc describe(node: JsonNode): string =
  if node.isNil: "nothing"
  else:
    case node.kind
    of JNull: "null"
    of JBool: "a boolean"
    of JInt: "an integer"
    of JFloat: "a number"
    of JString: "a string"
    of JArray: "an array"
    of JObject: "an object"

proc decodeFail*(path, expected: string, node: JsonNode) {.noreturn.} =
  ## Raises the `DecodeError` of a value at `path` that is not `expected`.
  raise newException(DecodeError, path & ": expected " & expected & ", got " & describe(node))

proc expectObject*(node: JsonNode, path: string) =
  ## Raises `DecodeError` unless `node` is a JSON object.
  if node.isNil or node.kind != JObject:
    decodeFail(path, "an object", node)

proc decodeValue*(node: JsonNode, _: typedesc[string], path: string): string =
  if node.isNil or node.kind != JString:
    decodeFail(path, "a string", node)
  node.str

proc decodeValue*(node: JsonNode, _: typedesc[int], path: string): int =
  if node.isNil or node.kind != JInt:
    decodeFail(path, "an integer", node)
  int(node.num)

proc decodeValue*(node: JsonNode, _: typedesc[float], path: string): float =
  if node.isNil or node.kind notin {JInt, JFloat}:
    decodeFail(path, "a number", node)
  node.getFloat

proc decodeValue*(node: JsonNode, _: typedesc[bool], path: string): bool =
  if node.isNil or node.kind != JBool:
    decodeFail(path, "a boolean", node)
  node.bval

proc decodeValue*(node: JsonNode, _: typedesc[JsonNode], path: string): JsonNode =
  ## Any JSON value, as it is (JSON null when it is absent).
  if node.isNil: newJNull() else: node

proc decodeValue*[T](node: JsonNode, _: typedesc[seq[T]], path: string): seq[T] =
  mixin decodeValue
  if node.isNil or node.kind != JArray:
    decodeFail(path, "an array", node)
  result = newSeqOfCap[T](node.len)
  for i, item in node.elems:
    result.add decodeValue(item, T, path & "[" & $i & "]")

proc decodeValue*[T](node: JsonNode, _: typedesc[Option[T]], path: string): Option[T] =
  mixin decodeValue
  if node.isNil or node.kind == JNull:
    none(T)
  else:
    some(decodeValue(node, T, path))
