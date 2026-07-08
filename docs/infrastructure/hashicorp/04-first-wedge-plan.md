# First Wedge — Vault secrets inventory + dev-mode validace + migration plan

**Datum**: 2026-07-07 | **Jeden wedge, ne tři.** Odpovídá Phase 0 + Phase 1 roadmapy.

## 🇨🇿 Shrnutí

Vybraný wedge: **Vault secrets inventory + migration plan, validovaný na dev-mode instanci s testovacími hodnotami**. Ne Nomad lab (žádný druhý uzel = žádná hodnota, gate zavřen), ne OpenTofu codification (závisí na nezodpovězeném stavu Fly.io). Secrets jsou jediná bolest doložená třemi nezávislými důkazy: plaintext klíč v systemd unitu, ~112 nespravovaných env vars v `config/`, a nedokončený Vault scaffold v repu (skripty bez klienta, test bez modulu). Wedge nevyžaduje žádnou změnu aplikačního kódu a žádnou změnu běžící infrastruktury.

## Proč tento wedge (evidence)

1. `systemctl --user cat prismatic-platform.service` → `Environment=MEILISEARCH_API_KEY=prismatic_search_key` (plaintext).
2. `config/runtime.exs` čte ~112 secret-like env vars; `config/prod.exs:60` má fallback `"production_salt"`.
3. `scripts/vault/migrate-secrets.exs` už obsahuje mapování secret→Vault path; `test/prismatic/vault_client_test.exs` je osiřelý — investice byla zahájena a opuštěna. Wedge ji buď dokončí, nebo dá podklad k jejímu řízenému smazání (NMND: žádné zombie artefakty).
4. Nomad protiargument: 1 uzel, systemd doktrína v `docs/infrastructure/` (11 souborů) pokrývá vše, co by Nomad na 1 uzlu dělal.

## Scope

1. **Secrets inventory**: úplný seznam secret env vars (jméno, konzument v config, dnešní zdroj hodnoty, kritičnost P0/P1/P2, cílový Vault path). Zdroje: `config/*.exs`, systemd unit, `~/.config/prismatic/*.env`, `.envrc.local` (existence ověřit, obsah jen kategorizovat, necitovat hodnoty).
2. **Path + policy návrh**: KV v2 layout `kv/prismatic/<domain>/<name>` sladěný s existujícím mapováním v `scripts/vault/migrate-secrets.exs` (revidovat, ne slepě převzít — je Fly-orientované).
3. **Dev-mode validace**: `vault server -dev` (interaktivně, testovací hodnoty) + `vault agent` template → render `EnvironmentFile` → testovací proces přes `systemd-run --user` ho načte.
4. **Migration plan dokument**: pořadí migrace vln (vlna 1: `MEILISEARCH_API_KEY`, `SECRET_KEY_BASE`, `DATABASE_URL`, `LIVE_VIEW_SIGNING_SALT`; vlna 2: LLM klíče; vlna 3: OSINT/ostatní), rollback per vlna.
5. **Backup precondition check**: ověřit/zdokumentovat stav záloh Postgres (unknown #1) — bez závěru „backup OK/MISSING" wedge není done.

## Non-goals

- Žádný produkční Vault (to je Phase 2, samostatné schválení).
- Žádná změna `prismatic-platform.service`, `config/runtime.exs` ani jiného kódu.
- Žádný Nomad, Consul, Terraform.
- Žádné reálné secrets v dev-mode instanci.
- Žádná rotace existujících klíčů (jen inventura).

## Files to create

- `docs/infrastructure/hashicorp/05-secrets-inventory.md` (bez hodnot! jen jména/zdroje/cíle)
- `docs/infrastructure/hashicorp/06-vault-migration-plan.md`
- scratch: `vault-agent-test.hcl`, test template (mimo repo, `/tmp` scratchpad)

## Files to avoid touching

- `config/**` (žádné změny), `apps/**`, `~/.config/systemd/user/prismatic-platform.service`, `.envrc*`, `scripts/vault/*` (jen číst), běžící systemd služby.

## Commands

```bash
# inventura (read-only)
grep -rEoh 'System\.(get_env|fetch_env!?)\("[A-Z0-9_]+"' config/ | grep -oE '"[A-Z0-9_]+"' | sort -u
systemctl --user cat prismatic-platform.service | grep Environment
test -f .envrc.local && echo EXISTS || echo MISSING

# dev-mode validace (izolovaná, in-memory, po skončení zabít)
vault server -dev -dev-listen-address=127.0.0.1:8200
export VAULT_ADDR=http://127.0.0.1:8200
vault secrets enable -version=2 -path=kv kv 2>/dev/null || true
vault kv put kv/prismatic/search meilisearch_api_key=TEST_NOT_REAL
vault policy write prismatic-app - <<'EOF'
path "kv/data/prismatic/*" { capabilities = ["read"] }
EOF
vault agent -config=/tmp/.../vault-agent-test.hcl   # renders /tmp/.../prismatic.env
systemd-run --user --wait -p EnvironmentFile=/tmp/.../prismatic.env /usr/bin/env | grep -i meili

# backup precondition
sudo -u postgres pg_dumpall --globals-only >/dev/null && echo "pg_dump path OK"
```

## Validation

- Inventory pokrývá 100 % env vars nalezených grep sweepem (počet v inventáři == počet z grep | sort -u).
- Dev-mode: testovací proces vidí proměnnou z Vault-rendered env file.
- Žádný diff v `git status` mimo `docs/infrastructure/hashicorp/` (ověřit `git status --short`).
- Žádná reálná hodnota secretu se neobjevila v žádném novém souboru (`grep` inventáře na známé prefixy `sk-ant`, `sk-`, hesla).

## Expected output

Dva dokumenty (inventory + migration plan) + protokol z dev-mode validace (příkazy a výsledky) + verdikt „backup OK / backup MISSING → blokuje Phase 2".

## Rollback

`kill` dev-mode procesů (nic neperzistují), `rm` scratch souborů v `/tmp`, případně `rm -rf docs/infrastructure/hashicorp/05-* 06-*`. Nulový dopad na běžící systém — wedge se běžící infrastruktury nedotýká.

## Definition of done

1. Inventory dokument úplný a bez hodnot secretů.
2. Migration plan se schválenými vlnami a rollbackem per vlna.
3. Dev-mode agent→EnvironmentFile flow předveden a zaprotokolován.
4. Backup stav Postgres zjištěn a zapsán (unknown #1 zavřen).
5. Rozhodnutí o osudu `test/prismatic/vault_client_test.exs` a `scripts/vault/*` (dokončit vs smazat) zapsáno jako decision.
6. Phase 2 go/no-go doporučení.
