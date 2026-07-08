# Prompt 7/10 — G2 worker release + G3 trvalý dev Vault

## České shrnutí

Dvě readiness-gate položky z Promptu 6: **G2** (worker-only BEAM release) a **G3** (trvalý dev Vault s raft storage). G3 je hotová a ověřená (persistence přes restart). G2 = kódová změna v `mix.exs` provedená v izolovaném worktree (WOS), assemble běží.

## G2 — worker-only release `prismatic_worker`

- **Kde**: worktree `../prismatic-worktrees/claude-worker-release-*`, branch `wt/claude/worker-release/*` (WOS — kódová změna nesmí do root working copy). Scope claimed: `mix.exs`.
- **Změna**: nová release definice `prismatic_worker` v `defp releases` (`mix.exs`), applications: `prismatic` (Oban owner, fronty discovery/extraction/processing — `config/config.exs:200`), `prismatic_kernel`, `prismatic_crawler`, `prismatic_czech_courts` (Oban crawlery), `prismatic_safety` (:transient). **Bez** `prismatic_web`/`prismatic_api` — worker uzel neobsluhuje HTTP.
- **Evidence výběru appů**: existující `prismatic` release `mix.exs:751+`; crawler nezávisí na web (`apps/prismatic_crawler/mix.exs:76` — `prismatic_web` zakomentován); Oban instance v `prismatic`/`prismatic_czech_courts` (discovery §2).
- **Validace**: `mix release prismatic_worker` — viz sekce Status + nález F-G2.1.

### F-G2.1 — release jde assemblovat jen v MIX_ENV=prod (pre-existující platform property)

- `MIX_ENV=dev mix release prismatic_worker` **selhal** na `** (Mix) Could not read configuration file. It has invalid configuration terms such as functions` — application env drží anonymní funkce (`:urls_api_helpers`, `:timeouts_resolver`, `:live_socket_id`, …).
- **Není to defekt mé změny**: `config/hardcoded_extraction/mycelial_config_simple.exs:21` tyto function-config importy **sám obchází** podmínkou `if Mix.env() != :prod` s komentářem *„Skip in production - these contain anonymous functions that can't be serialized in releases"*. Platí to pro **jakoukoli** release v dev, včetně existující `prismatic`.
- **Důkaz validity definice**: log obsahuje `* assembling prismatic_worker-0.6.0` — mix release definici přijal a **app-set se vyřešil**; selhalo až čtení dev configu, tj. krok PO resoluci aplikací.
- **Oprava validace**: assemble puštěn v `MIX_ENV=prod` (jako produkční releases) — výsledek v Status.
- **Dopad na G3/Nomad plán**: worker release je prod-only artefakt; dev worker pod Nomadem (G4+) tedy poběží buď z prod tarballu, nebo z `mix run`/`phx.server`-stylu dev spuštění — ne z dev release. Zapsat do G4 návrhu.

## G3 — trvalý dev Vault ✅ HOTOVO

- **Kde**: `docs/infrastructure/hashicorp/vault/dev-server/` (config, systemd unit, 5 skriptů, README).
- **Provedeno**: `vault v2.0.3`, raft storage `~/.vault-dev/data`, user systemd `vault-dev.service` na `127.0.0.1:8210` (odlišný port od inmem labů), init 1/1, audit device, kv-v2, seed **fake/dev** secrets (`kv/prismatic/dev/{prismatic_worker/app,shared/runtime,shared/search}`), policies `prismatic-worker-dev`/`prismatic-crawler-dev`, raft snapshot (17 kB).
- **Persistence ověřena**: `systemctl --user restart vault-dev` → `initialized:true` + seed secret přežil → `30-unseal.sh` odemkl. To je jádro rozdílu proti inmem labu.
- **Nálezy**: F-G3.1 user systemd ignoruje `CAP_IPC_LOCK` → fallback `disable_mlock` (dev); F-G3.2 opakovaný pipefail+`vault status` exit-2 bug (napříč všemi Vault skripty — kandidát na sdílený helper); F-G3.3 multiline init JSON → parse helpery.

## Bezpečnost

Žádná reálná produkční hodnota nikam nevstoupila (dev secrets jsou fake/dev-only, `dev_*`/`prismatic_search_key`). Dev unseal keys v `~/.vault-dev/UNSEAL-KEYS-DEV.txt` (0600, mimo repo, gitignored path) — přijatelné jen pro fake data; produkce dál drží keys offline (runbook §C, HA gate BLOCKING). Kódová změna izolovaná ve worktree, nic commitnuto.

## Status — obě položky HOTOVO ✅

- **G3: DONE + verified** (raft persistence přes restart; dev Vault běží).
- **G2: DONE + verified.** `MIX_ENV=prod mix release prismatic_worker` **SUCCESS** (exit 0), tarball `_build/prod/prismatic_worker-0.6.0.tar.gz` (209 MB, s ERTS). Ověřeno:
  - **worker-only potvrzen**: `prismatic_web`/`prismatic_api` ABSENT v `prismatic_worker.rel`; přítomny `prismatic`, `prismatic_kernel`, `prismatic_crawler`, `prismatic_czech_courts`, `prismatic_safety`.
  - **boot smoke**: `bin/prismatic_worker eval` → `BOOT_OK crawler=0.1.0 web_absent=true` (release prošel runtime.exs, načetl crawler).
  - Rollback = zahodit worktree (`just wt-abandon`), root `mix.exs` nedotčen.

### F-G2.2 — worker vyžaduje 4 fail-closed secrets (SEAL #1502), G3 je teď dodává

Boot release fail-closed padal postupně na 4 secretech (`runtime.exs` „required in production"): **MCP_TOKEN** (:204), **JWT_SECRET** (:321), **SECRET_KEY_BASE** (:338), **LIVE_VIEW_SIGNING_SALT** (:348). To je fail-closed chování (SEAL pilíř #1502) a přesně use-case pro Vault injection. **Akce**: dev Vault seed (G3) rozšířen o `kv/prismatic/dev/shared/phoenix` s těmito 4 klíči (fake/dev hodnoty) → worker release teď má z čeho bootovat přes budoucí EnvironmentFile (G4). Boot s doplněnými secrets = PASS.

## Readiness gate po Promptu 7

Splněno: runtime pattern (P3–6), G2, G3. Zbývá: **G1** (výběr kandidáta), **G4** (Nomad user systemd + vault_retry), **G5** (rollback), **G6** (R1 druhý uzel), **G7** (Postgres backup drill). Doporučení pro Prompt 8: G4+G5, pak G7 před reálným workloadem.
