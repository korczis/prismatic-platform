# Scope — Vault + Nomad integration lab

## České shrnutí
Lokální, fake-only ověření patternu `Vault kv-v2 → Nomad workload identity → template → workload env/file`. Nic produkčního, nic reálného, vše revertovatelné.

## In scope
Dev Vault (inmem) · lab Nomad agent (loopback, DC `lab`) · 3 fake joby (worker env / file / negative) · least-privilege policies · leak scan · guardované skripty.

## Out of scope (non-goals)
Produkční Vault/Nomad, HA, ACL, TLS/mTLS, Consul, Boundary, reálné Prismatic služby a secrets, CI/CD změny, K8s.

## Evidence / Decisions / Unknowns / Rollback
Viz `04-findings.md` (výsledky+nálezy), `01-architecture.md` (hranice), `05-next-step.md` (gate). Rollback: `scripts/vault-nomad-lab-clean.sh` + smazání adresáře.
