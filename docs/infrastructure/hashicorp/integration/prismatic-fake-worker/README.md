# Prismatic-shaped fake worker (Prompt 6/10)

## České shrnutí

Maketa operačního tvaru budoucího Prismatic workeru běžící pod Nomadem s Vault fake secrets. Žádná reálná aplikace, DB, queue ani crawler — jen tvar: env secrets, single-line JSON logy, heartbeat health file, graceful SIGTERM drain, restart policy, resource limits. Stav 2026-07-07: **13/13 testů PASS** (batch drain, JSON validita, heartbeat, crash→restart→healthy, graceful shutdown, leak scan).

## Co maketa napodobuje (evidence z reálné platformy)

| Vlastnost makety | Reálný protějšek | Evidence |
|---|---|---|
| `FAKE_WORKER_QUEUE=discovery/extraction` | Oban fronty `discovery: 2, extraction: 10, processing: 5` | `config/config.exs:200` |
| single-line JSON logy (`ts/level/event/msg/worker_id/queue`) | `Prismatic.Logger` prod formatter (ECS-friendly single-line JSON, metadata keys) | `docs/architecture/logger-observability.md`, `config/config.exs:150` |
| heartbeat `health.json` v alloc dir | `GET /api/v1/health`, `PrismaticHealth.Checker` statusy | `apps/prismatic_api/lib/prismatic_api/router.ex:98`, `apps/prismatic_health/lib/prismatic_health/checker.ex` |
| SIGTERM trap → drain → exit 0 | BEAM graceful shutdown / Oban drain | `ExecStart=... exec mix phx.server` vzor v systemd unitu (SIGTERM propagace) |
| env secrets z Vault template | `System.get_env` v `config/runtime.exs` | discovery audit §4 |

## Quick start (vyžaduje běžící vault-nomad-lab)

```bash
bash ../vault-nomad-lab/scripts/vault-nomad-lab-start.sh
bash ../vault-nomad-lab/scripts/vault-nomad-lab-bootstrap.sh
bash scripts/run-and-test.sh
```

## Soubory

`scripts/fake-worker.sh` (POSIX sh worker, ~70 řádků) · `jobs/prismatic-fake-worker-batch.nomad.hcl` (type=batch, 5 items) · `jobs/prismatic-fake-worker-service.nomad.hcl` (type=service, restart attempts=2/delay=5s, kill_timeout=10s) · `scripts/run-and-test.sh` (13 asercí + leak scan). Jobspecy embedují worker script při submitu přes HCL2 `file()` — submit z tohoto adresáře.

## Známé limity (co maketa NEdokazuje)

Reálný BEAM runtime a jeho paměťový profil · Nomad native service checks (health je file, ne HTTP — reálný worker vystaví HTTP) · chování při Vault outage za běhu · rotace `token_period` u dlouhých service jobů · multi-node placement.

## Rollback

`nomad job stop -purge prismatic-fake-worker-{batch,service}`; kompletní úklid labu: `../vault-nomad-lab/scripts/vault-nomad-lab-clean.sh`.
