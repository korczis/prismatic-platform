# ISIR fixtures

Result pages of the Czech insolvency register (`https://isir.justice.cz`), fetched on
**2026-10-08** with plain unauthenticated GET requests, for the tests of
`Prismatic.Registries.JusticeClient.search_insolvency/1` (GitLab #2093).

| File | Captured from (`/isir/ueu/vysledek_lustrace.do?…`) | What it is |
|---|---|---|
| `lustrace_ic_25083325_one_debtor.html` | `ic=25083325&aktualnost=AKTUALNI_I_UKONCENA&rowsAtOnce=50` | one debtor: Sberbank CZ, a.s. v likvidaci, "Prohlášený konkurs" |
| `lustrace_ic_25725882_zero_debtors.html` | `ic=25725882&aktualnost=AKTUALNI_I_UKONCENA&rowsAtOnce=50` | a genuine zero answer; the page states "POČET NALEZENÝCH DLUŽNÍKŮ 0" |
| `lustrace_nazev_a_too_general.html` | `nazev_osoby=a&aktualnost=AKTUALNI_I_UKONCENA&rowsAtOnce=50` | the "Zadaný dotaz je příliš obecný" rejection (HTTP 200, no result list) |

**These files are not verbatim copies.** Only the page's content block (`div.mainBody`) is kept,
unchanged apart from removed indentation and blank lines. Removed: the `<head>` content except
`<title>` (a `<meta charset>` was added), the header, the "Zpět" link and footer menu, scripts and
HTML comments.

**No natural person appears in these files**, so nothing was substituted: the only debtor is a
company, and its "Rodné číslo / Datum nar." field is empty as captured. Company name, IČO, case
number, court, address and case status are real.

Sizes as captured / now: 9,253 → 2,831 bytes, 6,194 → 1,534 bytes, 3,522 → 443 bytes.

## No person page was captured (#2094)

`https://isir.justice.cz/robots.txt` reads `User-agent: *` / `Disallow: /` (checked 2026-10-18),
so no further page was fetched for the person-search tests. Their page is synthetic:
`Prismatic.OrJusticeFixtures.isir_person_page/3` rewrites the one-debtor page above with a
made-up natural person (name, birth date, address). The first-name field name `jmeno_osoby`
used by `JusticeClient.search_person_insolvency_page/1` was read from the public search form
(`/isir/common/index.do`) on 2026-10-18; that form page is not stored here.
