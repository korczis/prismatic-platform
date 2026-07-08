# Prompt 8/10 — G4 Nomad user systemd + G5 rollback

## České shrnutí

G4 (Nomad jako trvalá user systemd služba napojená na dev Vault přes workload identity, s konečným `vault_retry` a `kill_signal=SIGTERM`) a G5 (rollback) hotové a ověřené reálnými artefakty. Celý runtime řetěz — **reálný `prismatic_worker` prod release → Nomad → dev Vault workload identity → 4 fail-closed secrets → BOOT_OK** — proběhl end-to-end. Rollback ověřen s nulovým blast radius.

## G4 — DONE + verified

- `nomad-dev.service` (user systemd, loopback :4646, DC `dev`, raw_exec, `vault { address=:8210, jwt_auth_backend_path=jwt-nomad }`, konečný `client.template.vault_retry`).
- Dev Vault :8210 rozšířen o `jwt-nomad` auth mount (JWKS z Nomadu) + role `nomad-workloads-worker-dev` → policy `prismatic-worker-dev`.
- **Boot-smoke reálného G2 releasu**: `bin/prismatic_worker eval` pod Nomadem → `BOOT_OK crawler=0.1.0 web_absent=true`, secrets injektované z Vaultu přes `template env=true`, leak scan čistý.

## G5 — DONE + verified

- `40-rollback.sh` (3 úrovně: `--job` / `--service` / uninstall; název-guardované, nikdy wildcard).
- **Ověřeno**: po rollbacku `prismatic-platform.service` (:4100) + `vault-dev.service` zůstaly `active` (`active -> active`), 0 worker jobů. Skript verifikuje sousední služby před/po a padá při změně.

## Klíčový nález F-G4.1 (proč se dělá reálný boot, ne maketa)

Worker policy `prismatic-worker-prod`/`-dev` původně **nečetla `shared/phoenix`**, kde leží 4 fail-closed boot secrets (Prompt 7 F-G2.2). Fake worker (Prompt 6) tuto díru neodhalil — používal vlastní fake env. Teprve **reálný release** fail-closed spadl → policy opravena (`../vault/policies/prismatic-worker-prod.hcl` + dev seed). Least-privilege policy musí odpovídat tomu, co artefakt reálně čte — ne tomu, co si myslíme, že čte.

## Bezpečnost

Bounded boot-smoke (`eval` bootuje + skončí, nestartuje dlouhoběžící worker, nepřipojuje reálnou DB — `DATABASE_URL` dev fake). Žádná reálná hodnota (`dev_fake_*`), keys mimo repo, žádný commit. Existující dev deployment (:4100) nedotčen po celou dobu.

## Stav služeb po Promptu 8

`vault-dev.service` active · `nomad-dev.service` active · `prismatic-platform.service` active (nedotčen). Trvalé user services (deliverables) ponechány běžet; teardown: `nomad/dev-service/scripts/99-uninstall.sh`, `vault/dev-server/scripts/99-uninstall.sh`.

## Readiness gate

Splněno: runtime pattern (P3–6), G2, G3, **G4, G5**. Zbývá: **G6** (druhý uzel NEBO doložený izolační důvod na node-01), **G7** (Postgres backup drill — blocking pro workload zapisující do DB), **G1** (výběr reálného kandidáta, type=service).

**Doporučení pro Prompt 9/10**: G7 (Postgres dump+restore drill — je to blocking precondition Batch 5 i reálného workeru a jediná zbývající čistě infrastrukturní položka nezávislá na HW). G6 zůstává blokovaný absencí druhého uzlu; G1 až po G7.
