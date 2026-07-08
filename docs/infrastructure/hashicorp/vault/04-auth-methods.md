# Vault Auth Methods

## České shrnutí

Minimum auth metod pro minimum klientů: `token` pro admina (1 operátor), `approle` pro Vault Agent obsluhující Prismatic runtime, `jwt` pro GitLab CI (až bude CI secrets potřebovat — repo GitLab CI má), `cert`/approle pro edge uzly (budoucí), Nomad workload identity (budoucí, integrace poznámkou). `userpass` jen v lab režimu na zkoušení, `oidc` a `kubernetes` se nezavádí (žádný IdP, žádný K8s — evidence discovery).

## Scope

Mapování typ klienta → auth metoda → policy set → TTL/renewal/revocation → bootstrap. Fáze odpovídají `07-migration-backlog.md`.

## Non-goals

Consul/Nomad/Boundary konfigurace (jen integrační poznámky); OIDC federace.

## Evidence

- 1 operátor (discovery, `../inventory.example.yml` trust model).
- GitLab CI existuje: `.gitlab-ci.yml` + `.gitlab-ci/` (~35 includes); GitLab JWT (`id_tokens`) je tedy dostupná cesta.
- Žádný K8s (discovery §5: jen nezapojený CI template), žádný IdP v repu → `oidc` bez podkladu.
- Nomad jobspecy existují, ale Nomad je LATER (gate) → workload identity jen jako budoucí poznámka.

## Detailed plan

### Auth method mapping

| Client | Auth method | Policies | TTL | Renewable | Phase | Notes |
|---|---|---|---:|---|---:|---|
| human-admin | `token` (child of bootstrap, vydaný postupem v runbooku; root token revokován) | `prismatic-admin` | 8h | yes (max_ttl 24h) | 2 | jediný člověk; MFA nedává na CLI single-op smysl, kompenzace: krátké TTL + audit |
| human-readonly | `userpass` | `prismatic-readonly` | 8h | yes | LAB only | jen pro zkoušení policies v lab; v prod neexistuje druhý člověk (UNKNOWN budoucnost) |
| prismatic-web (agent) | `approle` (role `prismatic-app-prod`) | `prismatic-web-prod` | token 1h | yes, agent auto-renew | 2 | secret_id response-wrapped, `secret_id_bound_cidrs=127.0.0.1/32`, `token_bound_cidrs=127.0.0.1/32` |
| prismatic-api (agent) | `approle` (role `prismatic-api-prod`) | `prismatic-api-prod` | 1h | yes | 2/5 | samostatná role až při odděleném `prismatic_api` release; do té doby jeden proces = jedna role app |
| prismatic-worker | `approle` (role `prismatic-worker-prod`) | `prismatic-worker-prod` | 1h | yes | 5 | worker-only BEAM release (Oban) |
| crawler-job | `approle` → později Nomad WI | `prismatic-crawler-prod` | 30m | yes | 5/6 | krátkodobé joby → krátké TTL |
| ci-pipeline | `jwt` (GitLab `id_tokens`, bound claims: project path + protected branch) | `prismatic-ci-read` / `prismatic-ci-deploy` | 15m | no | 3 | žádné dlouhožijící CI tokeny; bound_audiences=REPLACE_ME |
| backup-job | `approle` (role `backup`) | `prismatic-backup` | 15m | no | 2 | jen `sys/storage/raft/snapshot` capability |
| edge-node | `cert` (TLS client cert z `pki/`) nebo approle s node-bound CIDR (Tailscale IP) | `prismatic-edge-node` | 1h | yes | future | až existují uzly; cert varianta preferovaná (odolná vůči IP změně ne, ale vázaná na klíč) |
| nomad-job-future | Nomad workload identity (`jwt` auth mount pro Nomad, Nomad ≥1.7 native) | per-job policy | dle jobu | yes | future (roadmap Phase 6) | integrační poznámka — nezavádět před Nomad fází |
| break-glass | žádný stálý token: **recovery postup** = regenerace root tokenu z unseal/recovery keys (`vault operator generate-root`) | `prismatic-break-glass` (dočasná) | jednorázově, revoke po použití | no | 2 (postup, ne token) | žádný „break-glass token v šuplíku" — token v šuplíku je jen únik s dobrým PR |

### Bootstrap pořadí (váže na runbook)

1. `vault operator init` → root token → **jen** pro: enable audit, mount kv, write admin policy, create admin token, enable approle → `vault token revoke <root>`.
2. AppRole: `role_id` smí být v configu agenta (není tajný sám o sobě), `secret_id` vydáván response-wrapped s TTL 120s a jednorázovým použitím (`secret_id_num_uses=1`), doručen ručně operátorem při provisioningu agenta.
3. JWT auth pro CI až v Batch 3 — vyžaduje rozhodnutí, kde CI běží (gitlab.com vs self-hosted → issuer URL) = UNKNOWN.

### Revocation model

- Admin: `vault token revoke -self` na konci session; úniky → `vault token revoke -prefix auth/token/`.
- AppRole: `vault write auth/approle/role/<r>/secret-id-accessor/destroy`, případně `vault auth tune`/role disable; kompromitace = nový secret_id + restart agenta.
- JWT/CI: bez uložených credentials — revokace = úprava bound claims / disable mount.

## Decisions

1. `oidc` a `kubernetes` auth se **nezavádí** — nula evidence (žádný IdP, žádný K8s).
2. Root token po bootstrapu neexistuje; break-glass = generate-root ceremonie s offline keys.
3. Všechny app tokeny CIDR-bound na localhost do edge fáze.

## Unknowns

- CI runner umístění (gitlab.com shared vs self-hosted) → issuer/bound_claims pro `jwt` (blokuje Batch 3, ne dřívější).
- Budoucí druhý operátor (ovlivní human auth — pak `userpass`+MFA nebo OIDC přes Tailscale identity).

## Validation

Každý klient z požadovaného seznamu má řádek v tabulce; žádná metoda bez klienta (YAGNI check ✔).

## Rollback

`vault auth disable <mount>` per metoda; dokument bez provozního dopadu do Batch 1.

## Next actions

Policy HCL skeletony → `policies/`; bootstrap příkazy → `00-bootstrap-runbook.md`.
