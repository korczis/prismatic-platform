---
schema: knowledge/v1
id: czech-registry-silent-false-negatives
kind: knowledge
class: fact
title: Czech public registries return HTTP 200 with plausible but incomplete data in several ways
description: Default filters, session-bound links, fuzzy matching and deleted subjects that make OSINT and due diligence report "none found" wrongly.
status: verified
epistemics: observed
date: 2026-09-08
tags:
  - osint
  - due-diligence
  - czech-registries
  - false-negative
provenance:
  origin: authored
  derived_from:
    - file:apps/prismatic/lib/prismatic/osint/czech_legal/clients/commercial_register.ex
relations:
  - type: documents
    target: file:apps/prismatic/lib/prismatic/osint/czech_legal/clients/commercial_register.ex
---

# Czech registry silent false negatives

Each item answers HTTP 200 and looks like data. Treat an empty or short result as unproven
until a positive control and a second path agree.

## What was observed

- Obchodní rejstřík (or.justice.cz) person search defaults to `jenPlatne=PLATNE`, hiding
  history. A role from 2009-2011 in a company struck off in 2022 gave 0 results by default and
  1 with `jenPlatne=VSECHNY`. Send `VSECHNY` and a large `polozek`; a "first 50" banner means no
  total. Unknown parameters are ignored silently. Old entries can have an empty date of birth, so
  a parser requiring text there drops them. Pre-2008 konkurzy are on `upadci.justice.cz`.
- Sbírka listin download links are bound to the HTTP session. Fetched outside the page's cookie
  session they return HTTP 200 with an HTML "link expired" page; many files landed as HTML while
  the fetcher reported success. Use one cookie jar per document, send a Referer, and check the
  `%PDF-` magic bytes (financial statements may be valid XML attachments: check `<?xml` before
  discarding). Some documents have no link on the detail page; record UNKNOWN, not "absent".
  The detail page needs both `subjektId` and `spis` from the list page.
- ISIR: the lookup is fuzzy and diacritics-insensitive and substring-matches the name, so a
  non-empty result is not a hit; compare surname, forename and birth date on every row. A full
  name in the surname field matches nothing, which made person vetting come back clean. Without
  `aktualnost=AKTUALNI_I_UKONCENA` only active cases show; a "query too general" page has no
  count and is not zero. Many ISIR documents are scans.
- ARES has no person search and returns 404 for deleted subjects, so it cannot prove a subject
  never held a licence; say "no current licence". Person degree in a crawled graph is a lower
  bound.
- Expanding a graph by registered address pulls in virtual-office tenants; expand only seed
  companies, skip addresses with more than about 25 tenants, and pick the component with the
  most seeds, not the largest. A magistrate's mailing address is not a residence.
- Name search AND address search find entities a person-page start misses.
- Merger notices of the competition authority (ÚOHS), fund key-information documents, and a
  counterparty's own filings can name parties weeks before the commercial register does. An
  aggregator that matches a price list to the crown is a transcription, not a second source.

## How to apply

Run a positive control with a known hit for every source, compare against a second path, and
record "not found" only when both agree. In this repository the commercial-register client
already sends `jenPlatne=VSECHNY`.

## Verified

2026-10-18: `apps/prismatic/lib/prismatic/osint/czech_legal/clients/commercial_register.ex`
documents and sends `jenPlatne=VSECHNY` (lines 14, 100, 148). The remaining registry behaviour
is not re-checkable without live requests; recorded as observed between 2026-09-08 and
2026-10-08, and registries change.
