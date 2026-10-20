# ARES fixtures

Responses of the public ARES v3 REST API (`https://ares.gov.cz/ekonomicke-subjekty-v-be/rest`),
fetched with plain unauthenticated requests, for the offline tests of the ARES adapters in this
app. Every file is an unmodified response body unless the test that reads it says otherwise.

## Base records and code list (GitLab #2104)

Byte-for-byte copies of the canonical files in `apps/prismatic/test/fixtures/ares/` (captured
for #2094 package C; their README records the requests). They are copied, not referenced,
because `prismatic_osint_sources` does not depend on `:prismatic`, and its tests must run from
this app alone. If the canonical files are re-captured, copy them again and update the md5
column.

| File | Subject | Why it is here | Bytes | md5 |
|---|---|---|---|---|
| `ekonomicke_subjekty_00177041.json` | Škoda Auto a.s. | VAT payer (`stavZdrojeDph` = `AKTIVNI`), legal form `121`, `czNace` codes | 5,822 | `b20455aad95828e2e7b3f7052f4093cc` |
| `ekonomicke_subjekty_25083325.json` | Sberbank CZ, a.s. v likvidaci | VAT payer, a single `czNace` code | 3,961 | `987de7b21b337c826f60869df0ef62a8` |
| `ekonomicke_subjekty_45317054.json` | Komerční banka, a.s. | VAT payer through a VAT group only: no `dic`, `dicSkDph` = `CZ699001182`, `stavZdrojeDph` = `NEEXISTUJICI`, `stavZdrojeSkDph` = `AKTIVNI` | 4,833 | `b81749f4b8e3f38967615869ce284a60` |
| `ciselnik_pravni_forma_res.json` | PravniForma code list (zdroj `res`) | the names behind `Ares.legal_form_names/0` | 20,532 | `e7f844992c00c16a00aad1ff4484296d` |

None of these files names a natural person.

What the base record carries: `pravniForma` is a three-digit code string (no name), VAT is
visible only as `seznamRegistraci.stavZdrojeDph` / `stavZdrojeSkDph`, the termination date is
`datumZaniku`, and activities are CZ-NACE codes (`czNace`) without names. There is no
`platceDph`, `datumZanikuCinnosti`, `cinnosti` or `ekonomickeAktivity`.

## Search answers (GitLab #2122)

Unmodified bodies of `POST ekonomicke-subjekty/vyhledat`, fetched 2026-10-20 02:53–02:54 UTC.
The two pages are byte-for-byte copies of the canonical files in
`apps/prismatic/test/fixtures/ares/` (their README records the requests); the 400 answer exists
only here.

| File | Request body | What it shows | Bytes | md5 |
|---|---|---|---|---|
| `vyhledat_skoda_121_pocet2.json` | `{"obchodniJmeno":"Škoda","pravniForma":["121"],"start":0,"pocet":2}` | a truncated page: `pocetCelkem` 12, two subjects returned | 8,001 | `41276edfb40fe3fa1e0aa6b0bce646c9` |
| `vyhledat_skoda_auto_121.json` | `{"obchodniJmeno":"Škoda Auto","pravniForma":["121"],"start":0,"pocet":10}` | a complete page: `pocetCelkem` 1, one subject returned | 5,863 | `440ce56b901b4f67bcf9c11434e510c0` |
| `vyhledat_jmeno_400.json` | `{"jmeno":"Novák","start":0,"pocet":1}` | HTTP 400 `CHYBA_VSTUPU` / `VSTUP_PRAZDNY`: ARES ignores `jmeno` and sees an empty filter | 156 | `0e9806cefd4fad6ec25d2a8bda1924db` |

The pages are filtered to legal form `121` (akciová společnost), so no sole trader, whose business
name is a natural person's name, appears in them. The 400 answer names no subject.

## Per-register records of 26185610

`res_26185610.json`, `ros_26185610.json`, `rzp_26185610.json` and `vr_26185610.json` belong to
the RES, ROS, RŽP and VR adapters; each test that reads one describes how it was captured.

[Up to fixtures](../README.md)
