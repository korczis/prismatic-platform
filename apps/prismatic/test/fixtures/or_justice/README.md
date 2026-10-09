# or.justice.cz fixtures

Pages of the Czech public register (Veřejný rejstřík, `https://or.justice.cz`), fetched on
**2026-10-08** with plain unauthenticated GET requests, for the parser and client tests of
`Prismatic.OSINT.CzechLegal.Clients.CommercialRegister` (GitLab #2093).

**These files are not verbatim copies.** Two things were changed after capture; both are described
below. Everything the parser reads about a *company* is real. Everything about a *natural person*
is invented.

## Files and source URLs

All URLs are relative to `https://or.justice.cz/ias/ui/`.

| File | Captured from | Subject |
|---|---|---|
| `search_ico_25725882.html` | `rejstrik-$firma?ico=25725882&jenPlatne=VSECHNY` | REDACTED a.s. |
| `search_ico_27927822.html` | `rejstrik-$firma?ico=27927822` | REDACTED HOLDING, SE |
| `search_ico_21612455.html` | `rejstrik-$firma?ico=21612455` | Nový Opatov s.r.o. |
| `search_ico_28194306_struck_off.html` | `rejstrik-$firma?ico=28194306&jenPlatne=VSECHNY` | FH INVEST SE (struck off, "Vymazáno") |
| `search_ico_00000019_zero_hits.html` | `rejstrik-$firma?ico=00000019` | a genuine zero-hit answer |
| `search_name_REDACTED_holding.html` | `rejstrik-$firma?nazev=REDACTED+HOLDING` | one hit |
| `search_name_REDACTED_first_50.html` | `rejstrik-$firma?nazev=REDACTED` | list cut off at "prvních 50" (shortened, see below) |
| `search_name_a_no_result_container.html` | `rejstrik-$firma?nazev=a` | refused query: HTTP 200 and the bare form, no result list |
| `extract_platny_515574.html` | `rejstrik-firma.vysledky?subjektId=515574&typ=PLATNY` | current extract, REDACTED a.s. |
| `extract_platny_329650.html` | `rejstrik-firma.vysledky?subjektId=329650&typ=PLATNY` | current extract, REDACTED HOLDING, SE |
| `extract_platny_1239464.html` | `rejstrik-firma.vysledky?subjektId=1239464&typ=PLATNY` | current extract, Nový Opatov s.r.o. |
| `extract_invalid_subjekt_id.html` | `rejstrik-firma.vysledky?subjektId=999999999&typ=PLATNY` | the register's "Nenalezeno" page |

## Change 1 — natural persons are synthetic

The three extracts list members of statutory and supervisory bodies. Every such person was
replaced: **name, date of birth and home address are invented** and belong to nobody. The same
real person is replaced by the same synthetic person in every file. Markup and Czech formats are
unchanged (`dat. nar. 14. března 1971`; `ulice č.p./č.o., část obce, PSČ obec`). Academic titles
(`Ing.`, `Mgr.`, `JUDr.`) and the role labels are as captured.

| Synthetic person | Date of birth | Address | Appears in |
|---|---|---|---|
| KAREL SMYŠLENÝ | 14. března 1971 | Smyšlená 101/11, Vzorov, 199 01 Praha 9 | `extract_platny_515574`, `extract_platny_329650` |
| PETR VZOROVÝ | 5. května 1972 | Vzorová 202/12, Vzorov, 199 02 Praha 9 | `extract_platny_329650`, `extract_platny_1239464` |
| JIŘÍ PŘÍKLADNÝ | 9. září 1970 | Příkladná 303/13, Vzorov, 199 03 Praha 9 | `extract_platny_329650` |
| MARTIN ZKUŠEBNÍ | 11. listopadu 1969 | Zkušební 404/14, Vzorov, 199 04 Praha 9 | `extract_platny_329650` |
| ONDŘEJ UKÁZKOVÝ | 3. února 1975 | Ukázková 505/15, Vzorov, 199 05 Praha 9 | `extract_platny_329650` |
| LUKÁŠ NEEXISTUJÍCÍ | 7. června 1976 | Neexistující 606/16, Vzorov, 199 06 Praha 9 | `extract_platny_329650` |
| EVA SMYŠLENÁ | 21. října 1989 | Vymyšlená 707, Vzorov u Fiktivní Vsi, 499 01 Fiktivní Ves | `extract_platny_329650` |
| DAVID TESTOVACÍ | 17. dubna 1977 | Testovací 808/18, Vzorov, 199 08 Praha 9 | `extract_platny_1239464` |

Do not treat any officer name, birth date or personal address in these files as register data.

**Left as captured (real):** company names, IČO, legal forms, file numbers and courts, registered
offices of companies, share capital and shares, objects of business, "Ostatní skutečnosti", the
company shareholders (legal entities), and all dates of company events — registration dates,
"Den vzniku funkce", "Den vzniku členství". The search-result pages list companies only and
contain no natural person. `../ares/ekonomicke_subjekty_25725882.json` is the unmodified ARES
record of REDACTED a.s. and names no natural person either.

## Change 2 — page chrome removed

To keep the files small, everything the parser never reads was removed:

- the `<head>` content except `<title>` (scripts, stylesheets, icons); a `<meta charset>` was added,
- every `<script>` and `<style>` element and every HTML comment (the site ships commented-out
  Wicket templates inside the extract),
- the announcement banner (`div.iq_alert`), the logo header (`#page-h`) and the footer with its
  link lists (`#page-f`),
- the search form (`form.search-form`) on pages that have a result list; on the bare-form page
  (`search_name_a_no_result_container.html`) the form is kept; only the `<option>` lists of its two
  long selects (legal form, register court) are removed, so the "Typ hledání v názvu" options
  (`CONTAINS` = "Dle začátku slov", `STARTS_WITH` = "Od začátku") are still there,
- indentation and blank lines.

The result containers are intact with their original elements, classes, attributes and text:
`#SearchResults` (heading with the stated count, `div.search-results`, every `li.result`) and
`div.vypis-c` (every `.aunp-content` entry).

`search_name_REDACTED_first_50.html` additionally keeps only the **first 5 of its 50 result rows**.
Its heading still reads "Počet nalezených subjektů: prvních 50", so on its own the file is a page
that states 50 and holds 5 — the parser rejects that as a count mismatch, and a test asserts
exactly this. Tests that need the complete cut-off page call
`Prismatic.OrJusticeFixtures.first_50_page/0`, which repeats the five stored rows ten times with
offset `subjektId`s; rows 6–50 of that page are copies, not captured data.

Sizes: the twelve pages were 368,546 bytes as captured and are 73,404 bytes now.
