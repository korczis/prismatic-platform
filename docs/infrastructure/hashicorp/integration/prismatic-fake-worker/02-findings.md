# Fake worker findings — 2026-07-07

## České shrnutí

13/13 PASS na první běh. Tvar workeru (secrets→env, JSON logy, heartbeat, drain, restart) je pod Nomadem+Vaultem plně funkční. Tři poznatky pro reálný worker níže.

## Test matrix

| Test | Expected | Actual | Result |
|---|---|---|---|
| batch validate + run | dead/complete | complete | **PASS** |
| batch: 5× item_processed + shutdown_complete | přesně 5 | 5 | **PASS** |
| batch: každá log řádka validní JSON | 100 % | 100 % (python json.loads) | **PASS** |
| service: health file `healthy` | ano | ano | **PASS** |
| service: heartbeat se posouvá | ts změna | změna po 4 s | **PASS** |
| service: SIGKILL → restart policy | restart event + běží | 1 restart event, healthy again | **PASS** |
| service: `nomad job stop` → graceful drain | shutdown_requested + shutdown_complete | oba eventy v logu | **PASS** |
| leak scan | žádná fake hodnota v lozích | čisté | **PASS** |

## Poznatky pro reálný worker

1. **P6-1 kill_signal**: raw_exec posílá při stopu SIGINT (default) — sh trap řeší obojí (TERM+INT); BEAM release bude chtít explicitní `kill_signal = "SIGTERM"` v task stanze + `kill_timeout` ≥ Oban drain timeout.
2. **P6-2 health**: file-heartbeat stačí maketě; reálný worker musí vystavit HTTP health (existující `/api/v1/health` vzor) a job dostane `service { check { type=http } }` s Nomad native service discovery — jinak restart policy reaguje jen na exit, ne na zamrznutí.
3. **P6-3 template delimitery**: worker script se embeduje přes CLI-side `file()`; runtime template delimitery přepnuty na `[[ ]]`, aby shell `${}` nekolidoval s consul-template `{{}}` — stejný trik bude potřeba pro jakýkoli embedovaný skript.

## Unknowns

Vault outage za běhu service jobu (token renew fail chování) · dlouhodobá rotace `token_period=30m` (netestováno přes hranici periody).

## Rollback

Proveden: joby purged, lab uklizen (viz REPORT v `../vault-nomad-lab/04-findings.md` + závěrečný úklid session).
