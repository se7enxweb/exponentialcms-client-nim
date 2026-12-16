## A project that takes the client as its users do (nimble install), built in CI.

import exponentialcms_client

let client = newClient("https://www.example.com/api/content/v1", language = "eng-GB")
doAssert client.url(["content", "remote", "a b"], [("lang", "eng-GB")]) ==
  "https://www.example.com/api/content/v1/content/remote/a%20b?lang=eng-GB"
doAssert schemaHash.len == 12
echo "consumer: exponentialcms_client ", version, ", schema ", schemaHash
