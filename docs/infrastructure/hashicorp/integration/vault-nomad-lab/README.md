# Vault + Nomad lab integration for Prismatic

## České shrnutí

Tento lab ověřuje lokální propojení Vault dev serveru a Nomad dev agentu pomocí fake secrets a **workload identity (JWT)** — moderního flow, protože legacy token/`create_from_role` integrace byla v Nomadu ≥1.10 odstraněna. Slouží k ověření template-injection patternu pro budoucí Prismatic workloady. Stav 2026-07-07: **6/6 testů PASS** (env injection, file injection, negative policy block, leak scan).

## Purpose / Non-goals

Ověřit: Vault kv-v2 → Nomad WI → `template` → workload env/file; least-privilege per-job; negativní testy skutečně blokují. Non-goals: produkční Vault/Nomad, HA, ACL/mTLS, Consul, reálné Prismatic služby, reálné secrets.

## Safety model

- endpoints natvrdo `http://127.0.0.1:8200` + `http://127.0.0.1:4646` (guards v `scripts/lib.sh`; cizí `VAULT_ADDR`/`NOMAD_ADDR`/`NOMAD_TOKEN` = abort)
- Vault guard: `storage_type=inmem` povinný (reálný Vault má raft/file → REFUSING)
- Nomad guard: node `nomad-vault-lab-node01` v DC `lab` povinný
- všechny hodnoty `fake_*`; leak scan grepuje hodnoty v alloc lozích
- žádný token v gitu (`.gitignore` na `output/`; WI = server token neexistuje by design)

## Requirements

`vault` + `nomad` CLI v `~/.local/bin` (2.0.3 community, viz `../../vault/lab/README.md`, `../../nomad/01-install-notes.md`).

## Quick start

```bash
bash docs/infrastructure/hashicorp/integration/vault-nomad-lab/scripts/vault-nomad-lab-smoke-test.sh
```

## Scripts

`vault-nomad-lab-start.sh` (vault dev + nomad WI agent) · `-bootstrap.sh` (seed, policies, jwt-nomad mount, role) · `-run-jobs.sh` · `-test.sh` (positive/negative/leak) · `-smoke-test.sh` (vše, `--cleanup`) · `-stop.sh` · `-clean.sh` (path-guarded).

## Jobs

`vault-template-worker` (env injection, tiskne jen jména proměnných) · `vault-template-file` (render 0400 do secrets dir) · `vault-template-negative` (MUSÍ selhat na permission denied).

## Policies

`nomad-workload-worker-lab` (worker/* + shared/*, read-only) · `nomad-workload-negative-lab` (jen negative_test/*) · `nomad-server-lab` (DEPRECATED, neloaduje se — legacy flow dokumentace).

## Fake secrets

`kv/prismatic/lab/prismatic_worker/app` (queue_token) · `kv/prismatic/lab/shared/runtime` (database_url/redis_url/ollama_base_url) · `kv/prismatic/lab/negative_test/benign`. Vše `fake_*`.

## Positive / Negative / Leak

Viz `03-validation.md` a `04-findings.md` (test matrix s výsledky).

## Cleanup

```bash
bash docs/infrastructure/hashicorp/integration/vault-nomad-lab/scripts/vault-nomad-lab-clean.sh
```

## Troubleshooting

- alloc `pending` + event `Missing: vault.read(...)` = Vault odmítl čtení a template retryuje — bez konečného `client.template.vault_retry` retryuje donekonečna (nález F-I2, config to řeší)
- `jwt-nomad` config vyžaduje běžící Nomad (JWKS endpoint) — pořadí start → bootstrap

## What this proves

Vault+Nomad WI template integrace funguje lokálně; workload dostane env i file secrets; least privilege testovatelný; negative policy blokuje; logy kontrolovatelné na leaky.

## What this does NOT prove

Produkční Vault HA · produkční Nomad HA · ACL model · mTLS · Consul discovery · reálný Prismatic release deployment · rotace pod zátěží · outage chování · produkční backup/restore.

## Next step

`05-next-step.md` — Prismatic-shaped fake worker (Prompt 6/10).
