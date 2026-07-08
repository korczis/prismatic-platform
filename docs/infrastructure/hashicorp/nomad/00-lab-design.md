# Nomad Lab Design — Prismatic Platform (Prompt 4/10)

## České shrnutí

Návrh single-node Nomad labu: dev/lab agent (server+client v jednom), bind výhradně `127.0.0.1`, **bez** Consulu, **bez** Vault integrace, **bez** Dockeru — jeden neškodný `raw_exec` batch workload. Účel: ověřit scheduler mechaniku a ergonomii, ne provozovat služby. Gate z Promptu 1 („Nomad = LATER, hodnota až s 2. uzlem") trvá — lab ho nezavírá, jen snižuje cenu budoucí aktivace. **Exekuce labu čeká na explicitní GO pro instalaci nomad binary (pravidlo 12); do té doby jsou zde dry-run soubory.**

## Scope

Lab agent config, 1 fake workload, guardované skripty, readiness model pro první reálný Prismatic workload, hodnocení existujících repo artefaktů.

## Non-goals

Produkční Nomad, HA, migrace služeb, Consul/Boundary, reálná Vault integrace, změny CI/CD a běžících služeb, K8s srovnání.

## Evidence

- Guardrails (2026-07-07): `nomad` NOT INSTALLED (`command -v`), `NOMAD_ADDR`/`NOMAD_TOKEN`/`NOMAD_NAMESPACE` UNSET, porty 4646–4648 FREE, žádný nomad proces → **žádný produkční Nomad neexistuje**, pravidla 2–4 nemají co porušit.
- Community verze: releases.hashicorp.com → `nomad_2.0.3` (řada 1.x už jen `+ent`, stejný posun jako u Vaultu — viz `../vault/lab/REPORT.md` F2).
- Existující artefakty: `nomad-config/nomad-dev.hcl`, `nomad-config/host-volumes.hcl`, `prismatic.nomad.hcl`, `nomad-jobs/{meilisearch,postgresql}.nomad.hcl` (vše dávka 2026-05-30, nikdy nespuštěno).
- Prompt 3/10 úspěšný (Vault lab 18/18 + agent demo) → pravidlo 13 nebrání pokračování.

## Hodnocení existujících repo artefaktů (evidence-based)

| Artefakt | Nález | Verdikt pro lab |
|---|---|---|
| `nomad-config/nomad-dev.hcl` | bind `127.0.0.1` ✔; ale `consul {}` integrace na :8500 (Consul=NO, decision Promptu 1), `vault { create_from_role }` = legacy token flow (moderní cesta: workload identity), `data_dir=/opt/nomad/data` (systémová cesta, vyžaduje root), ACL disabled, TLS disabled | **nepoužít jako základ** — lab config píšeme nový, minimální (`config/nomad-lab.hcl`); tento soubor kandidát na smazání/revizi v rámci D6 úklidu |
| `nomad-jobs/postgresql.nomad.hcl` | **`POSTGRES_PASSWORD = ***REMOVED***` hardcoded v env stanze** (řádek ~165; incident candidate IC-N1 — placeholder, ale committed anti-pattern); **static port 5432** = přímá kolize s běžícím `postgresql@17-main` | **NIKDY nespouštět na node-01**; při Vault/Nomad fázi přepsat na template+WI, nebo smazat (Postgres zůstává pod systemd dle `../02-target-architecture.md`) |
| `nomad-jobs/meilisearch.nomad.hcl` | static port **7700** = kolize s běžící `meilisearch.service`; jinak slušný vzor (checks, fluent-bit sidecar) | nespouštět na node-01; vzor použitelný později na jiném uzlu |
| `prismatic.nomad.hcl` | parametrizovaný service job (docker driver, update/migrate stanzas) | referenční vzor pro budoucí worker release job; pro lab zbytečně velký |

## Detailed plan — lab architektura

- **Agent**: `nomad agent -config=config/nomad-lab.hcl` — server+client, `bootstrap_expect=1`, bind `127.0.0.1`, `data_dir` v user-writable `$HOME/.nomad-lab/data` (žádný root, žádný /opt), **bez** consul/vault/docker stanz, driver jen `raw_exec` (explicitně povolený, s komentářem proč je v labu OK a v prod ne), telemetry Prometheus on (konzistence s observability plánem).
- **Proč ne `-dev` flag**: `-dev` je in-memory a všechno-v-jednom, ale zamlčí přesně ty věci, které chceme vidět (persistence data_dir, GC chování, config parsing). Lab config je o 20 řádků delší a o třídu poučnější. (Vault lab používal dev mode záměrně — tam jsme testovali policy sémantiku, ne storage; tady testujeme scheduler životní cyklus.)
- **ACL**: v labu vypnuté s explicitním zápisem rizika (API na loopbacku = lokální uživatel má plnou kontrolu — shodné reziduum jako Vault lab D7). ACL bootstrap je součást produkčního readiness, ne labu.
- **Workload**: `jobs/hello-lab.nomad.hcl` — batch, `raw_exec`, `echo` + krátký `sleep`, žádné porty, žádné volumes, meta `lab_only=true`. Smoke = job doběhne, `nomad alloc logs` vrátí očekávaný output, GC job uklidí.
- **Guards ve skriptech** (`scripts/lib.sh`): `NOMAD_ADDR` musí být přesně `http://127.0.0.1:4646` (jinak abort); abort pokud `NOMAD_TOKEN` SET; abort pokud agent name != `nomad-lab-node01`; abort pokud na 4646 odpovídá agent bez `lab=true` node meta. Teardown zabíjí jen anchored `^nomad agent -config=.*nomad-lab` (poučení z Vault labu F4).

## Readiness model — kdy smí do Nomadu první reálný Prismatic workload

Všechna kritéria současně (žádné „skoro"):

1. **R1 uzel**: existuje druhý uzel (edge/ARM) v inventáři s vyplněnými poli, NEBO doložená potřeba izolace crawler jobu na node-01 (konkrétní job, konkrétní důvod).
2. **R2 Vault**: produkční Vault běží (roadmap Phase 2 hotová) — secrets pro joby výhradně přes workload identity, nikdy env v jobspecu (poučení IC-N1).
3. **R3 ACL+TLS**: Nomad API s ACL bootstrapem a TLS; bind mimo loopback jen na `tailscale0`.
4. **R4 workload**: kandidát je batch/worker **bez static portů** a bez kolize se systemd službami; stavové služby (Postgres/Meilisearch/Redis/MinIO) zůstávají mimo Nomad (decision `../02-target-architecture.md`).
5. **R5 rollback**: workload má systemd/manuální fallback popsaný před nasazením.
6. **R6 observabilita**: Nomad telemetry scrapované Prometheusem, alert na `nomad.client.allocations.failed`.

Dokud R1–R6 neplatí, Nomad zůstává lab hračka — a to je v pořádku, od toho lab je.

## Decisions

1. Lab config psán od nuly, existující `nomad-dev.hcl` se nepřebírá (HashiStack assumptions, root paths).
2. `raw_exec` jen v labu; produkce = `exec` (cgroup izolace) nebo docker driver.
3. Jobspecy `nomad-jobs/*.hcl` dostávají v D6 úklidu poznámku „NEAKTIVNÍ — port kolize s node-01" (nebo se mažou, rozhodnutí při Batch úklidu; NWB říká: nenechávat zombie).
4. Pin verze: **nomad 2.0.3 community** (konzistentní s vault 2.0.3; oba z community řady 2.0.x).

## Unknowns

- Chování Nomad 2.0 vs dokumentační znalost 1.x (workload identity je default od 1.7; 2.0 changelog přečíst před GO — analogicky k Vault F3).
- R1: druhý uzel — stále žádná evidence.

## Validation

Bez CLI: HCL syntaxe ověřitelná jen čtením (dry-run soubory). Po GO: `scripts/10-dry-run.sh` (`nomad job validate` + `nomad job plan`), `scripts/30-smoke.sh` (end-to-end s očekávanými výstupy).

## Rollback

Lab: `scripts/99-teardown.sh` (kill agent + smazání `$HOME/.nomad-lab`). Dokumenty: smazání adresáře. Binary (po GO): `rm ~/.local/bin/nomad`.

## Next actions

1. **GO/NO-GO na instalaci nomad binary** (pravidlo 12 — čeká na explicitní povolení).
2. Po GO: `10-dry-run.sh` → `20-lab-up.sh` → `30-smoke.sh` → `99-teardown.sh` + REPORT.md (vzor Vault lab).
3. IC-N1 zapsat do vault inventáře incident sekce (hotovo tímto dokumentem, propagovat při Batch úklidu).
