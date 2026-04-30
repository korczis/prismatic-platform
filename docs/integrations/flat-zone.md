# Flat Zone integrace — runbook

> 🇨🇿 **Autorizovaná B2B integrace** s Flat Zone Studio (FLAT ZONE s.r.o.)
> pro AI prodejní agenty klienta Nový Zeleneč a.s.

**Owner**: Tomáš Korčák ([korcak@REDACTED](mailto:korcak@REDACTED))
**Vendor contact**: Vít Soural ([vit.soural@flatzone.cz](mailto:vit.soural@flatzone.cz)), Jakub Hynek ([hynek.jakub@flatzone.cz](mailto:hynek.jakub@flatzone.cz))
**Studio access**: korcak@REDACTED, nakladal@REDACTED, karel@arkadialabs.io (přidáno 2026-04-28 Hynkem)
**Implementation**: [apps/prismatic_flatzone](../../apps/prismatic_flatzone/CLAUDE.md)

## Co integrujeme

Flat Zone Studio (`studio.flatzone.cz`) je SaaS pro real-estate market analytics
v ČR — agreguje data o nabízených/prodaných bytových jednotkách, vývoji cen,
geografické distribuci. Vendor exponuje GraphQL API (`api.flatzone.cz/graphql/`)
pro programmatic access — **interní bez SLA**, dle Víta Sourala.

**Workflow** (dle dodavatelské dokumentace):

1. Operátor v UI Studia (`studio.flatzone.cz/reports/{id}`) vytvoří/spustí report
   s konkrétními filtry (Praha-východ, byty 60-90m², 2025-2026...)
2. Naše strana volá GraphQL `report(id).lastRun.results(componentIds)` —
   vrací seznam dataUrl signed URLs (jeden per komponenta)
3. Pro každý dataUrl stáhneme raw payload (JSON/CSV) → parsujeme → cachujeme
4. AI agent skrze `PrismaticFlatzone.Tool.execute/1` čte sub-millisekundově z ETS

## Architektura

```
┌──────────────────────────────────────────────────────────────────────┐
│ AI Sales Agent (Nabla / Nexus / dedicated)                           │
└────────────────────────┬─────────────────────────────────────────────┘
                         │ tool call: flatzone_market_data
                         ▼
┌──────────────────────────────────────────────────────────────────────┐
│ PrismaticFlatzone.Tool.execute/1                                     │
│  ├─ cache hit  → return summary (sub-ms latency)                     │
│  └─ cache miss → fall through to Reports.fetch/2                     │
└────────────────────────┬─────────────────────────────────────────────┘
                         │
                         ▼
┌──────────────────────────────────────────────────────────────────────┐
│ PrismaticFlatzone.Reports                                            │
│  Client.fetch_results → DataUrlFetcher.fetch → Cache.put             │
└────────────────────────┬─────────────────────────────────────────────┘
                         │ GraphQL POST /graphql/
                         │ Authorization: Bearer <JWT>
                         ▼
┌──────────────────────────────────────────────────────────────────────┐
│ api.flatzone.cz                                                      │
│  ReportResults query → { lastRun.results[].dataUrl }                 │
└────────────────────────┬─────────────────────────────────────────────┘
                         │ GET signed URL (no Auth header)
                         ▼
┌──────────────────────────────────────────────────────────────────────┐
│ Signed S3/CDN endpoint                                               │
│  raw JSON/CSV market data                                            │
└──────────────────────────────────────────────────────────────────────┘
```

**Side channel — Oban refresh worker** (background):

```
Oban scheduler (every refresh_interval_ms) → RefreshWorker.perform/1
  ├─ for each report_id in :report_ids config
  │  ├─ cache fresh?  → skip
  │  └─ cache stale?  → Reports.fetch (same path as above)
```

**Side channel — DD bridge** (on-demand):

```
DDBridge.enrich_with_market_data(asset, report_id)
  ├─ Cache.get(report_id) || Reports.fetch
  └─ asset["analysis"]["flatzone_pricing"] ← extracted comparable_price_per_m2
```

## Authentication

Vendor používá **JWT Bearer token** získaný přes login mutaci:

```graphql
mutation Login($usernameOrEmail: String!, $password: String!) {
  login(usernameOrEmail: $usernameOrEmail, password: $password) {
    token         # JWT — krátký TTL
    refreshToken  # Long-lived rotation token
  }
}
```

Token rotation:

```graphql
mutation RefreshAuthToken($refreshToken: String!) {
  refreshAuthToken(refreshToken: $refreshToken) {
    token
    refreshToken  # Nový refresh — invaliduje starý
  }
}
```

**Naše implementace** v `PrismaticFlatzone.AuthManager`:

- Auto-login při `Application.start/2` (pokud `:username`/`:password` v config)
- Lazy refresh při `current_token/0` volání s 60s safety margin před `exp`
- JWT `exp` claim dekódujeme přes `Base.url_decode64` + `Jason.decode` (bez ověření podpisu — server side concern)
- Refresh fail → automatic re-login → `:authentication_failed` jako terminal state
- Credentials NIKDY v GenServer state (mitigace memory exposure)

## Konfigurace (production runtime.exs)

```elixir
config :prismatic_flatzone,
  # Auth: pokud chceš auto-managed JWT (preferred)
  username:  System.get_env("FLATZONE_USERNAME"),
  password:  System.get_env("FLATZONE_PASSWORD"),

  # Auth fallback: pokud chceš statický token bez AuthManager
  api_token: System.get_env("FLATZONE_API_TOKEN"),

  # Endpoint
  base_url:     System.get_env("FLATZONE_BASE_URL", "https://api.flatzone.cz"),
  graphql_path: "/graphql/",

  # Performance tuning
  timeout_ms:          15_000,    # HTTP request timeout
  cache_ttl_ms:        300_000,   # 5 min — kratší než typical signed URL TTL
  refresh_interval_ms: 300_000,   # 5 min — Oban worker tick
  token_lifetime_ms:   1_800_000, # 30 min — fallback pokud JWT exp claim chybí

  # Reports to fetch
  report_ids: System.get_env("FLATZONE_REPORT_IDS", "") |> String.split(",", trim: true)
```

## Operační workflow

### 1. První deploy / nové prostředí

```bash
# A. Set credentials in fly.io secrets / env
flyctl secrets set FLATZONE_USERNAME="korcak@REDACTED" FLATZONE_PASSWORD="..."
flyctl secrets set FLATZONE_REPORT_IDS="rep-xxx,rep-yyy"

# B. Deploy
mix deploy

# C. Verify connection (lokálně proti staging/prod)
FLATZONE_USERNAME=... FLATZONE_PASSWORD=... mix flatzone.test_connection --auth

# D. Warm-up cache
FLATZONE_REPORT_IDS=rep-xxx,rep-yyy mix flatzone.bootstrap
```

### 2. Přidání nového reportu

```bash
# A. V UI Studia: vytvoř report, zkopíruj ID z URL (studio.flatzone.cz/reports/<ID>)

# B. Doplň env var
flyctl secrets set FLATZONE_REPORT_IDS="rep-xxx,rep-yyy,rep-NEW"

# C. Restart Oban worker (nebo počkej na další tick)
mix flatzone.bootstrap rep-NEW
```

### 3. Problém: report nereturnuje data

Diagnostický postup:

```bash
# 1. Endpoint reachable?
mix flatzone.test_connection
# Expect: [1] Health check (anonymous introspection)... OK

# 2. Auth funguje?
mix flatzone.test_connection --auth
# Expect: [2] Login mutation as ... OK

# 3. Konkrétní report?
mix flatzone.bootstrap <report_id>
# Možné chyby:
#  - :report_not_found       → ID neexistuje, ověř v UI
#  - {:run_not_succeeded, X} → report v UI re-runni (status FAILED/RUNNING)
#  - :signed_url_expired     → krátký TTL, fetch znovu
#  - :unauthorized           → token expired/invalid, force_refresh
```

### 4. Schema break (vendor mění API)

Symptomy:

- `{:graphql_errors, [...]}` z `Client.fetch_results`
- `{:invalid_json, ...}` z `DataUrlFetcher.fetch`
- `{:unknown_result_kind, ...}` z `Reports`

Postup:

1. **Ověř změnu** přes vendor docs: `https://api.flatzone.cz/graphql/docs/`
2. **Přečti nový schema** přes `mix flatzone.test_connection` (uvidíš error message z GraphQL)
3. **Update query strings** v `apps/prismatic_flatzone/lib/prismatic_flatzone/client.ex`
4. **Update parser** (`parse_structure`, `parse_results`, `parse_component_result`)
5. **Add regression test** s novým fixture v `test/prismatic_flatzone/client_test.exs`
6. **Update mock** v `client/http_mock.ex` aby reflektoval nový response shape
7. **Notify vendor** — Vít/Hynek by měli prevent silently breakers

## Bezpečnostní contract

| Položka | Závazek |
|---------|---------|
| **Read-only** | NIKDY nevoláme `runReport`, `createReport`, `archiveReport`, `updateReport` mutace — celá vrstva `Client` tyto operace záměrně nevystavuje |
| **Token storage** | Pouze in-memory v `AuthManager` GenServer; credentials se NIKDY nelogují, neukládají do DB, neexportují |
| **Signed URL** | Žádný Authorization header (vendor signed URLs jsou self-authenticating); ověřeno v E2E testu |
| **Rate limit** | Default cache TTL 5 min + cooldown guard v `RefreshWorker` → max 1 fetch / 5 min / report; well under vendor `maxReportRuns` quota |
| **Schema drift** | Defensive parsing (`Map.get` s fallback), žádný `String.to_atom`, telemetry events při unexpected response shapes |
| **Secret rotation** | Provádět skrze `flyctl secrets set` + restart; AuthManager re-login při startu |

## Doctrine compliance

19-pillar doctrine: viz [apps/prismatic_flatzone/CLAUDE.md](../../apps/prismatic_flatzone/CLAUDE.md#doctrine-compliance) tabulka.

CI gates pro tento adresář:

- `mix compile --warnings-as-errors` (DEPS, ZERO)
- `mix format --check-formatted`
- `mix check.doctrines --pillar zero,seal,perf,hygiene,nmnd,tach,deps,rdme`
- `mix test apps/prismatic_flatzone/test`
- `mix doctrine.validate --pillar cze` (CZE — bilingual headlines)
- `mix doctrine.validate --pillar nllb` (NLLB — relative links resolve)

## Otevřené otázky

| ID | Question | Status |
|----|----------|--------|
| Q1 | Auth flow — JWT z Studio login, nebo separátní B2B API key? | Pending — implementace pokrývá obě varianty |
| Q2 | Nový Zeleneč report ID(s) | Pending — env config je prázdné |
| Q3 | AI agent integration target — Nexus self-register / Nabla / dedicated app | Pending — Tool je standalone |
| Q4 | dataUrl format — JSON nebo CSV? | Resolved by code — auto-detection per Content-Type |

## Reference

- **Email thread** s Vítem Souralem (2026-04-15): GraphQL postup, query examples
- **Loom video** od Flat Zone: `https://www.loom.com/share/a9a30600287e4727bcd35aa9197271d6`
- **Schema docs**: `https://api.flatzone.cz/graphql/docs/`
- **GraphiQL explorer**: `https://api.flatzone.cz/graphql/explorer` (vyžaduje JWT)
- **Studio UI**: `https://studio.flatzone.cz/`
- **Vendor pricing**: `https://b2b.flatzone.cz/pricing` (PRO + ENTERPRISE tiers, API access dle Enterprise dohody)

---

*Updated: 2026-04-30 | [apps/prismatic_flatzone](../../apps/prismatic_flatzone/CLAUDE.md)*
