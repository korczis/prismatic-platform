# Http

HTTP boundary helpers shared by the source adapters.

_Path: `apps/prismatic_osint_sources/lib/prismatic_osint_sources/http`_

## Navigation

- **Parent**: [prismatic_osint_sources/](../README.md)
- **Children**: (leaf directory) # RDME:NO_CHILDREN

## Modules

- `PrismaticOsintSources.Http.ContentEncoding` (`content_encoding.ex`) - refuses a
  `Req.Response` whose body Req left compressed (an unsupported `content-encoding`,
  or a request sent without `compressed: true`), so an adapter returns
  `{:error, {:undecoded_content_encoding, codecs}}` instead of parsing compressed
  bytes into an empty result (#2095).

## Invariants

- Call `ensure_decoded/1` on every successful response before parsing its body.
- Never answer an undecodable body with `{:ok, []}`: absence of records must mean
  the page was read and contained none.

[Up to prismatic_osint_sources](../../../README.md)
