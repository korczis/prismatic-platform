# Secrets Inventory — Prismatic Platform

## České shrnutí

Read-only inventura secrets kandidátů pro Vault migraci. Zdroj: grep sweep `System.get_env|fetch_env!` přes `config/` (470 distinct env vars, z toho 56 secret-like podle jmenného vzoru) a `apps/*/config/` (103 distinct, +14 secret-like navíc), plus runtime stav systemd unitu. **Žádný reálný secret nalezen v gitu** (prefix scan `sk-ant-api|sk-proj-|ghp_|glpat-` = 0 hitů; commitnuté hodnoty jsou placeholdery). Dva incident kandidáti mimo git: plaintext klíč v systemd unitu a slabý committed fallback salt.

## Scope

Všechny secret-like env vars čtené v `config/*.exs` a `apps/*/config/*.exs`; runtime zdroje na hostu (systemd unit, `~/.config/prismatic/*.env`). Klasifikace S0–S5, cílové Vault paths, priorita migrace.

## Non-goals

Žádné čtení/výpis reálných hodnot; žádná rotace; žádná migrace (to je Batch 2+ v `07-migration-backlog.md`).

## Evidence

- `grep -rEoh 'System\.(get_env|fetch_env!?)\("[A-Z0-9_]+"' config/` → 470 unique names (scratch `env-vars-config.txt`, 2026-07-07)
- Secret-like filtr (`KEY|TOKEN|SECRET|PASSWORD|CREDENTIAL|SALT|DSN|WEBHOOK`) → 56 + 14 app-level
- file:line reference z discovery auditu (`../00-discovery-audit.md` §4): `SECRET_KEY_BASE` runtime.exs:303, `DATABASE_URL` runtime.exs:103, `ANTHROPIC_API_KEY` runtime.exs:292/399, Meilisearch runtime.exs:589-595, GitLab runtime.exs:622-642, ISDS runtime.exs:949-950
- Host: `systemctl --user cat prismatic-platform.service` → `Environment=MEILISEARCH_API_KEY=prismatic_search_key`
- Jediné fail-fast (`fetch_env!`): `AI_DRIFT_API_KEYS`, `AI_DRIFT_DATABASE_URL` (`config/ai_drift.exs:55,58`)

## Incident candidates (bez hodnot)

| ID | Nález | Typ | Riziko | Remediation |
|---|---|---|---|---|
| I1 | `MEILISEARCH_API_KEY` plaintextem v `~/.config/systemd/user/prismatic-platform.service` (mimo git) | plaintext secret v unit filu | LOW-MED (dev hodnota, localhost bind, ale vzor je špatně) | Batch 2/5: přesun do Vault → `EnvironmentFile` render; poté rotace klíče v Meilisearch |
| I2 | `LIVE_VIEW_SIGNING_SALT` fallback `"production_salt"` v `config/prod.exs:60` (committed) | slabý default v prod configu | MED (podpis LiveView session predikovatelný, pokud env unset) | odstranit fallback → `System.fetch_env!` po migraci do Vaultu; do té doby ověřit, že env je v prod vždy nastaven |
| I3 | dev fallbacky `"sk-ant-test-key-for-development"` (`config/dev.exs:587`), `"sk-test-key-for-development"` (dev.exs:651) | placeholder | NONE | žádná akce; jen nepovyšovat vzor do prod |
| I4 | `GMAIL_PASSWORD`, `SMTP_PASSWORD` (app-level configy) — kde žijí reálné hodnoty = UNKNOWN | neznámý zdroj hodnoty | UNKNOWN | zavřít při Batch 0 dotazníku zdrojů |

## Detailed plan — inventory tabulka

Klasifikace: `S0_PUBLIC_CONFIG` · `S1_LOW_RISK_INTERNAL` · `S2_APPLICATION_SECRET` · `S3_INFRASTRUCTURE_SECRET` · `S4_PRODUCTION_CREDENTIAL` · `S5_ROOT_OR_BREAK_GLASS`.
Mechanism: všude `System.get_env` (env var), pokud není uvedeno jinak. Env: `all` = čteno bez rozlišení prostředí. Dynamic: může být nahrazen dynamickým credentialem z Vault engine.

### Core aplikační secrets (owner: prismatic_web / prismatic_api)

| Name | Source | Owner | Env | Class | Vault target path | Prio | Rotace | Dynamic |
|---|---|---|---|---|---|---|---|---|
| SECRET_KEY_BASE | runtime.exs:303 | prismatic_web | all | S2 | `kv/prismatic/{env}/shared/phoenix` | **P0/W1** | roční / při úniku (invaliduje sessions) | no |
| LIVE_VIEW_SIGNING_SALT | runtime.exs:321, prod.exs:60 | prismatic_web | all | S2 | `kv/prismatic/{env}/shared/phoenix` | **P0/W1** | s SECRET_KEY_BASE | no |
| JWT_SECRET | config sweep | prismatic_api | all | S2 | `kv/prismatic/{env}/prismatic_api/jwt` | P1/W2 | 90 d | no |
| MCP_JWT_SECRET, MCP_TOKEN | config sweep | prismatic_mcp | all | S2 | `kv/prismatic/{env}/prismatic_mcp/auth` | P1/W2 | 90 d | no |
| API_SECRET_KEY_BASE | apps/*/config | prismatic_api | all | S2 | `kv/prismatic/{env}/prismatic_api/phoenix` | P1/W2 | roční | no |
| SPARKLINE_SECRET_KEY_BASE, GUARDIAN_SECRET_KEY | apps/sparkline/config | sparkline | dev | S1 | `kv/prismatic/dev/sparkline/*` (scaffold — zvážit smazání app) | P2/W3 | n/a | no |
| PRISMATIC_ORCHESTRATION_API_KEYS, AI_DRIFT_API_KEYS | ai_drift.exs:58 (`fetch_env!`) | ai_drift | all | S2 | `kv/prismatic/{env}/ai_drift/api_keys` | P1/W2 | 90 d | no |

### Infrastructure / storage (owner: storage apps + host služby)

| Name | Source | Owner | Env | Class | Vault target path | Prio | Rotace | Dynamic |
|---|---|---|---|---|---|---|---|---|
| DATABASE_URL (+ HAWKEYE_/SPARKLINE_/AI_DRIFT_DATABASE_URL) | runtime.exs:103 | 6 Ecto repos | all | S3 | `kv/infra/{env}/postgresql/url` → později `database/creds/{role}` | **P0/W1** | při úniku; cíl: dynamic | **yes** (database engine) |
| DB_PASSWORD | config sweep | prismatic | all | S3 | `kv/infra/{env}/postgresql/password` | P0/W1 | dtto | yes |
| REDIS_URL / REDIS_PASSWORD | runtime.exs:34-82 | prismatic_storage_redis | all | S3 | `kv/infra/{env}/redis/*` | P1/W2 | při úniku (dnes lokál bez hesla = S1) | no (Redis ACL později) |
| MEILISEARCH_API_KEY | runtime.exs:589, systemd unit (I1) | prismatic_storage_meilisearch | all | S3 | `kv/infra/{env}/meilisearch/api_key` | **P0/W1** | po migraci rotovat (I1) | no |
| MEILISEARCH_MASTER_KEY | config sweep | host meilisearch.service | all | S3 | `kv/infra/{env}/meilisearch/master_key` | P0/W1 | s api_key | no |
| MinIO root credentials | host `minio.service` — v repu nepoužito (žádný ex_aws) | host | prod | S3 | `kv/infra/{env}/minio/root` | P2/W3 | při zapojení S3 do kódu | no |
| KUZUDB_URL, BLACKBOARD_URL | config sweep | storage apps | all | S1 | `kv/infra/{env}/kuzudb/url` (jen pokud obsahuje creds — dnes ne) | P2 | n/a | no |

### LLM / AI provider tokens (owner: prismatic_claude / prismatic_ollama / llm vrstva)

| Name | Source | Env | Class | Vault target path | Prio | Rotace | Dynamic |
|---|---|---|---|---|---|---|---|
| ANTHROPIC_API_KEY | runtime.exs:292,399 | all | **S4** | `kv/prismatic/{env}/shared/llm` klíč `anthropic_api_key` | **P0/W2** | 90 d / při úniku (finanční dopad) | no |
| OPENAI_API_KEY | runtime.exs:395 | all | S4 | dtto `openai_api_key` | P0/W2 | 90 d | no |
| OPENROUTER_API_KEY | scripts/vault/migrate-secrets.exs mapping | all | S4 | dtto | P0/W2 | 90 d | no |
| GEMINI/GROQ/MISTRAL/TOGETHER/DEEPGRAM/ASSEMBLYAI/LMSTUDIO_API_KEY | config sweep | all | S4/S2 | dtto (jeden KV dokument `shared/llm`, klíč per provider) | P1/W2 | 90 d | no |
| OLLAMA_BASE_URL | config sweep | all | S0 | zůstává env (není secret) | — | — | — |

### External SaaS / platby / komunikace

| Name | Class | Vault target path | Prio | Pozn. |
|---|---|---|---|---|
| STRIPE_SECRET_KEY, STRIPE_WEBHOOK_SECRET (+ STRIPE_API_KEY app-level, DODO_*, LEMONSQUEEZY_*) | **S4** | `kv/prismatic/{env}/billing/*` | P1/W3 | webhook secret = S2; publishable key = **S0** (zůstává config) |
| MAILGUN_API_KEY, SENDGRID_API_KEY, SMTP/ALERT_SMTP/TRANSCENDENCE_SMTP_PASSWORD, GMAIL_PASSWORD | S4 | `kv/prismatic/{env}/mail/*` | P1/W3 | I4: zdroj reálných hodnot UNKNOWN |
| TWILIO_AUTH_TOKEN, TRANSCENDENCE_SMS_AUTH_TOKEN | S4 | `kv/prismatic/{env}/sms/*` | P2/W3 | |
| SLACK_WEBHOOK_URL, ISSUES_WEBHOOK_URL, TRANSCENDENCE_SLACK_WEBHOOK_URL | S1 | `kv/prismatic/{env}/alerting/webhooks` | P2/W3 | webhook URL = capability URL |
| DATADOG_API_KEY/APP_KEY, PAGERDUTY_API_KEY/ROUTING_KEY/KEY, CALENDLY_API_KEY | S2 | `kv/prismatic/{env}/monitoring/*` | P2/W3 | |

### VCS / CI / OAuth

| Name | Class | Vault target path | Prio | Pozn. |
|---|---|---|---|---|
| GITLAB_TOKEN (runtime.exs:622) | **S4** | `kv/infra/{env}/gitlab/token` | **P0/W2** | write přístup k repu = supply-chain riziko |
| GIT_HOST_TOKEN | S4 | `kv/infra/{env}/git/token` | P1/W2 | |
| GITHUB_CLIENT_ID/SECRET (config.exs:1021-1022), GOOGLE_CLIENT_SECRET, GOOGLE_CALENDAR_*, MICROSOFT_CLIENT_SECRET | S2 | `kv/prismatic/{env}/oauth/{provider}` | P1/W3 | client_id = S0 |

### OSINT / státní registry

| Name | Class | Vault target path | Prio | Pozn. |
|---|---|---|---|---|
| ISDS_PASSWORD, ISDS_CERT_PASSWORD (+ cert soubor z ISDS_CERT_PATH) | **S4** | `kv/prismatic/{env}/osint/isds` (cert jako base64 blob nebo file-path reference) | **P0/W2** | přístup do datové schránky — právně citlivé |
| HLIDAC_STATU_API_KEY, MAXMIND_LICENSE_KEY (runtime.exs:459 — interpolace do URL!), IPINFO_API_KEY, IP_API_KEY | S2 | `kv/prismatic/{env}/osint/{provider}` | P1/W2 | MAXMIND: navíc opravit URL interpolaci (leak do logů) |

### Budoucí / Vault-vlastní (dnes neexistují)

| Name | Class | Umístění | Pozn. |
|---|---|---|---|
| Vault unseal/recovery keys, initial root token | **S5** | OFFLINE (papír/USB mimo host), NIKDY Vault/git/disk sda | vznikne v Phase 2 |
| Vault admin token, AppRole secret_id | S5/S3 | issue postup v `00-bootstrap-runbook.md` | |
| backup encryption key (age/GPG pro raft snapshoty) | S5 | offline + kopie u snapshotů NE | |
| edge node bootstrap credentials | S3 | `kv/edge/{env}/{node}/bootstrap` | až budou uzly |

## Decisions

1. Migrační vlny: **W1** = boot-critical lokální (phoenix, DB, meilisearch), **W2** = externí credentials s finančním/právním dopadem (LLM, GitLab, ISDS, OSINT), **W3** = zbytek SaaS. Odpovídá vlnám ve `../04-first-wedge-plan.md`.
2. LLM klíče jako jeden KV dokument `shared/llm` (jeden `vault kv get` → jeden template blok), ne 10 samostatných paths.
3. `sparkline`/scaffold secrets se nemigrují — nejdřív rozhodnout smazání scaffold app (viz `../00-discovery-audit.md`, sparkline šum).
4. `STRIPE_PUBLISHABLE_KEY`, `OLLAMA_BASE_URL`, hosty/porty = S0, zůstávají v configu/env — Vault není skladiště na věci, které nejsou tajné.

## Unknowns

- U1: kde dnes fyzicky žijí reálné hodnoty W2/W3 credentials (`.envrc.local`? shell? nikde=služby nefunkční?) — Batch 0 úkol.
- U2: existuje ISDS cert soubor na disku? (`ISDS_CERT_PATH` hodnota nečtena).
- U3: `MEILISEARCH_MASTER_KEY` reálně nastaven v `meilisearch.service`? (unit nečten — root unit).
- U4: apps/*/config secret-like navíc (DODO, LEMONSQUEEZY, SENDGRID…) — aktivní featury, nebo mrtvý config? Ovlivňuje jen W3.

## Validation

- Počet inventarizovaných jmen == grep count (56+14, + DATABASE_URL/REDIS_URL rodina) ✔
- Žádná reálná hodnota v tomto dokumentu ✔ (jen jména proměnných a veřejně známé placeholder texty)

## Rollback

Dokumentační artefakt — `git clean` / smazání souboru.

## Next actions

Batch 0 dotazník zdrojů (U1–U4) → `07-migration-backlog.md`; taxonomie detail → `03-path-taxonomy.md`.
