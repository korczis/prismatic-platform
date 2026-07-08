# HashiCorp cluster adoption — souhrn série (Prompty 1–10)

**Datum**: 2026-07-07 | **Rozsah**: read-only audit → Vault-first rozhodnutí → dva ověřené runtime stacky (Vault, Nomad) → reálný worker release bootovaný pod Nomadem se secrets z Vaultu → ověřený Postgres backup. Vše lokální, fake/dev-only secrets, žádná produkce dotčena.

## Co série dokázala (evidence-backed, ne sliby)

| # | Prompt | Výstup | Ověřeno |
|---|--------|--------|---------|
| 1 | Discovery audit | 1 uzel, systemd-native služby, žádný HashiStack; Vault=YES/Nomad=LATER/Consul=ONLY IF/Boundary+Packer+Waypoint=NO | `command -v`, `systemctl`, repo grep |
| 2 | Vault plán | secrets inventory (~112 env vars), threat model, taxonomy, policies, runbook, incident model | dokumentace + 8 policy skeletonů |
| 3 | Vault lab | inmem dev server, 8 policies, 18/18 policy testů, agent→EnvironmentFile | reálný běh, teardown |
| 4 | Nomad lab | single-node agent, fake batch job | reálný běh 2×, teardown |
| 5 | Vault+Nomad integrace | workload identity, template injection, 6/6 (vč. negative policy block) | reálný běh |
| 6 | Prismatic-shaped fake worker | service+batch, JSON logy, health, graceful drain, restart | 13/13 |
| 7 | G2+G3 | worker-only release `prismatic_worker` (prod tarball) + trvalý dev Vault (raft) | prod assemble SUCCESS, boot smoke, persistence přes restart |
| 8 | G4+G5 | Nomad user systemd + WI + reálný release boot pod Nomadem + rollback | BOOT_OK, rollback blast-radius 0 |
| 9 | G7 | Postgres backup + restore drill (Timescale-aware) + denní timer | 4/4 PASS, reálné DB nedotčeny |
| 10 | Konsolidace | tento souhrn + doktrína first-real-worker + keep/cleanup rozhodnutí | — |

## Co teď na stroji běží (2026-07-07)

**Trvalé user systemd služby** (deliverables, ponechány běžet):
- `vault-dev.service` — raft Vault, `127.0.0.1:8210`, unsealed, fake/dev secrets (`../vault/dev-server/`)
- `nomad-dev.service` — single-node Nomad, `127.0.0.1:4646`, DC `dev`, WI → dev Vault (`../nomad/dev-service/`)
- `pg-backup.timer` — denní Postgres backup 03:30 (`../postgres-backup/`)
- `prismatic-platform.service` — existující dev deployment `:4100` (NEdotčen celou sérií)

**Binaries** (user-local, checksum-verified): `~/.local/bin/{vault,nomad}` 2.0.3 community.

**Artefakt**: `prismatic_worker-0.6.0.tar.gz` (209 MB) v worktree `wt/claude/worker-release/*`.

**Klíčový nález o verzích**: HashiCorp 1.x je nyní enterprise-only (`+ent`); community pokračuje jako 2.0.x. Repo `Dockerfile.vault` (`FROM hashicorp/vault:1.21`) je zastaralý.

## Neuzavřené gates pro první REÁLNÝ dev worker

| Gate | Stav | Blokátor |
|------|------|----------|
| G2 release | ✅ | — |
| G3 dev Vault | ✅ | — |
| G4 Nomad service | ✅ | — |
| G5 rollback | ✅ | — |
| G7 backup drill | ✅ | — |
| **G6** druhý uzel | ❌ | **HW — žádný druhý uzel neexistuje** |
| **G1** reálný workload | ❌ | orchestrace hotových dílů + off-host backup |

Detail: `../integration/prismatic-fake-worker/03-readiness-gate.md`. Doktrína spuštění: `first-real-dev-worker-doctrine.md`.

## Produkční mezery (ledger — co lab z principu nedokázal)

1. **Vault HA gate BLOCKING** — single-node raft OK pro dev; produkce vyžaduje rozhodnutí + offline unseal keys 2× + TLS (`../vault/00-bootstrap-runbook.md §C`).
2. **Backup off-host + šifrování** — dnes `~/.pg-backups` i Vault snapshoty na témže disku sda (stejná failure domain jako data). Bez off-host kopie je backup jen ochrana proti logickému, ne fyzickému selhání.
3. **Nomad ACL + TLS** — dev má oboje vypnuté (loopback). Multi-node vyžaduje ACL bootstrap + mTLS.
4. **Postgres PITR/WAL** — drill je logical dump, ne point-in-time.
5. **Reálné secrets nemigrovány** — vše dosud fake/dev. Batch 5 (`../vault/07-migration-backlog.md`) je odemčen (G7 hotový), ale vyžaduje produkční Vault, ne dev.
6. **G6 druhý uzel** — celá hodnota Nomadu (edge scheduling) čeká na HW; na 1 uzlu je Nomad ověřený vzor, ne provozní nutnost.

## Decisions

Viz `first-real-dev-worker-doctrine.md` (D1–D5) a keep/cleanup sekce tamtéž. Zásadní: **runtime pattern je READY, infrastruktura NE** (G1+G6 otevřené). Nespouštět reálný crawler/OSINT workload dokud G1 orchestrace + off-host backup nejsou hotové.

## Next actions

1. Rozhodnout osud worktree G2 (`wt/claude/worker-release/*`) — merge release definice do main, nebo zahodit (doporučení v doktríně).
2. G1 orchestrace jako type=service proti dev DB (po off-host backup).
3. Off-host backup cíl (jediná tvrdá infra precondition nezávislá na HW).
