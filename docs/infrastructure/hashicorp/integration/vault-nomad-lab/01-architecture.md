# Vault + Nomad lab architecture

## České shrnutí

Tento lab ověřuje lokální integraci Vault dev serveru a Nomad dev agentu přes fake secrets. Produkční Vault, produkční Nomad ani skutečné Prismatic služby nejsou součástí testu. Integrace běží přes **workload identity** — Nomad server nedrží žádný Vault credential.

## Components

- local Vault dev server (inmem, `127.0.0.1:8200`, fake root token)
- local Nomad dev/lab agent (server+client, `127.0.0.1:4646`, DC `lab`)
- fake kv-v2 paths (`kv/prismatic/lab/...`)
- Vault `jwt-nomad` auth mount ← JWKS `http://127.0.0.1:4646/.well-known/jwks.json`
- per-workload JWT roles (`nomad-workloads-worker-lab`, `nomad-workloads-negative-lab`)
- Nomad `template` stanza (env + file rendering)
- fake batch workloads (raw_exec)

## Flow

```text
fake secrets → Vault kv-v2
                   ↑ token exchange (JWT z Nomad WI, aud=vault.io)
Nomad task identity → auth/jwt-nomad/role/<workload role> → task Vault token (policy-scoped)
                   ↓
template stanza → rendered env/file v task secrets dir → fake workload → smoke test
```

## Trust boundaries

- Vault věří Nomadu jen skrze JWKS podpis + bound_audiences + claim mapping — ne skrze sdílený token.
- Task token má výhradně policy své JWT role (least privilege per job); jiný job = jiná role = jiné paths.
- Vše na loopbacku; guards odmítají ne-lab instance (inmem check, node-name check).

## What this proves

Env i file injection funguje; policy hranice reálně blokují (negative test = permission denied); logy bez hodnot; server-token-less integrace na Nomadu 2.0.3.

## What this does not prove

HA, outage chování, rotaci za běhu dlouhých jobů, ACL/TLS mezi agenty, chování na víc uzlech, reálný BEAM workload.

## Production gaps

Viz `05-next-step.md` — Production blockers.

## Rollback model

Vše in-memory/lab-local: `vault-nomad-lab-clean.sh` (path-guarded) zastaví lab joby, lab agenty a smaže `output/` + `~/.vault-nomad-lab`. Repo artefakty jsou untracked docs.
