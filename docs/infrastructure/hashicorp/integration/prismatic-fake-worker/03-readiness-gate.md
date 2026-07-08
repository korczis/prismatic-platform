# Readiness gate pro Prompt 7/10 — first real dev-only Prismatic worker

## České shrnutí

Checklist, co musí platit, než první SKUTEČNÝ (dev-only, non-critical) Prismatic worker poběží pod Nomadem. Laby (Prompty 3–6) zavřely runtime-pattern otázky; zbývají produkčně-infrastrukturní preconditions, které lab z principu zavřít nemůže.

## Splněno laby ✅

- [x] Vault kv-v2 model + policies + agent flow (P3: 18/18)
- [x] Nomad scheduler mechanika (P4: 2× end-to-end)
- [x] Vault↔Nomad workload identity + template env/file injection (P5: 6/6)
- [x] negative policy block s fail-fast (`vault_retry` konečný) (P5)
- [x] tvar workeru: JSON logy, heartbeat, graceful drain, restart (P6: 13/13)
- [x] leak scan metodika (P5+P6)

## Zbývá před reálným dev workerem (stav po Promptu 7/10)

- [ ] **G1**: výběr kandidáta — dev-only, non-critical, bez public ingress, bez zápisu do produkčních dat (kandidáti: jednorázový crawler run `prismatic_czech_courts` proti dev DB — vyžaduje samostatné schválení)
- [x] **G2**: worker-only BEAM release `prismatic_worker` přidán do `mix.exs` `releases()` (apps: prismatic, prismatic_kernel, prismatic_crawler, prismatic_czech_courts, prismatic_safety; BEZ web/api). Assemble ověřen v izolovaném worktree — viz `../../vault/dev-server/../../PROMPT-07-REPORT.md`.
- [x] **G3**: trvalý dev Vault s **raft** storage + user systemd + seed fake/dev secrets — `../../vault/dev-server/`, persistence ověřena restartem.
- [x] **G4**: Nomad user systemd `nomad-dev.service` + workload identity (dev Vault :8210) + konečný `vault_retry` + `kill_signal=SIGTERM`. Reálný `prismatic_worker` release boot-smoke PASS (`../../nomad/dev-service/`, Prompt 8).
- [x] **G5**: rollback ověřen — workload pryč, `prismatic-platform.service` + `vault-dev.service` zůstaly active (`../../nomad/dev-service/scripts/40-rollback.sh`).
- [ ] **G6**: R1 z `../../nomad/00-lab-design.md` — druhý uzel NEBO písemně doložený izolační důvod na node-01
- [x] **G7**: Postgres backup + restore drill ověřen (4/4 PASS, Timescale-aware), denní timer aktivní — `../../postgres-backup/` (Prompt 9). Produkční mezera: off-host kopie + šifrování.

## Verdikt

Runtime pattern: **READY**. G2+G3 **HOTOVO** (Prompt 7). Zbývá G1, G4–G7. Prompt 8/10 by měl řešit G4 (Nomad jako user systemd služba s vault_retry) + G5 (rollback), pak G7 (backup drill) před jakýmkoli reálným workloadem.
