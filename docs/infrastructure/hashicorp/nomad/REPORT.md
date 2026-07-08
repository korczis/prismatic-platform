# Nomad LAB Report — běh 2026-07-07

## České shrnutí

Po explicitním GO byl nainstalován `Nomad v2.0.3` community (checksum OK, user-local, žádná služba) a lab proběhl **2× end-to-end úspěšně**: agent (server+client, loopback, DC `lab`) → `nomad job validate` → fake batch job (`raw_exec`, bez portů) → alloc log s `FAKE_WORKLOAD_DONE`, 0 selhání → teardown (porty volné, data dir smazán). Během prvního běhu odhaleny a opraveny 2 vady skriptů/configu. Žádná běžící služba nedotčena, žádné reálné secrets, žádný produkční endpoint (guard vynucuje `NOMAD_ADDR=http://127.0.0.1:4646`, odmítá nastavený `NOMAD_TOKEN`/`NOMAD_NAMESPACE` a cizí agenty).

## Prostředí

- binary: `~/.local/bin/nomad` v2.0.3 (build 2026-06-09), SHA256 ověřen; revert = `rm ~/.local/bin/nomad`
- agent: `config/nomad-lab.hcl` — bind+advertise `127.0.0.1`, `data_dir=$HOME/.nomad-lab/data`, jen `raw_exec` plugin, bez Consul/Vault/Docker stanz, ACL off (LAB ONLY, viz R3)

## Výsledky

| Krok | Výsledek | Evidence |
|---|---|---|
| `10-dry-run.sh` | `Job validation successful` | validate offline + plan proti lab agentovi |
| `20-lab-up.sh` | node `nomad-lab-node01` DC `lab` `ready` | `nomad node status` |
| `30-smoke.sh` | **PASS** — alloc doběhl, log `FAKE_WORKLOAD_DONE`, 0 failed | alloc `0bb2d3d8` (běh 1), `4c382edb` (běh 2) |
| `99-teardown.sh` | porty 4646–4648 FREE, `~/.nomad-lab` GONE | `ss`, `ls` |
| Reprodukce | celý cyklus podruhé čistě ze skriptů | tento report |

## Nálezy

1. **N1 (config)**: Nomad odmítá *implicitní* advertise na localhost (`Defaulting advertise to localhost is unsafe`) — doplněna explicitní `advertise { http/rpc/serf = "127.0.0.1" }` stanza (na single-node loopback labu korektní).
2. **N2 (guard bug)**: `nomad agent-info -json` nemá top-level `"name"` pole — guard přepsán na `nomad node status` (jméno uzlu + DC `lab`); přidán `lab_wait_agent` retry (klient nabíhá ~6 s, fixní `sleep 3` nestačil).
3. **N3 (pozorování)**: klientský start loguje `node registration without introduction token: enforcement_level=warn` — Nomad 2.0 má node-introduction mechanismus; pro produkční R3 checklist (spolu s ACL+TLS).
4. **N4 (pozorování)**: docker driver se autodetekuje i bez plugin stanzy a varuje, že bez roota nefunguje NUMA/cores — pro lab irelevantní (raw_exec), pro produkci: agent poběží jako systemd system service pod rootem, nebo výhradně exec/raw_exec workloady.
5. **IC-N1** (z design fáze, trvá): hardcoded `POSTGRES_PASSWORD` v `nomad-jobs/postgresql.nomad.hcl` + port kolize 5432/7700 se systemd službami — jobspecy označeny „na node-01 nespouštět", řešení v D6 úklidu.

## Unknowns

R1 (druhý uzel) beze změny — gate „Nomad LATER" trvá; lab jen snížil aktivační cenu. Nomad 2.0 changelog (node introduction, WI detaily) přečíst před produkční fází.

## Rollback / stav po běhu

Vše uklizeno (agent stop, data dir smazán). Trvalé: binary `~/.local/bin/nomad` (vědomé, revertovatelné) + tyto docs/skripty (untracked).

## Next actions

Nomad zaparkovat do splnění R1–R6 (`00-lab-design.md`). Priorita se vrací k Vaultu: Batch 2 (`../vault/07-migration-backlog.md`) + Phase 0 backup drill.
