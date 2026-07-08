# Vault Path Taxonomy

## České shrnutí

Jedna KV v2 mount `kv/` se třemi top-level namespaces (`prismatic/` aplikace, `infra/` infrastrukturní služby, `edge/` budoucí uzly) a explicitním prostředím v cestě. Dynamické enginy (`database/`, `pki/`, `ssh/`) mají vlastní mounty až ve fázích, kdy vzniknou. Cíl: každý secret má právě jedno kanonické místo odvoditelné z pravidla, ne z paměti — žádný `misc/`.

## Scope

Pojmenování paths pro KV v2 + rezervace mount points budoucích enginů. Mapování na policies (viz `05-policy-model.md`).

## Non-goals

Vytváření mountů (to je bootstrap runbook); obsah secretů.

## Evidence

- Existující návrh mapování v `scripts/vault/migrate-secrets.exs` (`kv/data/api-keys/openrouter`…) — **revidováno a zamítnuto**: plochý `api-keys/` namespace nemá env dimenzi ani vlastníka; viz Decisions.
- Konzumenti a vlastníci z `01-secrets-inventory.md`; apps klasifikace z `../00-discovery-audit.md` §2.

## Detailed plan

### Prostředí (path segment `{env}`)

| Env | Stav | Pozn. |
|---|---|---|
| `dev` | existuje (lokální vývoj, MIX_ENV=dev) | |
| `test` | existuje (mix test) | většinou fake hodnoty; zvažovat, zda vůbec do Vaultu |
| `lab` | existuje jen po dobu Vault lab fáze | fake hodnoty, jednorázové |
| `prod` | existuje = lokální systemd deployment (port 4100); později i Fly | |
| `staging` | **optional** — jen pokud Fly staging žije (UNKNOWN #2) | |
| `edge` | **optional** — až budou uzly | |

### KV v2 — mount `kv/`

```text
kv/prismatic/{env}/{app}/{secret_doc}     # per-app runtime secrets; {app} = umbrella app name
kv/prismatic/{env}/shared/{secret_doc}    # sdílené více apps (phoenix, llm, oauth)
kv/infra/{env}/{service}/{secret_doc}     # infrastruktura: postgresql, redis, meilisearch, minio, gitlab
kv/edge/{env}/{node}/{secret_doc}         # per-node bootstrap/identity (budoucí)
```

Příklady (kanonické cíle z inventáře):

```text
kv/prismatic/prod/shared/phoenix          # keys: secret_key_base, live_view_signing_salt
kv/prismatic/prod/shared/llm              # keys: anthropic_api_key, openai_api_key, openrouter_api_key, ...
kv/prismatic/prod/prismatic_api/jwt       # keys: jwt_secret
kv/prismatic/prod/osint/isds              # keys: password, cert_password, cert_b64
kv/infra/prod/postgresql/url              # keys: database_url  (dočasně; cíl database/creds)
kv/infra/prod/meilisearch/api_key
kv/infra/prod/gitlab/token
```

Pravidla:
1. `{app}` = přesné jméno umbrella app (`prismatic_api`), ne alias — strojově odvoditelné.
2. `{secret_doc}` = jeden KV dokument s více keys, seskupený podle konzumace („co se čte spolu, leží spolu") — jeden template blok, jeden read, jedna policy řádka.
3. Doménové skupiny bez jednoznačné app (`osint`, `billing`, `mail`, `sms`, `monitoring`, `alerting`, `oauth`) žijí pod `prismatic/{env}/<domain>/` — je jich konečně mnoho a mají vlastníka-doménu; to není `misc`, `misc` je zakázán.
4. Žádné hodnoty v názvech; lowercase snake_case.

### Proč tahle taxonomie minimalizuje chaos

- **Policy = prefix**: `prismatic-api-prod` policy je 1 řádek `kv/data/prismatic/prod/prismatic_api/*` + 1 řádek shared. Autorizace kopíruje strukturu, není to ruční seznam výjimek.
- **Env je v cestě, ne v mount**: jeden mount, promotion dev→prod je copy s vědomým krokem, diff prostředí je `vault kv list` na dvou prefixech.
- **`infra/` vs `prismatic/`**: credentials, které vlastní služba (master key Meilisearch), nejsou totéž co credentials, které konzumuje aplikace (api_key) — různé rotační procesy, různé policies.
- **Rezervované mounty budoucích enginů** (názvy fixovat teď, aktivovat později): `database/` (PG dynamic creds), `pki/` (interní CA), `ssh/` (cert signer), `transit/` (EaaS). Kolize jmen se řeší dnes, kdy nic neběží.

### Anti-patterns (zakázané)

`kv/misc/*`, `kv/temp/*`, per-developer paths, hodnoty prostředí mimo `{env}` segment (žádné `kv/prismatic/prod-new/`), secrets v metadata.

## Decisions

1. Jedna KV v2 mount `kv/` (ne mount per env) — na single-node clusteru s 1 operátorem je mount-level separace jen provozní tření; env separaci dělají policies.
2. Layout ze `scripts/vault/migrate-secrets.exs` (`kv/data/api-keys/*`) se **nepřebírá**; skript bude při Batch 2+ aktualizován na tuto taxonomii, nebo smazán (decision v `10-decision-record.md` D6).
3. `test` env do Vaultu nejde (mix test používá fake hodnoty z `config/test.exs` — žádná změna).

## Unknowns

- `staging` — závisí na Fly stavu (UNKNOWN #2 z discovery).

## Validation

Každý řádek inventáře v `01-secrets-inventory.md` má cíl odvoditelný z pravidel 1–3 (ověřeno při psaní inventáře — sloupec „Vault target path").

## Rollback

Dokument; taxonomii lze změnit do Batch 2 zdarma (nic nemigrováno).

## Next actions

Policies nad prefixy → `05-policy-model.md`; mount příkazy → `00-bootstrap-runbook.md`.
