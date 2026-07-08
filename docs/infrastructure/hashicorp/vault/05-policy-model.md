# Vault Policy Model

## České shrnutí

Deny-by-default model: aplikace čtou jen svůj `{app}` subtree + explicitně vyjmenované `shared/` dokumenty; admin je jediná široká policy; CI odděluje read a deploy; break-glass je dočasná policy vydávaná jen během generate-root ceremonie. KV v2 rozdíl `kv/data/...` vs `kv/metadata/...` je v každé policy ošetřen explicitně.

## Scope

11 policies + 8 HCL skeletonů v `policies/`. Mapování na auth metody viz `04-auth-methods.md`, paths viz `03-path-taxonomy.md`.

## Non-goals

Sentinel/EGP (enterprise); namespace izolace (single tenant).

## Evidence

Konzumenti secretů per app: `../00-discovery-audit.md` §2 (apps klasifikace), `01-secrets-inventory.md` (owner sloupec).

## Detailed plan

| Policy | Účel | Allowed paths (capabilities) | Denied (implicitně vše ostatní; explicit deny kde hrozí glob) | Klienti | Blast radius | Review |
|---|---|---|---|---|---|---|
| `prismatic-admin` | správa Vaultu | `kv/*` (all CRUD), `sys/policies/*`, `sys/mounts/*`, `sys/audit` (r/w), `auth/*` (config), `sys/storage/raft/snapshot` (read) | `sys/rotate/root`? ne — admin smí; **deny** nic — admin je admin | human-admin | celý Vault | každá změna policy = commit do gitu (policies jsou v repu) + záznam v `10-decision-record.md` |
| `prismatic-readonly` | lab inspekce | `kv/data/prismatic/lab/*` (read), `kv/metadata/prismatic/*` (list, read) | prod data explicit deny | human-readonly (lab) | čtení lab hodnot | lab only |
| `prismatic-web-prod` | runtime web app | `kv/data/prismatic/prod/prismatic_web/*` (read), `kv/data/prismatic/prod/shared/phoenix` (read), `kv/data/prismatic/prod/shared/llm` (read), `kv/data/infra/prod/meilisearch/api_key`? → NE, viz pozn.¹ | vše mimo; **žádný** write | vault agent (approle) | únik = W1/W2 read set jedné app | při každém přidání path |
| `prismatic-api-prod` | API release | `kv/data/prismatic/prod/prismatic_api/*` (read), `shared/phoenix`, `shared/llm` (read) | dtto | agent approle | dtto | dtto |
| `prismatic-worker-prod` | Oban worker release | `kv/data/prismatic/prod/prismatic_worker/*` (read), `shared/llm` (read), `kv/data/prismatic/prod/osint/*` (read) | web/api/billing subtrees | agent approle | OSINT+LLM klíče | dtto |
| `prismatic-crawler-prod` | crawler joby | `kv/data/prismatic/prod/osint/*` (read) — nejužší set | vše ostatní vč. shared/phoenix | approle/Nomad WI | jen OSINT klíče | dtto |
| `prismatic-ci-read` | CI build (non-deploy) | `kv/data/prismatic/prod/ci/read_only/*` (read) | vše ostatní | GitLab JWT | minimální | Batch 3 |
| `prismatic-ci-deploy` | CI deploy krok | `kv/data/prismatic/prod/ci/deploy/*` (read) | žádný přístup k runtime app secrets — deploy nedostává DB hesla | GitLab JWT (protected branch bound) | deploy credentials | Batch 3 |
| `prismatic-backup` | snapshot job | `sys/storage/raft/snapshot` (read) | žádné kv/* — backup nečte jednotlivé secrets | approle backup | snapshot (šifrovat! viz threat T9) | Phase 2 |
| `prismatic-edge-node` | edge bootstrap | `kv/data/edge/prod/{node}/*` (read) — templated per node (`{{identity.entity.aliases...}}` až při implementaci) | cizí node subtrees | cert/approle | jeden uzel | future |
| `prismatic-break-glass` | nouzová správa | ekvivalent admin, TTL vázané na ceremonii | — | generate-root výstup | celý Vault | povinný post-incident zápis |

¹ Meilisearch api_key konzumuje aplikace → patří do `kv/prismatic/prod/shared/search` (app namespace), zatímco `kv/infra/prod/meilisearch/master_key` je provozní credential služby a app policy ho NIKDY nečte. Inventář v `01-secrets-inventory.md` toto rozlišuje.

### KV v2 pravidlo (nezvorat)

- čtení hodnot: `kv/data/<path>` capability `read`
- listování/inspekce: `kv/metadata/<path>` capability `list`, `read`
- mazání verzí: `kv/data/<path>` `delete` (soft), `kv/destroy/<path>` `update` (hard), `kv/metadata/<path>` `delete` (vše) — **jen admin**

### Review requirements (všechny policies)

1. Policy soubory žijí v gitu (`docs/infrastructure/hashicorp/vault/policies/` → později `infrastructure/vault/policies/`), nasazení = `vault policy write` z gitovaného souboru; ruční editace ve Vaultu zakázaná (drift).
2. Diff policy v MR = povinný reviewer (dnes self-review s checklistem: žádný nový glob, žádný write pro app policies, žádný přístup app k `infra/` master credentials).
3. `vault policy read <name>` vs git soubor — součást validačního checklistu (Batch 1+).

## Decisions

1. App policies jsou **read-only bez výjimky** — aplikace do Vaultu nikdy nezapisuje (žádné „app si uloží stav" — na to je Postgres).
2. CI deploy nedostává runtime secrets — deployment mechanismus (systemd restart) je od secrets oddělen; agent si čte sám.
3. Policies per release artefakt (web/api/worker), ne per umbrella app (95 policies by byl chaos) — kopíruje release strukturu z root `mix.exs:751+`.

## Unknowns

- Finální obsah `ci/deploy/*` (co CI reálně potřebuje — dnes Fly token? UNKNOWN #2).

## Validation

`vault policy fmt` na skeletonech (po instalaci binary); křížová kontrola: každý auth klient ze `04-auth-methods.md` má existující policy a naopak ✔.

## Rollback

`vault policy delete <name>`; do Batch 1 bez provozního dopadu.

## Next actions

HCL skeletony v `policies/` (8 souborů, placeholder paths, `# Example only`).
