# ARES v3 fixtures

Responses of the public ARES v3 REST API (`https://ares.gov.cz/ekonomicke-subjekty-v-be/rest`),
fetched with plain unauthenticated requests. Every file is the **unmodified response body**, byte for
byte. They hold registry data about legal entities only — company names, IČO, DIČ, registered
offices, legal-form codes, CZ-NACE codes, file numbers and per-source registration states. None of
them names a natural person.

| File | Request | Fetched (UTC) | Subject | Why it is here |
|---|---|---|---|---|
| `ekonomicke_subjekty_25725882.json` | `GET ekonomicke-subjekty/25725882` | 2026-10-08 | REDACTED a.s. | public-register tests (#2093) |
| `ekonomicke_subjekty_00177041.json` | `GET ekonomicke-subjekty/00177041` | 2026-10-18 05:13 | Škoda Auto a.s. | VAT payer (`stavZdrojeDph` = `AKTIVNI`), no insolvency (`stavZdrojeIr` = `NEEXISTUJICI`), VR file mark |
| `ekonomicke_subjekty_25083325.json` | `GET ekonomicke-subjekty/25083325` | 2026-10-18 05:13 | Sberbank CZ, a.s. v likvidaci | insolvency (`stavZdrojeIr` = `AKTIVNI`) |
| `ekonomicke_subjekty_45317054.json` | `GET ekonomicke-subjekty/45317054` | 2026-10-18 05:18 | Komerční banka, a.s. | VAT payer through a VAT group only: `dic` is null, `dicSkDph` = `CZ699001182`, `stavZdrojeDph` = `NEEXISTUJICI`, `stavZdrojeSkDph` = `AKTIVNI` |
| `ciselnik_pravni_forma_res.json` | `POST ciselniky-nazevniky/vyhledat` `{"kodCiselniku":"PravniForma","zdrojCiselniku":"res"}` | 2026-10-18 05:18 | code list | names behind the `pravniForma` code |
| `ciselnik_stav_zdroje_com.json` | `POST ciselniky-nazevniky/vyhledat` `{"kodCiselniku":"StavZdroje","zdrojCiselniku":"com"}` | 2026-10-18 05:19 | code list | the values a `seznamRegistraci.stavZdroje*` field can take |

## What the base record does and does not carry

Checked against the captured records and the live OpenAPI schema (`v3/api-docs`, schema
`EkonomickySubjekt`) on 2026-10-18:

- `pravniForma` is a bare three-digit code string, not a `{kod, nazev}` object.
- There is no `platceDph` and no `insolvencniRizeni`. VAT and insolvency are visible only as the
  subject's state in a source: `seznamRegistraci.stavZdrojeDph` (VAT payer register),
  `stavZdrojeSkDph` (VAT group register) and `stavZdrojeIr` (insolvency register, ISIR).
- The termination date is `datumZaniku`, not `datumZanikuCinnosti`.
- Economic activities are CZ-NACE codes (`czNace`, `czNace2008`) without names; there is no
  `ekonomickeAktivity`.
- Subject state (`stavSubjektu`), share capital (`zakladniKapital`), statutory bodies
  (`statutarniOrgany`) and the court registration live in the VR source
  (`ekonomicke-subjekty-vr/{ico}`); establishments (`provozovny`) live in the RŽP source. The base
  record carries only the VR file mark, in `dalsiUdaje[datovyZdroj = "vr"].spisovaZnacka`.

To settle where those fields live, the VR records of Škoda Auto a.s. (00177041, 147 KB),
ČEZ, a. s. (45274649, 517 KB) and Sberbank CZ (25083325, 171 KB) were also fetched on 2026-10-18,
together with ČEZ's base record. They list many natural persons with birth dates and home addresses
and are deliberately **not** stored here; `Prismatic.Registries.AresClient` does not read the VR
source (see its moduledoc).
