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

## Per-register records of 26185610

`res_26185610.json`, `ros_26185610.json`, `rzp_26185610.json` and `vr_26185610.json` belong to
the RES, ROS, RŽP and VR adapters; each test that reads one describes how it was captured.

[Up to fixtures](../README.md)
