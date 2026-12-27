## The tests of the client: `nimble test`. The client tests run against the mock of the API
## (tests/mock_server.py) when MOCK_URL is set (`MOCK_URL=http://127.0.0.1:<port> nimble test`); without it they
## are skipped and the decoding and address tests run alone.

import std/[json, options, os, strutils, unittest]
import exponentialcms_client

let mockUrl = getEnv("MOCK_URL")

proc mockClient(language = ""; imageAliases = ""; bearerToken = ""): Client =
  newClient(mockUrl & "/api/content/v1", language = language, imageAliases = imageAliases,
            bearerToken = bearerToken)

const
  contentJson = staticRead("fixtures/content.json")
  pageJson = staticRead("fixtures/page.json")
  versionJson = staticRead("fixtures/version.json")

suite "without the mock":
  test "the address of a request encodes the path and the query":
    let client = newClient("https://www.example.com/api/content/v1/")
    check client.url(["content", "remote", "a b/c"], [("lang", "eng-GB"), ("imageAliases", "original,large")]) ==
      "https://www.example.com/api/content/v1/content/remote/a%20b%2Fc?lang=eng-GB&imageAliases=original%2Clarge"

  test "a base URL that is not http or https is refused":
    expect ValueError:
      discard newClient("ftp://www.example.com/api")

  test "decodes the fixtures of the contract":
    let content = decodeValue(parseJson(contentJson), Content, "$")
    check content.remoteId == "9b47a1c2"
    check content.languages.len == 2
    check content.location.get.pathString == "/1/2/59/"
    let version = decodeValue(parseJson(versionJson), Version, "$")
    check version.graphql.schemaHash == some("5070c75d4671")
    let page = decodeValue(parseJson(pageJson), ContentPage, "$")
    check page.limit == 2
    check page.items[0].fieldAs("image", Image).get.alt.isNone

  test "a value that is not what the contract says names where it is":
    try:
      discard decodeValue(parseJson("""{"items": [{"id": "x"}]}"""), ContentPage, "$")
      fail()
    except DecodeError as e:
      check "$.items[0].id" in e.msg

  test "an enum value this client does not know is unknown":
    let problem = decodeValue(parseJson("""{"type":"about:blank","title":"t","status":400,"code":"new"}"""),
                              Problem, "$")
    check problem.code == ProblemCode.unknown
    check problem.`type` == "about:blank"

  test "a host that does not answer is a transport failure":
    let client = newClient("http://127.0.0.1:1/api/content/v1")
    try:
      discard client.getVersion()
      fail()
    except TransportError as e:
      check e.parent != nil

suite "against the mock":
  setup:
    if mockUrl.len == 0:
      skip()

  test "reads the version and the headers of the answer":
    if mockUrl.len > 0:
      let client = mockClient(language = "ger-DE")
      let version = client.getVersion()
      check version.value.api == 1
      check version.value.kernel == "6.0.15stable"
      check version.value.graphql.enabled
      check version.meta.etag == some("\"v1\"")
      check version.meta.cacheTags == some("exp-schema, c57 l59")
      check version.meta.requestId == some("req-7")
      check version.meta.rateLimitRemaining == some(99)
      check version.meta.schemaMatches == some(true)

  test "lists children with the parameters and the client defaults":
    if mockUrl.len > 0:
      let client = mockClient(language = "ger-DE", imageAliases = "original,large", bearerToken = "expk_test")
      let page =
        try:
          client.listChildren(2, limit = some(2), sort = some(Sort.NAME), order = some(Order.DESC),
                              class = some("article,folder"), depth = some(2))
        except ExponentialError as e:
          echo e.msg, ": ", e.body
          raise
      check page.value.items.len == 2
      check page.value.total == 42
      check page.value.nextCursor == some("ZXhwOjk=")
      check page.value.items[1].name == "Second"
      check page.value.links.prev.isNone
      let image = page.value.items[0].fieldAs("image", Image).get
      check image.width == some(800)
      check image.variations[0].alias == "large"
      check image.focalPoint.get.x == 50
      let related = page.value.items[0].fieldAs("related", seq[ContentReference]).get
      check related[0].mainLocationId == some(62)
      let intro = page.value.items[0].fieldAs("intro", RichText).get
      check intro.text == some("Hi")
      check intro.customTags[0].name == "factbox"
      check intro.customTags[0].attributes[0].value == some("Facts")
      check intro.customTags[0].children[0].name == "note"
      check intro.customTags[0].children[0].tag.isNone
      check intro.customTags[0].children[0].text == some("Nested")
      check page.value.items[0].fieldAs("empty", Image).isNone
      check page.value.items[0].fieldAs("missing", Image).isNone
      check page.value.items[0].fieldAs("title", string) == some("Hello")

  test "a request language replaces the client language, and a current ETag is not modified":
    if mockUrl.len > 0:
      let client = mockClient(language = "ger-DE")
      let content = client.getContent(57, lang = some("eng-GB"))
      check content.value.name == "Hello"
      check content.value.location.get.id == 59
      try:
        discard client.getContent(57, ifNoneMatch = content.meta.etag)
        fail()
      except NotModifiedError as e:
        check e.status == 304
        check e.meta.etag == some("\"v1\"")

  test "path parameters are percent-encoded":
    if mockUrl.len > 0:
      check mockClient().getContentByRemoteId("a b/c").value.id == 57

  test "resolves a path, searches and reads the contract document":
    if mockUrl.len > 0:
      let client = mockClient()
      # the alias as urlAlias and as path (the mock wants both)
      check client.resolve("/about/company").value.classIdentifier == "article"
      let page = client.search("hello world", parentLocationId = some(2), cursor = some("ZXhwOjk="))
      check page.value.items.len == 2
      check client.getOpenApiDocument().value["openapi"].getStr == "3.1.0"

  test "a POST with a JSON body, a POST without one, and a list parameter":
    if mockUrl.len > 0:
      let client = mockClient()
      let draft = client.editorialDraftsCreate(57,
        payload = some(EditorialDraftsCreateBody(fromVersion: some(3), language: some("eng-GB"))),
        ifMatch = some("\"c57-3\""))
      check draft.value.version == 4
      check draft.value.status == EditorialVersionStatus.draft
      check client.editorialDraftsPublish(57, 4).value.status == EditorialScheduleResultStatus.published
      try:
        discard client.accessCheck(@["content/read", "content/edit"])
        fail()
      except ForbiddenError as e:
        check e.status == 403
        check e.problem.get.code == ProblemCode.forbidden

  test "an error answer gives its problem details":
    if mockUrl.len > 0:
      let client = mockClient()
      try:
        discard client.getContent(999)
        fail()
      except NotFoundError as e:
        check e.status == 404
        check e.problem.get.code == ProblemCode.not_found
        check e.problem.get.detail == some("No content 999")
        check e.problem.get.requestId == some("req-mock")
      try:
        discard client.getContent(429)
        fail()
      except RateLimitedError as e:
        check e.retryAfter == some(30)
      try:
        discard client.getContent(400)
        fail()
      except BadRequestError as e:
        check e.problem.get.code == ProblemCode.unknown
      try:
        discard client.getContent(502)
        fail()
      except ServerError as e:
        check e.problem.isNone
        check e.body == "<h1>Bad gateway</h1>"
      try:
        discard client.getContent(500)
        fail()
      except InvalidResponseError as e:
        check e.status == 200
        check "$.id" in e.msg
