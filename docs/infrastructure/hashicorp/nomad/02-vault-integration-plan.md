# Nomad ↔ Vault — budoucí integrační plán (workload identity)

## České shrnutí

Až budou splněny R1–R6 z `00-lab-design.md` a poběží produkční Vault (roadmap Phase 2), integrace Nomad→Vault půjde **výhradně přes workload identity (JWT)**, ne přes legacy token flow (`vault { create_from_role }` z `nomad-config/nomad-dev.hcl` — deprecated vzor). Joby dostanou secrets přes `template` stanzu; žádný secret nikdy v jobspecu (poučení z IC-N1: hardcoded `POSTGRES_PASSWORD` v `nomad-jobs/postgresql.nomad.hcl`).

## Scope / Non-goals

Scope: návrh, žádná implementace. Non-goals: Consul, service mesh, dynamic DB creds v první vlně.

## Detailed plan

1. **Auth**: Nomad server podepisuje workload identity JWT per alloc; ve Vaultu `jwt` auth mount `auth/nomad-workload/` s JWKS z Nomad API. Role per job → policy per job (mapování už existuje: `../vault/05-policy-model.md` — `prismatic-crawler-prod` je navržená přesně pro tohle, viz `04-auth-methods.md` řádek nomad-job-future).
2. **Doručení**: jobspec `template` stanza čte `kv/data/prismatic/prod/osint/*` → env file v alloc secrets dir (tmpfs-backed) → task env. Varianta C z `../vault/06-prismatic-integration-plan.md` — výměna doručovatele za vault-agent, model beze změny.
3. **Síť**: Nomad client (edge) → Vault (node-01) přes Tailscale s TLS; Vault listener rozšířit o `tailscale0` bind (threat model TB2 — overlay ≠ autorizace, JWT auth zůstává).
4. **Policy princip**: job vidí jen svůj subtree; identity claims (`nomad_job_id`, `nomad_namespace`) v bound_claims — job nemůže žádat cizí roli.
5. **Zakázané vzory**: secrets v `env {}` stanze (IC-N1); `vault.create_from_role` legacy flow; sdílený token pro všechny joby; Vault root/admin token kdekoli v Nomad konfiguraci.

## Evidence

- `nomad-config/nomad-dev.hcl` řádky 112–119 (legacy vault stanza — nepoužít).
- `nomad-jobs/postgresql.nomad.hcl` env stanza s hardcoded heslem (IC-N1).
- Připravené policies: `../vault/policies/prismatic-crawler-prod.hcl`, `prismatic-worker-prod.hcl`.

## Unknowns

Nomad 2.0 workload-identity API detaily (changelog před GO); JWKS endpoint expozice na loopback-only Vault (pořadí bindů).

## Decisions / Validation / Rollback / Next actions

D: workload identity only. V: lab test s fake Vault+Nomad před produkcí (kombinovaný lab = možný Prompt 5+ krok). R: joby zpět na systemd fallback (R5). Next: nic do splnění R1–R6.
