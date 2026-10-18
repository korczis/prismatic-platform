# infosoud fixtures

What the endpoints used by `Prismatic.OSINT.CzechLegal.Clients.CourtCases` answered on
**2026-10-18** (08:12–08:15 UTC), captured with `curl` and a desktop browser User-Agent, one request
per URL, for the offline tests of that client (GitLab #2094, package E). No personal data: no
party name was ever answered, because the source no longer answers that kind of request.

## Files

| File | Request | Answer | Verbatim |
|---|---|---|---|
| `search_do_post_301.html` | `POST https://infosoud.justice.cz/InfoSoud/public/search.do` (form `searchType=civil&partyName=Sberbank+CZ&courtType=all&maxResults=50`) | `301 Moved Permanently`, `Location: https://infosoud.gov.cz/InfoSoud`, `Server: Apache/2.4.65 (Win64)`, 240 bytes | yes |
| `app_shell.html` | `GET https://infosoud.gov.cz/InfoSoud` (the redirect target) | `200`, `text/html`, 18,235 bytes, md5 `2acf74e217fdfaec0e0c152e0108bbf3` | trimmed: the inline critical-CSS `<style>` block is replaced by a comment; everything else is verbatim |

`app_shell.html` is an Angular application shell: `<app-root></app-root>`, a `<noscript>`
stylesheet link and module scripts (`main-5VDMJMY7.js`, `polyfills-5CFQRCPP.js`). It has no
`<table>`, no `<tr>` and no result markup; the data is fetched later by JavaScript. `Req` follows
the 301 (turning the POST into a GET), so the old client received this page with status 200,
matched no rows and returned `{:ok, []}`. That is the silent false negative this change removes.

## robots.txt

`https://infosoud.justice.cz/robots.txt` redirects (301) to `https://infosoud.gov.cz/InfoSoud`,
and `https://infosoud.gov.cz/robots.txt` answers 200 with the same application shell
(md5 identical to `app_shell.html`). The host publishes no robots rules.

## Why there is no parser to test

The application bundle (`main-5VDMJMY7.js`, `chunk-KZJVN2ZT.js` "InformaceORizeniModule",
`chunk-NSREF7VL.js`, `chunk-UBGVRK27.js`, all fetched once as public static assets) shows:

- Infosoud looks a proceeding up by **court plus case number (spisová značka)**: senate number,
  register type, running number and year. Its validation messages are about those four parts
  (`RIZENI_VALIDATION_0001`–`0004`), its not-found message is
  `RIZENI_0000: "Hledaná spisová značka {} pro {} neexistuje."` There is no party-name search, so
  `search_civil/1`, `search_criminal/1` and `search_administrative/1` (which take a party name)
  cannot be answered by this source at all.
- The front end posts JSON to an internal, undocumented endpoint (`api/v1/rizeni/vyhledej`,
  relative to the host). It is not a published interface and was not called.
- No CAPTCHA reference was found in the fetched bundles.

`get_case_details/1` takes a case number only, while the source also needs the court. The client
therefore returns `{:error, :not_implemented}` for every lookup. An implementation needs a court
identifier, a decision to use the internal JSON endpoint (or a published interface), and captured
responses including a positive control.
