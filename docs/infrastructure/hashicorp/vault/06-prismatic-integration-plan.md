# Prismatic Integration Plan — env vars → Vault

## České shrnutí

Tři varianty napojení; pro první wedge je zvolena **varianta A (env rendering před startem přes vault agent)** — nulová změna Elixir kódu, `config/runtime.exs` dál čte `System.get_env`, mění se jen zdroj env (`EnvironmentFile=` v systemd unitu místo plaintext `Environment=`). Varianta B (runtime Vault klient v BEAM) se odmítá pro první fázi; varianta C (Nomad template) je přirozený nástupce A po Nomad fázi a nevyžaduje žádné přepracování — obě doručují env, mění se jen doručovatel.

## Scope

Integrace pro `prismatic-platform.service` (dnešní jediný běžící deployment) + plán pro budoucí release artefakty (web/api/worker).

## Non-goals

Změny `config/runtime.exs` a aplikačního kódu; Nomad implementace (jen návaznost); rotace za běhu bez restartu (vědomě odloženo).

## Evidence

- Dnešní stav: `systemctl --user cat prismatic-platform.service` — env přímo v unitu (vč. plaintext klíče, incident I1).
- `config/runtime.exs` čte výhradně `System.get_env`/`fetch_env!` — env-rendering je s ním kompatibilní beze změny (discovery §4).
- Osiřelý `test/prismatic/vault_client_test.exs` bez modulu — pozůstatek pokusu o variantu B (evidence, že B už jednou spadla pod stůl).
- SEAL policy: env var pattern je doktrínou požadovaný mechanismus (config exempt) — varianta A ho zachovává.

## Detailed plan

### Varianta A — env rendering před startem (ZVOLENA pro wedge)

Tok: `vault agent` (approle auto-auth) → template render → `/run/user/1000/prismatic/prod.env` (tmpfs, 0600) → `EnvironmentFile=` v unitu → `mix phx.server` / release.

- výhody: nulový zásah do kódu; boot nezávislý na živém Vaultu (soubor přetrvává do rebootu); triviální rollback
- nevýhody: secrets v souboru (tmpfs zmírňuje) a v process env; rotace = re-render + `systemctl restart`
- agent template ukázka (placeholdery):
  ```
  {{ with secret "kv/data/prismatic/prod/shared/phoenix" }}
  SECRET_KEY_BASE={{ .Data.data.secret_key_base }}
  LIVE_VIEW_SIGNING_SALT={{ .Data.data.live_view_signing_salt }}
  {{ end }}
  ```
  + `exec { command = ["systemctl", "--user", "try-restart", "prismatic-platform.service"] }` volitelně až po ověření (první fáze: bez auto-restartu, restart ručně).

### Varianta B — runtime Vault klient v Elixiru (ODMÍTNUTA pro první fázi)

- výhody: rotace bez restartu, per-secret TTL, budoucí dynamic DB creds nativně
- nevýhody: Vault outage se stává aplikačním incidentem (retry/cache/failure handling v BEAM); nový kód v hot path bootu = ZERO pilíř plocha; už jednou opuštěno (osiřelý test)
- kdy přehodnotit: až bude potřeba `database/creds` s krátkými lease — tam je runtime klient (nebo agent s template+restart) nutnost. Do té doby NE.

### Varianta C — Nomad template (BUDOUCÍ, po Nomad fázi)

- Nomad `template` stanza + workload identity čte tytéž KV paths a renderuje env do jobu; policies zůstávají (`prismatic-crawler-prod`), agent na hostu přestává být potřeba pro nomadem řízené joby
- návaznost: A→C je výměna doručovatele, ne modelu — proto A není vyhozená práce

### Per-komponenta

| Komponenta | Current config source | Target Vault path(s) | Injection | Restart req. | Test | Rollback |
|---|---|---|---|---|---|---|
| `prismatic-platform.service` (dnešní all-in-one, port 4100) | `Environment=` v unitu + `~/.config/prismatic/*.env` | `kv/prismatic/prod/shared/{phoenix,search,llm}`, `kv/infra/prod/postgresql/url` | agent → `EnvironmentFile=/run/user/1000/prismatic/prod.env` | yes (restart při rotaci) | `curl -fsS localhost:4100/api/v1/health` + LiveView login smoke | vrátit původní `Environment=` řádky (git-verzovaná kopie unitu), `daemon-reload`, restart |
| budoucí `prismatic` release (web) | `rel/env.sh.eex` + env | `kv/prismatic/prod/prismatic_web/*` + shared | dtto (system unit `rel/systemd/prismatic.service` už `EnvironmentFile` vzor má — ověřit při aktivaci) | yes | `/health/platform` 200 | dtto |
| budoucí worker release (Oban) | env | `kv/prismatic/prod/prismatic_worker/*`, `osint/*` | agent (later Nomad template) | yes | testovací Oban job doběhne | dtto |
| crawler joby | env per job | `kv/prismatic/prod/osint/*` | varianta C po Nomadu | n/a (jednorázové) | job exit 0 + výsledek v DB | job re-run s env |
| CI (GitLab) | GitLab CI variables (UNKNOWN obsah) | `kv/prismatic/prod/ci/*` | jwt auth přímo v jobu (`vault kv get` step) | n/a | pipeline dry-run | ponechat GitLab variables |
| audio stack (whisper/piper) | `~/.config/prismatic/audio.env` | `kv/prismatic/prod/audio/*` (jen pokud obsahuje secrets — audit v Batch 0; jinak zůstává) | agent render téhož souboru | yes | STT/TTS smoke | původní soubor (záloha) |

## Decisions

1. **Varianta A pro wedge**; B odmítnuta (bez silného důvodu, viz evidence opuštěného pokusu); C jako plánovaný nástupce po Nomadu.
2. Rendered soubory výhradně v tmpfs `/run/user/1000/prismatic/` (threat model D2).
3. První iterace bez auto-restart hooku v agentu — restart je vědomá lidská akce, dokud není důvěra ve flow.

## Unknowns

- Obsah GitLab CI variables (UNKNOWN — ovlivní Batch 3).
- Zda `~/.config/prismatic/audio.env` a `perf.env` obsahují secrets, nebo jen tuning (soubor nečten v tomto auditu; Batch 0).

## Validation

Per-komponenta „Test" sloupec; celkově: `GET /api/v1/health` 200 + `git status --short` beze změn v `config/`/`apps/`.

## Rollback

Sloupec per komponenta; globálně: agent stop + původní unit z gitované kopie. Aplikace Vault nikdy nevolá přímo → rollback vždy jen konfigurační.

## Next actions

Batch 1 (lab agent flow) a Batch 2 (první dev secret) v `07-migration-backlog.md`.
