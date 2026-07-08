# Next step after Vault + Nomad lab

## České shrnutí
Lab prošel (6/6). Další wedge = **Prismatic-shaped fake worker under Nomad** (Prompt 6/10): maketa tvaru budoucího workeru (service+batch, health, graceful shutdown, restart, structured logs) — pořád fake, pořád lab.

## If lab passed ✅ (nastalo)
→ Prismatic-shaped fake worker: fake env z Vaultu, fake telemetry, fake health, žádný reálný runtime. Teprve potom first real non-critical dev-only worker.

## If lab failed (nenastalo)
→ remediation dle třídy selhání (WI auth / template / policy / leak).

## Production blockers (beze změny)
Vault HA decision gate (BLOCKING — `../../vault/00-bootstrap-runbook.md` §C) · Vault backup/restore drill · Vault audit logs · Nomad ACLs · Nomad TLS/mTLS · server/client topologie · Consul decision gate · node inventory (R1!) · výběr prvního workloadu · reverse proxy model · logging/metrics · rollback model.

## Decision gate for real workload
Reálný workload až když: local integration smoke PASS ✅ · negative policy PASS ✅ · leak scan PASS ✅ · kandidát non-critical ☐ · bez public ingress ☐ · rollback popsán ☐ · secrets fake/dev-only nebo explicitně schválené ☐ · plus R1–R6 z `../../nomad/00-lab-design.md` ☐.
