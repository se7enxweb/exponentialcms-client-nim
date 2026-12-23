## The part every operation shares: the client and its settings, the address and headers of a request, the
## exchange on std/httpclient and the reading of the answer.

import std/[httpclient, json, options, strutils, uri]
import ./decode, ./models

const
  version* = "0.0.2"
    ## The version of this client.
  defaultUserAgent* = "exponentialcms-client-nim/" & version
    ## The `User-Agent` of every request unless `newClient` is given another.

type
  Meta* = object
    ## The headers of an answer.
    status*: int ## The HTTP status.
    etag*: Option[string] ## `ETag`: give it as `ifNoneMatch` to get `NotModifiedError` while it is current.
    schemaHash*: Option[string] ## `X-Exponential-Schema`: the schema hash of the contract the answer follows.
    cacheTags*: Option[string] ## `X-Exponential-Cache-Tags`: the cache tags of the answer, for purging.
    requestId*: Option[string] ## `X-Request-Id`: the id the installation logged the request with.
    rateLimitRemaining*: Option[int] ## `X-RateLimit-Remaining`.
    retryAfter*: Option[int] ## `Retry-After`, in seconds.

  ApiResponse*[T] = object
    ## The value of an answer and its headers.
    value*: T
    meta*: Meta

  ExponentialError* = object of CatchableError
    ## An operation that failed. An answer with an error status is one of the subtypes up to
    ## `UnexpectedStatusError`, with its status, problem details (RFC 9457), body and headers. A 2xx answer that is
    ## not what the contract says is `InvalidResponseError`; a failure below HTTP (DNS, TCP, TLS, a timeout) is
    ## `TransportError`, with the error of std/httpclient as `parent`.
    operation*: string ## The operation (`getContent`).
    status*: int ## The HTTP status; 0 for a `TransportError`.
    problem*: Option[Problem] ## The problem details of an `application/problem+json` answer.
    body*: string ## The body of the answer.
    meta*: Meta ## The headers of the answer.
  NotModifiedError* = object of ExponentialError ## 304: the ETag given as `ifNoneMatch` is current.
  BadRequestError* = object of ExponentialError ## 400: a parameter is not valid.
  UnauthorizedError* = object of ExponentialError ## 401: the key or token is not valid.
  ForbiddenError* = object of ExponentialError ## 403: not allowed for this user.
  NotFoundError* = object of ExponentialError ## 404: not there, or not readable by this user.
  NotAcceptableError* = object of ExponentialError ## 406: the API cannot answer in JSON.
  RateLimitedError* = object of ExponentialError ## 429: over the rate limit; `retryAfter` says when to try again.
  DisabledError* = object of ExponentialError ## The API is switched off on the installation (problem code `disabled`).
  ServerError* = object of ExponentialError ## 5xx: the installation failed.
  UnexpectedStatusError* = object of ExponentialError ## Any other status that is not 2xx (a redirect, with a token).
  InvalidResponseError* = object of ExponentialError ## A 2xx answer that is not what the contract says.
  TransportError* = object of ExponentialError ## The request failed below HTTP; see `parent`.

  Client* = ref object
    ## The client of an installation's content REST API (`https://www.example.com/api/content/v1`). Not
    ## thread-safe: give each thread its own.
    baseUrl*: string ## The API of the installation, without a slash at the end.
    language*: string ## The translation every content operation reads unless it sets `lang`; "" for the default.
    imageAliases*: string ## The image aliases every image field lists unless a request sets its own; "" for the default.
    bearerToken: string
    http*: HttpClient ## The std/httpclient the requests are sent with.

proc schemaMatches*(meta: Meta): Option[bool] =
  ## Whether the answer follows the contract this client was generated from (`schemaHash`); none when the answer
  ## has no `X-Exponential-Schema`.
  if meta.schemaHash.isNone: none(bool) else: some(meta.schemaHash.get == models.schemaHash)

proc retryAfter*(error: ref ExponentialError): Option[int] =
  ## `Retry-After` of the answer, in seconds.
  error.meta.retryAfter

proc newClient*(baseUrl: string; language = ""; imageAliases = ""; bearerToken = "";
                userAgent = defaultUserAgent; timeout = -1; proxy: Proxy = nil): Client =
  ## A client of the API at `baseUrl` (`https://www.example.com/api/content/v1`).
  ##
  ## - `language`, `imageAliases`: what every request reads unless it sets its own (`lang`, `imageAliases`).
  ## - `bearerToken`: a personal API key (`expk_...`, scope `read` or `graphql:read`) or an OAuth2 access token,
  ##   sent as `Authorization: Bearer <token>`. Without one the requests run as the anonymous user. With one,
  ##   redirects are not followed, so the token never goes to another host (a 3xx is `UnexpectedStatusError`).
  ## - `timeout` in milliseconds (-1: none) and `proxy`. An https address needs `-d:ssl`; its certificate is
  ##   checked against the system's root certificates.
  let parsed = parseUri(baseUrl)
  if parsed.scheme notin ["http", "https"] or parsed.hostname.len == 0 or parsed.query.len > 0:
    raise newException(ValueError, "not an http or https address of an API: " & baseUrl)
  let redirects = if bearerToken.len > 0: 0 else: 5
  let http = newHttpClient(userAgent = userAgent, maxRedirects = redirects, proxy = proxy, timeout = timeout)
  Client(baseUrl: baseUrl.strip(leading = false, chars = {'/'}), language: language,
         imageAliases: imageAliases, bearerToken: bearerToken, http: http)

proc close*(client: Client) =
  ## Closes the connection of the client.
  client.http.close()

proc url*(client: Client; path: openArray[string]; query: openArray[(string, string)]): string =
  ## The address of a request: the base URL, the path segments percent-encoded, the query.
  result = client.baseUrl
  for segment in path:
    result.add '/'
    result.add encodeUrl(segment, usePlus = false)
  for i in 0 ..< query.len:
    result.add(if i == 0: '?' else: '&')
    result.add encodeUrl(query[i][0], usePlus = false)
    result.add '='
    result.add encodeUrl(query[i][1], usePlus = false)

proc header(headers: HttpHeaders; name: string): Option[string] =
  if headers.isNil or not headers.hasKey(name): none(string)
  else: some(headers[name, 0].strip)

proc number(text: Option[string]): Option[int] =
  if text.isNone: return none(int)
  try: some(parseInt(text.get)) except ValueError: none(int)

proc readMeta(status: int; headers: HttpHeaders): Meta =
  Meta(status: status,
       etag: header(headers, "ETag"),
       schemaHash: header(headers, "X-Exponential-Schema"),
       cacheTags: header(headers, "X-Exponential-Cache-Tags"),
       requestId: header(headers, "X-Request-Id"),
       rateLimitRemaining: number(header(headers, "X-RateLimit-Remaining")),
       retryAfter: number(header(headers, "Retry-After")))

proc failure(operation: string; meta: Meta; body, contentType: string): ref ExponentialError =
  var problem = none(Problem)
  if meta.status != 304 and body.len > 0 and "json" in contentType.toLowerAscii:
    try:
      problem = some(decodeValue(parseJson(body), Problem, "$"))
    except CatchableError:
      discard
  if problem.isSome and problem.get.code == ProblemCode.disabled:
    result = new DisabledError
  else:
    case meta.status
    of 304: result = new NotModifiedError
    of 400: result = new BadRequestError
    of 401: result = new UnauthorizedError
    of 403: result = new ForbiddenError
    of 404: result = new NotFoundError
    of 406: result = new NotAcceptableError
    of 429: result = new RateLimitedError
    of 500..599: result = new ServerError
    else: result = new UnexpectedStatusError
  result.operation = operation
  result.status = meta.status
  result.problem = problem
  result.body = body
  result.meta = meta
  result.msg = operation & ": status " & $meta.status
  if problem.isSome:
    result.msg.add ", " & $problem.get.code & ": " & problem.get.title
    if problem.get.detail.isSome:
      result.msg.add " (" & problem.get.detail.get & ")"

proc execute*[T](client: Client; operation: string; path: openArray[string]; query: seq[(string, string)];
                 acceptsLanguage, acceptsImageAliases: bool; ifNoneMatch: Option[string];
                 answer: typedesc[T]; httpMethod = HttpGet; requestBody = none(string);
                 ifMatch = none(string)): ApiResponse[T] =
  ## Sends the request of an operation and reads its answer as a `T`. The generated operations call it.
  mixin decodeValue
  var params = query
  var given = false
  for item in params:
    if item[0] == "lang": given = true
  if acceptsLanguage and client.language.len > 0 and not given:
    params.add(("lang", client.language))
  given = false
  for item in params:
    if item[0] == "imageAliases": given = true
  if acceptsImageAliases and client.imageAliases.len > 0 and not given:
    params.add(("imageAliases", client.imageAliases))
  let address = client.url(path, params)
  let headers = newHttpHeaders({"Accept": "application/json"})
  if client.bearerToken.len > 0:
    headers["Authorization"] = "Bearer " & client.bearerToken
  if requestBody.isSome:
    headers["Content-Type"] = "application/json"
  if ifNoneMatch.isSome:
    headers["If-None-Match"] = ifNoneMatch.get
    # A 304 has no body and, from many servers, neither Content-Length nor Connection: std/httpclient then reads
    # until the connection closes. Asking the server to close it ends the answer at its headers.
    headers["Connection"] = "close"
  if ifMatch.isSome:
    # the ETag a write is about: 412 when it changed since
    headers["If-Match"] = ifMatch.get
  var status: int
  var body: string
  var answerHeaders: HttpHeaders
  try:
    # A POST, PUT, PATCH or DELETE sends its body (none: Content-Length 0)
    let answer = client.http.request(address, httpMethod, body = requestBody.get(""), headers = headers)
    status = answer.code.int
    answerHeaders = answer.headers
    body = answer.body
  except CatchableError as e:
    var failed = newException(TransportError, operation & ": " & e.msg, e)
    failed.operation = operation
    raise failed
  let meta = readMeta(status, answerHeaders)
  if status < 200 or status > 299:
    raise failure(operation, meta, body, header(answerHeaders, "Content-Type").get(""))
  try:
    result = ApiResponse[T](value: decodeValue(parseJson(body), T, "$"), meta: meta)
  except JsonParsingError, DecodeError, ValueError:
    var invalid = newException(InvalidResponseError, operation & ": " & getCurrentExceptionMsg(), getCurrentException())
    invalid.operation = operation
    invalid.status = status
    invalid.body = body
    invalid.meta = meta
    raise invalid
