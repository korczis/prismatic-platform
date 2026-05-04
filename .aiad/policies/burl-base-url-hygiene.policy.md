---
name: BURL — Base URL Hygiene
pillar: BURL
authority: P0 (BLOCKING — pre-commit + CI)
scope: sites/promo/templates/**, sites/promo/static/**/*.js, cases/_shared/*.js
created: 2026-05-04
last_updated: 2026-05-04
related_pillars: [HYGIENE, NLLB, RDME]
related_policies:
  - .aiad/policies/absolute-url-elimination-doctrine.policy.md
  - .aiad/policies/hygiene-repository-cleanliness.policy.md
enforcement:
  - pre-commit: .githooks/pre-commit.d/47-burl-base-url-hygiene (BLOCKING)
  - regression-test: sites/promo/tests/unit/cases-base-url-prefix.spec.js
  - playwright: sites/promo/tests/e2e/burl-live-links.spec.ts (planned)
  - ci: .github/workflows/promo-e2e.yml job=burl-static-scan (planned)
---

# BURL — Base URL Hygiene

> 🇨🇿 **Manažerské shrnutí**: Promo site se deployuje pod sub-cestu
> `/prismatic-promo/` na GitHub Pages. Absolutní URL cesty typu `/cases/foo`
> neresolvují na `https://prismatic-reality-com.github.io/prismatic-promo/cases/foo`
> ale na `https://prismatic-reality-com.github.io/cases/foo` → 404. Každý
> takový href v promo templates a JS MUSÍ projít přes `{{ config.base_url | safe }}`
> (Tera) nebo `window.__PROMO_BASE_URL` / `caseUrl()` helper (Alpine). Holé
> absolutní cesty na site sub-trees jsou ZAKÁZANÉ.

## Proclaimed Claim

> Every absolute `href`, `src`, `fetch()` URL, and `window.location` assignment
> in promo templates (`sites/promo/templates/**/*.html`), promo static JS
> (`sites/promo/static/**/*.js`), and case-shared JS (`cases/_shared/*.js`)
> that targets a site sub-tree (e.g. `/cases/`, `/blog/`, `/agents/`, `/api/`,
> `/js/`, `/css/`, `/static/`) MUST be prefixed with the deploy base URL.

## Why This Matters

GitHub Pages **project sites** (deployed at `https://<user>.github.io/<project>/`)
strip the project prefix from absolute paths. A bare `<a href="/cases/foo">` on
a page served at `…/prismatic-promo/cases/` resolves to `…/cases/foo` (host
root), not `…/prismatic-promo/cases/foo`. Result: **404 for the user**.

This bug has bitten the platform before (2026-05-04, all DD case dashboard links
on the public listing page broke in production). The fix is mechanical but easy
to forget when adding new templates or Alpine bindings — hence this doctrine.

## Banned Patterns (regex — canonical list, cited by hook)

The pre-commit hook + CI scan **fails** on any of:

| # | Pattern (Perl regex) | Example violation | Where caught |
|---|----------------------|-------------------|--------------|
| 1 | `href="\/(cases\|executive\|developers\|blog\|architecture\|js\|css\|static\|api\|agents\|hub\|kompendium\|lab\|osint\|glossary\|capabilities\|technologies\|registry\|about)\/` | `<a href="/cases/foo/">` | Tera+HTML |
| 2 | `src="\/(js\|css\|static\|cases\|images)\/` | `<script src="/js/foo.js">` | HTML |
| 3 | `:href="'\/(cases\|blog\|agents\|api\|js)\/` | Alpine `:href="'/cases/' + slug"` | Alpine attr |
| 4 | `fetch\(['"]\/(api\|cases\|js\|css\|static)\/` | JS `fetch('/api/foo')` | Plain JS |
| 5 | `window\.location(\.href)?\s*=\s*['"]\/(cases\|executive\|developers\|blog)\/` | `location.href = '/blog/'` | Plain JS |
| 6 | `window\.open\(\s*['"]\/(cases\|blog\|api)\/` | `window.open('/cases/x')` | Plain JS |

## Allowed Patterns

| Pattern | Use case |
|---------|----------|
| `href="{{ config.base_url \| safe }}/cases/..."` | Tera template |
| `<a href="{% raw %}{{ get_url(path='@/cases/_index.md') }}{% endraw %}">` | Tera (Zola helper) |
| `:href="caseUrl(c)"` / `:href="caseUrl(c, file)"` | Alpine on cases listing |
| `:href="absCaseUrl(c)"` | Alpine when full origin needed |
| `'BASE_PATH' + '/foo'` (where `BASE_PATH = window.__PROMO_BASE_URL pathname`) | Custom JS |
| `href="#anchor"` | Same-page anchor |
| `href="https://..."` | External URL |
| `href="mailto:..."` / `href="tel:..."` | Non-http schemes |
| `href="../foo"` / `href="./foo"` | Relative path (preserves prefix automatically) |

## Whitelist Annotation

Legitimate exceptions (rare; document the reason inline) bypass the hook via:

- **HTML/Tera**: `<!-- BURL_OK: <reason ≥10 chars> -->` on the prior line
- **JS**: `// BURL_OK: <reason ≥10 chars>` at end-of-line (or prior line)

Reason MUST be ≥10 chars and MUST NOT contain `TODO`, `FIXME`, `TBD`. The hook
rejects whitelist annotations that look like "we'll fix later" hand-waving.

**Examples of legitimate whitelist use**:
- A `sitemap.xml` template emitting absolute paths server-side (server has the
  base URL embedded in `loc` already)
- A redirect script that intentionally targets the host root for cross-deploy
  navigation
- A `<meta property="og:url">` tag where the value is computed from
  `config.base_url ~ "/full/path"` (already correct, just shaped differently)

## Implementation Patterns

### Tera (server-side, build-time)

```jinja
{# ✅ correct #}
<a href="{{ config.base_url | safe }}/cases/{{ slug }}/{{ d.dashboard_path }}"
   target="_blank">Open dashboard</a>

{# ✅ correct (zola helper, even safer for cross-references) #}
<a href="{{ get_url(path='@/cases/_index.md') }}">All cases</a>

{# ❌ FORBIDDEN — bare absolute path #}
<a href="/cases/{{ slug }}/index.html">Open dashboard</a>
```

### Alpine.js (client-side, runtime)

```html
<!-- Inject the base URL once per page (in the template that hosts the Alpine root) -->
<script>window.__PROMO_BASE_URL = "{{ config.base_url | safe }}";</script>

<section x-data="ddCases(payload)">
  <!-- ✅ correct: Alpine binding via helper -->
  <a :href="caseUrl(c)" target="_blank" rel="noopener">Open</a>

  <!-- ❌ FORBIDDEN: bare-string concatenation -->
  <a :href="'/cases/' + c.slug + '/' + c.dashboard_path">Open</a>
</section>
```

```js
// In the Alpine factory
function ddCases(payload) {
  return {
    cases: payload,
    baseUrl() {
      const u = window.__PROMO_BASE_URL || '';
      try { return u ? new URL(u).pathname.replace(/\/$/, '') : ''; } catch (e) { return ''; }
    },
    caseUrl(c, file) {
      const f = file || c.dashboard_path || 'index.html';
      return this.baseUrl() + '/cases/' + c.slug + '/' + f;
    },
    // ... rest
  };
}
```

### Plain JS (non-Alpine)

```js
// ✅ correct
function listingHref() {
  const p = location.pathname;
  const idx = p.indexOf('/cases/');
  if (idx >= 0) return p.substring(0, idx) + '/cases/';
  return 'https://prismatic-reality-com.github.io/prismatic-promo/cases/';
}

// ❌ FORBIDDEN — bare absolute path returned to a `<a href>` value
function listingHref() {
  return '/cases/';
}
```

## Enforcement Mechanisms (3 layers)

### 1. Pre-commit hook (BLOCKING)

`.githooks/pre-commit.d/47-burl-base-url-hygiene` greps STAGED files for the
banned patterns. Fails commit on any unannotated violation. Run on every
commit touching promo templates or static JS. **Bypass only via** explicit
`<!-- BURL_OK: ... -->` annotation (per above) or, in genuine emergencies,
`SKIP_PRECOMMIT_LAYER2=1` (which auditing logs flag).

### 2. Regression unit test

`sites/promo/tests/unit/cases-base-url-prefix.spec.js` (Jest spec, 7 cases)
asserts the cases listing template + bridge JS have the helpers + don't
regress to bare patterns. Runs in CI test stage.

### 3. CI live-link crawl (planned)

`sites/promo/tests/e2e/burl-live-links.spec.ts` (Playwright) crawls live
deploy `/cases/`, asserts every link returns 200. Runs after deploy on PR
preview / production.

## Violation Response Levels

| Level | Trigger | Response |
|-------|---------|----------|
| **L1 ADVISORY** | Single bare absolute path discovered after deploy | Open issue, fix in next commit, no rollback needed |
| **L2 BLOCKING** | Pre-commit / CI catches violation pre-merge | Block commit/PR until fixed or `BURL_OK`-annotated |
| **L3 INCIDENT** | Multiple bare paths slip through to production | Roll back deploy, investigate hook gaps, add hook tests |
| **L4 SYSTEMIC** | Recurring pattern across multiple PRs | Architecture review — consider type-safe URL builders |

## Doctrine Anchors (CLAUDE.md, pillar list)

Add **BURL** to the universal doctrine pillar chain:
```
3NL + NMND + NWB + FLLM + M5M + NCLB + TACH + ZERO + PERF + SEAL +
DEPS + DOCS + OTEL + GITL + KNOW + RDME + NLLB + HYGIENE + CZE + BURL
```
Pre-commit BLOCKING (now 9 pillars: ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME/**BURL**).

## See Also

- `.aiad/policies/absolute-url-elimination-doctrine.policy.md` — broader rule about not hardcoding hostnames
- `sites/promo/tests/unit/href_base_url_test.js` — existing complementary unit test
- `sites/promo/templates/cases/list.html` lines 37-43 — canonical reference implementation (`window.__PROMO_BASE_URL` injection)
- `cases/_shared/promo-bridge.js` — canonical reference implementation (pathname-aware `listingHref`)
