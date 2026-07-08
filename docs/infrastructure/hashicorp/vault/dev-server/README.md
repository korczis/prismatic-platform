# Persistent DEV Vault (Batch 2 substrate)

## České shrnutí

Trvalý dev Vault — **raft storage** (přežije reboot, na rozdíl od inmem labu z Promptu 3), běží jako **user-level systemd služba** na `127.0.0.1:8210`, drží **fake/dev-only** secrets. Slouží jako podklad pro Batch 2 migrace (`../07-migration-backlog.md`) a jako reálný Vault backend pro první dev worker (gate G3). Stav 2026-07-07: **nainstalováno, běží, persistence ověřena restartem**.

## Odlišení od ostatních Vault instancí

| Instance | Storage | Port | Účel |
|---|---|---|---|
| inmem lab (`../lab/`) | inmem | 8200 | Prompt 3 — policy sémantika, po killu nic |
| **dev-server (tento)** | **raft** | **8210** | trvalý dev backend, fake/dev secrets, přežívá reboot |
| integration lab (`../../integration/vault-nomad-lab/`) | inmem | 8200 | Prompt 5/6 — Vault+Nomad WI |
| produkce (`../00-bootstrap-runbook.md §B`) | raft | 8200 | 5/3 unseal, TLS, offline keys — NEEXISTUJE |

Odlišný port 8210 je záměrný guard proti kolizi s inmem laby na 8200.

## DEV vs PROD kompromisy (vědomé)

| Aspekt | DEV (tady) | PROD (runbook §B) |
|---|---|---|
| unseal | 1/1, keys v `~/.vault-dev/UNSEAL-KEYS-DEV.txt` (0600) | 5/3 Shamir, keys offline 2× mimo host |
| TLS | vypnuto (loopback) | povinné |
| storage | `~/.vault-dev/data` (sda) | raft + off-host snapshoty |
| root token | v key souboru (dev pohodlí) | jednorázový, revokovaný po bootstrapu |
| mlock | fallback `disable_mlock=true` (user service nemá CAP_IPC_LOCK) | mlock nebo setcap |

Klíče na disku jsou přijatelné VÝHRADNĚ proto, že instance nese jen fake/dev hodnoty. Žádná reálná produkční hodnota sem nesmí (stejné pravidlo jako laby).

## Skripty

`10-install.sh` (render config+unit s reálným `$HOME`, install user service, mlock fallback) · `20-bootstrap.sh` (init 1/1, unseal, audit, kv-v2, seed fake, worker+crawler policies) · `30-unseal.sh` (po rebootu) · `40-snapshot.sh` (raft snapshot, keep 7) · `99-uninstall.sh` (stop+wipe, reversible).

## Quick start

```bash
docs/infrastructure/hashicorp/vault/dev-server/scripts/10-install.sh
docs/infrastructure/hashicorp/vault/dev-server/scripts/20-bootstrap.sh
# po rebootu:
docs/infrastructure/hashicorp/vault/dev-server/scripts/30-unseal.sh
```

## Nálezy z instalace (2026-07-07)

- **F-G3.1**: user-level systemd ignoruje `AmbientCapabilities=CAP_IPC_LOCK` → `10-install.sh` detekuje a padá zpět na `disable_mlock=true` (dev-only), jinak by služba crash-loopovala na mlock.
- **F-G3.2 (opakovaný pattern)**: `vault status` vrací exit 2 při sealed/uninitialized; `set -o pipefail` + `... | grep` pak maskuje dostupný server jako nedostupný. Všechny status-checky přepsány na „zachytit JSON předem, pak grep". Stejný třídní bug jako F4 (vault lab) / F-I2 (integrace) — **kandidát na sdílený `vault_status_json()` helper** napříč všemi Vault skripty.
- **F-G3.3**: init JSON je pretty-printed (multiline) → single-line regex na `unseal_keys_b64` selhal; parse helpery `dev_unseal_key`/`dev_root_token` v `lib.sh`.

## Persistence

Ověřeno: `systemctl --user restart vault-dev` → data (`initialized:true`) i seed secret přežily; `30-unseal.sh` odemkl. To je jádro rozdílu proti inmem labu.

## Rollback

`scripts/99-uninstall.sh` — zastaví a smaže službu i `~/.vault-dev`. Reversible, žádný dopad mimo dev instanci.

## Next

Batch 2 reálné (dev) použití: napojit dev worker release (G2) na tento Vault přes agent/Nomad WI (dev-only). Produkce dál čeká na `00-bootstrap-runbook.md §C` HA gate.
