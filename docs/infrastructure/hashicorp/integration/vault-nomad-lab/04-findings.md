# Vault + Nomad lab findings

## České shrnutí

Integrace ověřena běhy 2026-07-07: **6/6 PASS**. Dva podstatné nálezy: (F-I1) legacy token flow v Nomadu 2.0.3 neexistuje — workload identity je jediná cesta, Nomad server nepotřebuje žádný Vault token; (F-I2) default chování při denied read je **nekonečný retry** (alloc visí v pending) — bez konečného `vault_retry` vypadá chyba policy jako zaseknutý deploy.

## Date

2026-07-07 (runs: initial + po F-I2 fixu)

## Inputs from Prompts 1–4

Vault lab (18/18 policy testů, agent flow) · Nomad lab (agent + fake batch job 2×) · taxonomy `kv/prismatic/lab/...` · WI plán `../../nomad/02-vault-integration-plan.md`.

## Lab environment

Vault v2.0.3 dev (inmem, loopback, fake root token) · Nomad v2.0.3 (server+client, DC `lab`, node `nomad-vault-lab-node01`, raw_exec, WI: `jwt_auth_backend_path="jwt-nomad"`, `default_identity { aud=["vault.io"] }`).

## Vault CLI status / Nomad CLI status

Obě CLI přítomné (`~/.local/bin`, 2.0.3 community, checksum-verified — Prompty 3/4).

## Commands run

`vault-nomad-lab-start.sh` → `-bootstrap.sh` → `-run-jobs.sh` → `-test.sh` (2 iterace, viz Problems).

## Results / Test matrix

| Test | Expected | Actual | Result |
|---|---|---|---|
| worker env injection | success | `worker env keys present`, alloc complete | **PASS** |
| file injection | success | `generated secret file exists` (0400, secrets dir) | **PASS** |
| negative policy | denied/failure | `Template failed: ... permission denied` po 3 retries; task nikdy nestartoval; breach marker nepřítomen | **PASS** |
| secret leak scan | no leaks | žádná fake hodnota v alloc lozích (stdout+stderr, 3 joby) | **PASS** |
| WI auth (implicitní) | task token per job role | oba pozitivní joby četly jen povolené paths | **PASS** |
| guards | refuse non-lab | storage/node-name guardy aktivní (testováno v Promptech 3/4 vzorech) | PASS |

## Problems found

1. **F-I1**: `vault { token, create_from_role }` v Nomadu 2.0.3 neexistuje → `nomad-server-lab.hcl` policy vytvořena jen jako DEPRECATED dokumentace, neloaduje se; `output/nomad-vault-token.env` je záměrně prázdný marker. Skeleton z promptu byl v tomto bodě zastaralý — ověřeno empiricky (config parsuje pouze WI klíče).
2. **F-I2**: negativní job zůstal `pending` s eventem `Missing: vault.read(...)` — default retry na 403 je nekonečný. Fix: `client { template { vault_retry { attempts=3 } } }` → fail-fast `permission denied`. **Produkční doporučení**: konečný `vault_retry` do každého client configu + alert na `Template failed` eventy.
3. Drobné: `jwt-nomad` config vyžaduje běžící Nomad (JWKS fetch) → pořadí start→bootstrap je závazné (zdokumentováno).

## Security notes

Žádné reálné secrets nevstoupily; server token neexistuje (WI); leak scan čistý; negativní breach marker (`NEGATIVE-TEST-BREACH`) se nikdy neobjevil v lozích.

## Unknowns

Chování WI při Vault outage za běhu allocu (netestováno — patří do Prompt 6/7 restart testů); rotace `token_period` za běhu dlouhého service jobu.

## Recommendation for Prompt 6/10

**A. Prismatic-shaped fake worker under Nomad** — integrace stojí, další vrstva je tvar workloadu (service+batch, health, graceful shutdown, restart chování). Nebezpečné teď: sahat na reálný crawler/DB — nic z R1–R6 (`../../nomad/00-lab-design.md`) není splněno.
