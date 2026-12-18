# Owner checklist: the Nimble package list

The release workflow (`.github/workflows/release.yml`) turns every tag `v<version>` into a GitHub release with the
source archive. Nimble has no upload and no account: a package is installed from its Git repository, and
`nimble install exponentialcms_client` (by name) works once the package is in the
[nim-lang/packages](https://github.com/nim-lang/packages) list. Until then a project requires it by URL
(`requires "https://github.com/se7enxweb/exponentialcms-client-nim#v0.0.2"`); Nimble 0.28 does not take
`nimble install <url>@#<tag>` for a package that is not in the list.

The name `exponentialcms_client` was free in `packages.json` on 2026-12-16. Every later version is picked up from the
tags by itself; the list is changed once.

**State (2026-12-17): waiting for the owner.** 0.0.1 and 0.0.2 are GitHub releases; the pull request below is prepared, not
opened.

## 1. The pull request to nim-lang/packages

From a GitHub account of the owner's choice (the se7enxweb organization cannot open pull requests itself; a member's
account does it):

1. Fork <https://github.com/nim-lang/packages> and create a branch `exponentialcms_client`.
2. Add this entry at the **end** of the array in `packages.json` (keep the file's formatting: two spaces, a comma after
   the entry before):

   ```json
   {
     "name": "exponentialcms_client",
     "url": "https://github.com/se7enxweb/exponentialcms-client-nim",
     "method": "git",
     "tags": [
       "exponential",
       "cms",
       "headless",
       "rest",
       "api",
       "client",
       "openapi"
     ],
     "description": "Client of the Exponential CMS content REST API, generated from the kernel's headless contract (OpenAPI 3.1)",
     "license": "MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later",
     "web": "https://github.com/se7enxweb/exponentialcms-client-nim"
   }
   ```

3. Open the pull request with the title `Add exponentialcms_client` and this text:

   > Adds exponentialcms_client, the Nim client of the Exponential CMS content REST API, generated from the kernel's
   > headless contract (OpenAPI 3.1). std/httpclient and std/json only; Nim 2.0 and 2.2; MIT OR LGPL-2.1-or-later OR
   > GPL-2.0-or-later. Released versions are tags v0.0.1 and on.

   The list's CI checks the entry (name, URL, license); a maintainer merges it, usually within days.

Or tell us to open it from an account you name, and we open exactly this.

## Afterwards

- `nimble install exponentialcms_client` and `requires "exponentialcms_client >= 0.0.1"` work; the README's Install
  section can then name the package instead of the URL.
- The entry is not changed for new versions. Only a move of the repository or a new license needs a pull request to
  the list again.
