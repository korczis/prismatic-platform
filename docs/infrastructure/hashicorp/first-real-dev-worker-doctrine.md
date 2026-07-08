# Doktrína: první REÁLNÝ dev worker pod Nomadem (G1)

**Datum**: 2026-07-07 | **Vstupy**: G2–G7 hotové (`00-SERIES-SUMMARY.md`). Tento dokument je návod, ne exekuce — reálný workload se spouští až po splnění preconditions a s explicitním souhlasem.

## České shrnutí

Všechny stavební díly pro první reálný dev worker existují a jsou ověřené: worker-only release (G2), trvalý dev Vault (G3), Nomad user systemd s workload identity (G4), rollback (G5), backup drill (G7). G1 je jejich **orchestrace** — pustit reálný, non-critical, dev-only Prismatic worker jako `type=service`, který čte secrets z Vaultu a zapisuje do dev DB. Blokátory: jedna tvrdá infra precondition (off-host backup) a výběr bezpečného kandidáta.

## Rozdíl proti dosavadnímu boot-smoke

| Aspekt | G4 boot-smoke (hotovo) | G1 reálný worker (tato doktrína) |
|--------|------------------------|----------------------------------|
| job type | `batch`, `eval` (boot + exit) | `service` (dlouhoběžící) |
| DB | fake DATABASE_URL, nepřipojuje | **reálná dev DB** (`prismatic_dev`) |
| Oban | neběží | zpracovává reálné joby z dev fronty |
| secrets | 4 fail-closed, fake/dev | fake/dev NEBO explicitně schválené |
| health | žádný (batch) | HTTP `/api/v1/health` + Nomad `service.check` |

## Preconditions (VŠECHNY, jinak nespouštět)

1. **P1** off-host backup cíl funkční (produkční mezera #2) — reálný worker píše do `prismatic_dev`, takže backup musí přežít i fyzické selhání sda. Do té doby jen read-only workloady.
2. **P2** kandidát vybrán: non-critical, dev-only, bez public ingress, idempotentní/restartovatelný. Doporučený první: **jednorázový crawler run** (`prismatic_czech_courts` nebo `prismatic_crawler`) proti dev DB — má Oban worker, žádný web, jasně ohraničený výstup.
3. **P3** rollback nacvičen (G5 vzor) + fallback: worker lze kdykoli vrátit pod `prismatic-platform.service` monolit.
4. **P4** worker policy pokrývá reálně čtené paths (nález F-G4.1 — policy musí odpovídat artefaktu, ne domněnce).
5. **P5** resource limity nastavené tak, aby worker nevyhladověl běžící `prismatic-platform.service` (:4100) na témže uzlu (i7-2600, 16 GB — sdílený stroj).

## Orchestrace (kroky, bez exekuce)

1. Job `type=service`, `count=1`, constraint `meta.dev=true`, `kill_signal=SIGTERM` + `kill_timeout` ≥ Oban drain (nález P6-1).
2. `vault { role="nomad-workloads-worker-dev" }` + `template env=true` pro 4 fail-closed secrets + reálný `DATABASE_URL` (dev DB) — z Vaultu, ne z jobspecu.
3. Health check: **ověřeno (U-G1.1 uzavřeno)** — worker release NEvystavuje `/api/v1/health` (`prismatic_web`/`prismatic_api` absent v `.rel`). Nomad `service.check` proto musí být buď proces-level (`type="script"`/exit), nebo se do worker release přidá lehký health plug. NEspoléhat na `type="http"` bez přidaného endpointu.
4. `restart` policy (attempts/delay) + `update` (max_parallel=1, auto_revert).
5. Spuštění z prod tarballu (G2), ne dev release (F-G2.1 — dev assemble nefunguje).

## Decisions

- **D1**: první reálný workload je **batch/crawler**, ne dlouhoběžící service — menší blast radius, jasný konec, snadný rollback. Service varianta až po batch.
- **D2**: worker běží na node-01 vedle `prismatic-platform.service`, s tvrdými resource limity; NEmigrovat monolit pod Nomad.
- **D3**: reálný DATABASE_URL až po P1 (off-host backup). Do té doby worker běží proti dev DB jen read-only nebo vůbec.
- **D4**: worker-only release je prod tarball; dev iterace používá `mix`/monolit, ne dev release (F-G2.1).
- **D5**: G6 (druhý uzel) NENÍ precondition pro G1 na jednom uzlu — Nomad na node-01 je legitimní scheduler i pro jeden uzel, hodnota edge-schedulingu je jen odložená.

## Keep / cleanup — trvalé dev služby

| Služba/artefakt | Doporučení | Proč |
|---|---|---|
| `vault-dev.service` | **KEEP** | podklad Batch 2 + G1; stabilní, izolovaný :8210 |
| `nomad-dev.service` | **KEEP** | potřebný pro G1; neruší `prismatic-platform.service` |
| `pg-backup.timer` | **KEEP** | denní backup má hodnotu bez ohledu na HashiStack |
| `~/.local/bin/{vault,nomad}` | **KEEP** | user-local, žádný náklad |
| worktree `wt/claude/worker-release/*` | **ROZHODNOUT** | release definice v `mix.exs` je užitečná → doporučeno **merge do main** (samostatné schválení, WOS `wt-merge`); jinak `wt-abandon`. Tarball 209 MB lze smazat z `_build/prod/`. |
| dev Vault keys `~/.vault-dev/UNSEAL-KEYS-DEV.txt` | KEEP (dev) | fake data; při ztrátě `20-bootstrap.sh` znovu |

**Cleanup vše naráz** (pokud by se série ukončila): `nomad/dev-service/scripts/99-uninstall.sh`, `vault/dev-server/scripts/99-uninstall.sh`, `systemctl --user disable --now pg-backup.timer`, `just wt-abandon`, `rm ~/.local/bin/{vault,nomad}`. Vše reversible, nic mimo dev.

## Nález o velikosti release

Přestože je „worker-only" (bez web/api endpointů), release táhne **velký tranzitivní closure** přes závislost na `prismatic` core app: `prismatic_mcp`, `prismatic_ollama`, `prismatic_ir_pvm`, všechny storage backendy, atd. (viz `.rel`). Klíčová vlastnost „neobsluhuje HTTP traffic" platí, ale minimalita ne — skutečně štíhlý worker by vyžadoval rozseknutí závislostí `prismatic` core. Pro první workload akceptovatelné; do budoucna kandidát na optimalizaci.

## Unknowns blokující G1

- ~~U-G1.1~~: **UZAVŘENO** — worker release nemá HTTP health (viz Orchestrace bod 3).
- U-G1.2: off-host backup cíl (P1) — druhé zařízení nebo šifrovaný cloud objekt.
- U-G1.3: který konkrétní Oban worker je nejbezpečnější první kandidát (P2) — vyžaduje doménové rozhodnutí.

## Next actions

1. Rozhodnout merge/abandon worktree G2 (uživatelské rozhodnutí).
2. Zavřít U-G1.1 (health endpoint workeru) a U-G1.2 (off-host backup).
3. Teprve pak G1 batch crawler run — s explicitním souhlasem, ne autonomně (zapisuje do reálné dev DB).
