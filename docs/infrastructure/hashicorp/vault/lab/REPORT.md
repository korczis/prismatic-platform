# LAB Report — běh 2026-07-07

## České shrnutí

Kompletní lab validace Vault modelu proběhla úspěšně na `Vault v2.0.3` (community, dev mode, in-memory, loopback). Taxonomie funguje, všech 8 policy skeletonů je syntakticky validních a chová se přesně dle matice (18/18 testů vč. negativních), integrační vzor varianty A (approle → agent → `EnvironmentFile` → systemd unit) je předveden end-to-end s fake hodnotami. Nalezen 1 reálný provozní poznatek (KV v2 `put` vs `patch`) a 1 verzní zjištění (řada 1.21 je nyní enterprise-only). Žádná běžící služba nebyla dotčena, žádný reálný secret nebyl použit.

## Prostředí

- binary: `~/.local/bin/vault` v2.0.3 community (build 2026-06-17), staženo z releases.hashicorp.com, `sha256sum -c` OK; instalace = 1 soubor, revert = `rm ~/.local/bin/vault`
- server: `vault server -dev -dev-listen-address=127.0.0.1:8200 -dev-root-token-id=lab-root-token-FAKE` (in-memory)
- guardrails před startem: `VAULT_ADDR`/`VAULT_TOKEN` UNSET v prostředí, porty 8200/8201 volné, žádný vault proces (ověřeno `ss`, `pgrep`) — **žádný produkční Vault neexistuje**, kolize vyloučena

## Výsledky

| Krok | Výsledek | Evidence |
|---|---|---|
| `01-seed.sh` — 6 fake dokumentů dle taxonomy | OK | `kv/prismatic/lab/{shared/*,prismatic_web/app,osint/isds}`, `kv/infra/lab/postgresql/url`, verze 1 |
| `02-policies.sh` — `vault policy fmt` + load 8 skeletonů | OK (8/8) | výstup `policy loaded: ...` |
| `03-policy-tests.sh` — capability matice | **18/18 PASS**, exit 0 | vč. negativních: web nesmí write ani `osint/`; crawler nevidí `shared/phoenix`; backup nevidí `kv/*` |
| `04-agent-demo.sh` — approle wrapped secret_id (`num_uses=1`, wrap TTL 120 s) → agent (`exit_after_auth`) → render 0600 do tmpfs → `systemd-run --user` čte env | OK | `PASS: transient unit consumed rendered env`; `PASS: secret_id consumed and removed` |
| `99-teardown.sh` | OK | server killed (inmem — nic nezůstává), runtime dir shred |

## Nálezy

1. **F1 (provozní pravidlo)**: KV v2 `vault kv put` **přepisuje celý dokument** — první běh testů si přepsal `shared/search` (klíč `meilisearch_api_key` zmizel, render dal `<no value>`). Oprava: destruktivní testy jen na scratch path; **operátorská doktrína: na existujících dokumentech výhradně `vault kv patch`**. Promítnout do `../05-policy-model.md` review checklistu při Batch 2.
2. **F2 (verze)**: HashiCorp community řada je nyní 2.0.x; 1.20/1.21 jsou `+ent`-only. Repo artefakt `Dockerfile.vault` (`FROM hashicorp/vault:1.21`) je tím pádem zastaralý/ent — další argument pro D6 (revize/smazání starých vault artefaktů). Produkční pin: **v2.0.3** (aktualizovat runbook při GO).
3. **F3 (pozorování)**: Vault 2.0 přidává built-in policy `default-ceiling` (viděno ve `vault policy list`) — před produkčním bootstrapem přečíst changelog 2.0 (chování ceiling policy vůči approle tokenům), zapsáno jako runbook TODO.
4. **F4 (reprodukční běh #2, 2026-07-07)**: kompletní smoke znovu čistě ze skriptů — 18/18 PASS + agent demo OK. Odhaleny a opraveny 2 bugy v `99-teardown.sh`: (a) `pkill -f 'vault server -dev'` matchoval i obalový shell volajícího (self-kill) → anchored `^vault server -dev`; (b) `rmdir` nechával prázdné podadresáře → `rm -rf`. Přesně kvůli tomuhle se dělá druhý běh.
5. **Incident candidates**: žádné nové; do labu žádná reálná hodnota nevstoupila (seed pouze `FAKE_*`).

## Unknowns (beze změny z Promptu 2)

U1–U4, off-host backup cíl, disk encryption, CI issuer — lab je nezavírá (a nemá).

## Rollback / stav po běhu

- dev server ukončen, runtime dir smazán (`99-teardown.sh`)
- v repu přibyly pouze soubory `lab/` (untracked, dokumentace+skripty, žádné hodnoty)
- jediná trvalá systémová změna: binary `~/.local/bin/vault` (vědomá, revertovatelná)

## Next actions

GO/NO-GO na Batch 2 (`../07-migration-backlog.md`): první ne-kritický dev secret (`MEILISEARCH_API_KEY` dev instance, incident I1) přes trvalejší lab server s file storage. Preconditions: rozhodnout backup otázky z Phase 0 roadmapy.
