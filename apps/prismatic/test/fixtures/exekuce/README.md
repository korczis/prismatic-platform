# exekuce.cz fixtures

What the endpoints used by `Prismatic.OSINT.CzechLegal.Clients.Executors` answered on
**2026-10-18** (08:12–08:16 UTC), captured with `curl` and a desktop browser User-Agent, one request
per URL, for the offline tests of that client (GitLab #2094, package E). No personal data.

## Files

| File | Request | Answer | Verbatim |
|---|---|---|---|
| `robots.txt` | `GET https://www.exekuce.cz/robots.txt` | `200`, 59 bytes: `Disallow: /wp-admin/`, `Disallow: /wp-includes/` | yes |
| `vyhledavani_search_404.html` | `GET https://www.exekuce.cz/vyhledavani-search?jmeno=Sberbank+CZ&typ=debtor` | `404`, `text/html; charset=UTF-8`, 61,890 bytes, WordPress "Stránka nebyla nalezena" page | **trimmed** |
| `home_search_form.html` | `GET https://www.exekuce.cz/` | `200`, 93,013 bytes, WordPress 7.0.2 | **trimmed** |

`GET https://www.exekuce.cz/exekutorske-urady` (the client's office directory) answered the same
404 page, byte for byte (61,890 bytes, md5 `aaf3cb212e2a378d9fefea549ba7057f` for both), so it is not
stored twice.

### Trimming

- `vyhledavani_search_404.html` keeps the `<title>`, the generator meta tag and the complete
  `<main>` element (verbatim, whitespace preserved). Removed: inline styles, scripts, navigation,
  header, footer and the `<body>` class list beyond `error404`. The captured page contains no
  `<table>` and no `<tr>` anywhere.
- `home_search_form.html` keeps the `<title>`, the generator meta tag and the page's only
  `<form>` (verbatim): WordPress site search, `GET https://www.exekuce.cz/?s=...`. Removed:
  everything else, which is article teasers (debt advice, insolvency, GDPR) and navigation.

## What the site is

`www.exekuce.cz` is a WordPress article site about debt enforcement. It has no debtor search, no
proceeding detail pages and no directory of executor offices. Of the client's three endpoints,
`/vyhledavani-search` and `/exekutorske-urady` answered 404; `/detail/{case}` was not requested
(the client never had a case number from the site to ask for). The register
of enforcement proceedings is the Central Register of Enforcements (Centrální evidence exekucí),
run by the Chamber of Executors (Exekutorská komora ČR). It is not an anonymous free search, and it
was not fetched for this change.

The client therefore returns `{:error, :not_implemented}` for every lookup.
