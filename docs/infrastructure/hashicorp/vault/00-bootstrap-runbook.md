# Vault Bootstrap Runbook

## České shrnutí

Dvoustupňový runbook: (A) **lab/dev bootstrap** — spustitelný hned, in-memory, fake hodnoty, validuje taxonomii+policies+agent flow; (B) **production bootstrap** — přesné kroky BEZ spuštění (výslovné povolení = samostatný krok, viz tvrdé pravidlo #3). HA decision gate: pro node-01 je kandidát single-node raft; formálně **blokováno** dokud unknowns (backup drill, disk šifrování) nejsou zavřené.

## Scope

Instalace→init→unseal→audit→mounts→policies→auth→agent→backup→smoke test. Prostředí lab a prod (lokální systemd).

## Non-goals

Spuštění produkčního Vaultu; migrace reálných secrets (Batch 2+); Fly.io Vault (`fly.vault.toml` v repu — mimo scope, decision D6).

## Evidence

- Existující skripty `scripts/vault-init.sh` (`-key-shares=5 -key-threshold=3`), `scripts/vault/deploy-vault.sh` — použity jako reference, ne spouštěny; Fly-orientace vyžaduje revizi.
- Host: systemd-native provoz (discovery), user unit vzor `prismatic-platform.service`.
- Binary chybí: `command -v vault` → NOT INSTALLED.

## Detailed plan

### A. Lab/dev bootstrap (spustitelné, bez rizika)

```bash
# 0. instalace binary (jediná systémová změna; balíček, ne služba)
#    HashiCorp apt repo NEBO unzip do ~/.local/bin — bez systemd unit v lab fázi
vault version   # očekávané: Vault v1.x (binary check)

# 1. dev server — VÝHRADNĚ interaktivně, in-memory, nikdy jako služba
vault server -dev -dev-listen-address=127.0.0.1:8200
export VAULT_ADDR='http://127.0.0.1:8200'   # dev mode: bez TLS, OK jen v lab

# 2. taxonomy smoke (FAKE hodnoty!)
vault secrets enable -version=2 -path=kv kv
vault kv put kv/prismatic/lab/shared/phoenix secret_key_base=CHANGE_ME_FAKE live_view_signing_salt=CHANGE_ME_FAKE
vault kv put kv/prismatic/lab/shared/search meilisearch_api_key=CHANGE_ME_FAKE

# 3. policy validace (lab kopie prod policies s lab paths)
sed 's|/prod/|/lab/|' docs/infrastructure/hashicorp/vault/policies/prismatic-web-prod.hcl | vault policy write prismatic-web-lab -
vault token create -policy=prismatic-web-lab -ttl=1h   # test token
VAULT_TOKEN=<test> vault kv get kv/prismatic/lab/shared/phoenix      # MUSÍ projít
VAULT_TOKEN=<test> vault kv put kv/prismatic/lab/shared/phoenix x=y  # MUSÍ selhat (read-only)

# 4. agent flow (viz config/env/vault.env.example + agent template)
vault auth enable approle
vault write auth/approle/role/prismatic-app-lab token_policies=prismatic-web-lab token_ttl=1h secret_id_num_uses=1
vault agent -config=/tmp/REPLACE_ME/vault-agent-lab.hcl   # renders /run/user/1000/prismatic/lab.env
systemd-run --user --wait -p EnvironmentFile=/run/user/1000/prismatic/lab.env /usr/bin/env | grep -i meili

# 5. úklid: Ctrl-C dev server (nic neperzistuje), rm rendered files
```

Kritéria: krok 3 negative test selže správně; krok 4 doručí fake hodnotu procesu. Žádná reálná hodnota nesmí do lab instance.

### B. Production bootstrap (kroky bez exekuce — vyžaduje samostatné GO)

1. **Install**: distribuční balíček (HashiCorp apt repo) → `/usr/bin/vault`; dedikovaný systémový user `vault`; `mlock` capability (`setcap cap_ipc_lock=+ep`) NEBO zdůvodněné `disable_mlock` (viz `config/vault.example.hcl`).
2. **Storage**: `storage "raft"` v `/var/lib/vault/raft` (single node, `node_id = node-01`). Pozn.: stejný disk sda jako vše — riziko T2, kompenzace backupem.
3. **Listener**: `127.0.0.1:8200`, TLS i na loopbacku (self-signed CA vygenerovaná offline; agent dostane CA cert). Tailscale bind až v edge fázi.
4. **systemd**: unit dle `config/systemd/vault.service.example` (system unit, ne user — přežije logout).
5. **Init**: `vault operator init -key-shares=5 -key-threshold=3` → 5 unseal keys + root token. Keys: 2 fyzická offline místa, NIKDY na sda, NIKDY do gitu/Vaultu. Root token: použít jen pro kroky 6–9.
6. **Audit**: `vault audit enable file file_path=/var/log/vault/audit.log` — PŘED prvním secretem.
7. **Mounts + policies**: `vault secrets enable -version=2 -path=kv kv`; `vault policy write` všech policies z `policies/` (git = zdroj pravdy).
8. **Auth**: `vault auth enable approle`; role `prismatic-app-prod` (CIDR-bound, viz `04-auth-methods.md`); admin token (`prismatic-admin`, ttl 8h).
9. **Root revoke**: `vault token revoke <root>`. Break-glass = `generate-root` ceremonie.
10. **Backup**: systemd timer `vault-snapshot.timer` → `vault operator raft snapshot save` + age/GPG šifrování + off-host kopie (viz `08-backup-restore-audit-monitoring.md`).
11. **Monitoring**: telemetry stanza (Prometheus), seal-status check do existující health infrastruktury.
12. **Smoke testy**: `vault status` (unsealed, raft leader), audit log roste, agent render funguje s fake path, restore drill snapshotu do lab instance.

### C. HA decision gate

| Varianta | Kdy ano | Kdy ne | Riziko | Recovery | Zátěž |
|---|---|---|---|---|---|
| **Single-node raft** (kandidát) | 1 uzel, 1 operátor — dnešní stav | při >1 kritickém konzumentu s HA nároky | výpadek nodu = žádná rotace (boot app OK díky rendered env) | restore ze snapshotu | LOW |
| 3-node raft | ≥3 trvalé uzly ve ≥2 failure domains | domácí lab s 1 fyzickým místem — falešná HA (společný přívod/NAT) | operační komplexita bez reálné redundance | autounseal/peers | HIGH |
| External storage (Consul/PG) | nikdy pro tento cluster (Consul=NO; PG jako storage = kruhová závislost s vlastní DB) | — | kruhová závislost | — | HIGH |
| Managed (HCP Vault) | tým bez kapacity na provoz | lokální-first platforma, secrets do cloudu třetí strany, internet závislost pro lokální boot | latence, důvěra, cena | vendor | LOW (za cenu suverenity) |

**GATE STATUS: BLOCKING.** Rozhodnutí „single-node raft" je podmíněné splněním: (1) restore drill proveden, (2) unseal keys uloženy offline 2×, (3) disk šifrování node-01 zjištěno (UNKNOWN). Bez toho se produkční bootstrap nezahajuje.

## Decisions

D-runbook-1: TLS i na loopback listeneru (agent ověřuje CA) — konzistentní návyk před edge fází. D-runbook-2: system-level unit (ne user unit) pro vault server. D-runbook-3: root token je jednorázový bootstrap nástroj.

## Unknowns

Disk šifrování node-01 (LUKS?); apt repo dostupnost vs binary pin verze (zvolit a pinovat při GO).

## Validation

Lab část: kroky 2–4 s očekávanými výsledky (pozitivní i negativní test). Prod část: 12 kroků, každý s ověřitelným výstupem (`vault status`, audit log, snapshot restore).

## Rollback

Lab: kill procesu (in-memory). Prod (po případném GO): `systemctl stop vault && rm -rf /var/lib/vault/raft` vrací stav před init — proto migrace reálných secrets až po restore drillu, nikdy současně s bootstrapem.

## Next actions

Spustit lab část (Batch 1 v `07-migration-backlog.md`); zavřít gate unknowns.
