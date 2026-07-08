# Vault LAB — fake-secrets validace modelu

## České shrnutí

Spustitelný lab ověřující Vault model z Promptu 2/10 (taxonomy, policies, approle, agent→EnvironmentFile) proti lokálnímu **dev serveru** (in-memory, loopback, fake root token). Žádná reálná hodnota sem nikdy nesmí — všechny seed hodnoty mají prefix `FAKE_`. Guard v `lib.sh` odmítne běžet proti čemukoli, co není `http://127.0.0.1:8200` s `storage_type=inmem`.

## Použití

```bash
export PATH=$HOME/.local/bin:$PATH   # vault binary (community, pin: v2.0.3, SHA256 ověřen)
vault server -dev -dev-listen-address=127.0.0.1:8200 -dev-root-token-id=lab-root-token-FAKE &
./05-smoke.sh        # = 01-seed + 02-policies + 03-policy-tests + 04-agent-demo
./99-teardown.sh     # kill server (nic neperzistuje) + shred rendered souborů
```

## Soubory

| Soubor | Účel |
|---|---|
| `lib.sh` | společné env + guardy (loopback only, inmem only) |
| `01-seed.sh` | fake data dle `../03-path-taxonomy.md` (env segment `lab`) |
| `02-policies.sh` | sed `prod→lab` nad `../policies/*.hcl`, `vault policy fmt`, load |
| `03-policy-tests.sh` | 18 positive/negative capability testů; nečekaný ALLOW = fail |
| `04-agent-demo.sh` | approle (wrapped secret_id, num_uses=1) → agent render (0600, tmpfs) → `systemd-run --user` čte `EnvironmentFile` |
| `05-smoke.sh` | one-shot wrapper |
| `99-teardown.sh` | úklid |
| `agent/` | agent config template + `.ctmpl` env šablona (bez secrets) |

## Bezpečnostní vlastnosti

- dev server: in-memory, po killu nezůstává nic; root token je fixní **fake** (`lab-root-token-FAKE`) — přijatelné výhradně proto, že instance nikdy nenese reálná data
- agent běží **bez** root tokenu (subshell s `unset VAULT_TOKEN`)
- rendered env: `${XDG_RUNTIME_DIR}/vault-lab/` (tmpfs), mode 600
- `remove_secret_id_file_after_reading = true` ověřeno testem

## Známé limity labu

- `prismatic-backup` policy (raft snapshot path) nelze plně otestovat na inmem storage — testujeme jen deny na `kv/*`
- `jwt` (CI) a `cert` (edge) auth metody nejsou v labu — vyžadují issuer/CA (Batch 3 / edge fáze)
- audit device se v dev módu nezapíná — souč. produkčního bootstrapu (`../00-bootstrap-runbook.md` §B krok 6)

Protokol posledního běhu: `REPORT.md`.
