# Incident Runbook — Vault

## České shrnutí

12 scénářů s postupem containment→eradication→recovery→hardening. Owner je ve všech případech operátor (bus factor 1 — to je samo o sobě zapsané riziko). Severity: P0 = ohrožení secrets nebo provozu teď, P1 = degradace/riziko, P2 = hygiena.

## Scope / Non-goals

Scope: Vault incidenty. Non-goal: aplikační incidenty Prismatic (mají vlastní `apps/prismatic_health/lib/prismatic_health/incident_manager.ex`), obecné IR procesy.

## Evidence

Threat model `02-threat-model.md` (T1–T10); auth model `04-auth-methods.md`.

## Detailed plan

| # | Incident | Symptom / Detection | Containment (ihned) | Eradication | Recovery | Hardening | Sev |
|---|---|---|---|---|---|---|---|
| 1 | Root token leaked | root token existuje mimo bootstrap okno (audit: `auth/token` root ops) | `vault token revoke <root>`; pokud token neznámý: `vault operator generate-root -decode` NELZE odvolat cizí → **seal Vault** (`vault operator seal`) | audit log review od poslední známé čisté chvíle | generate-root ceremonie → nový admin token → unseal | root revoke ihned po bootstrapu (proč existoval?); zápis do `10-decision-record.md` | **P0** |
| 2 | App token leaked | anomální reads mimo CIDR/čas (audit) | revoke accessor: `vault lease revoke -prefix auth/approle/`; destroy secret_id accessor | zjistit vektor (rendered file? proces env?) | nový wrapped secret_id, restart agenta | zkrátit TTL; zúžit policy; tmpfs check | **P0** |
| 3 | CI token leaked | JWT TTL 15m omezuje okno; audit: reads mimo pipeline čas | disable `auth/jwt` mount (CI přežije — fallback GitLab variables po dobu incidentu) | rotace hodnot, které CI četlo | re-enable s utaženými bound_claims | protected-branch-only claims; audit CI logů | P1 |
| 4 | Vault sealed unexpectedly | alert `core.unsealed==0` bez rebootu | nic nespěchá pro app (rendered env žije); zjistit příčinu PŘED unsealem (OOM? disk? restart? kompromitace → seal je žádoucí!) | dle příčiny | unseal ceremonie (3/5 keys) | RAM limity, `LimitMEMLOCK`, OOM score | P1 (P0 pokud rotace čeká) |
| 5 | Vault node disk full | disk alert 85 % / audit write failure | uvolnit `/var/log/vault` (rotovaná archivace pryč), NE mazat raft dir | logrotate fix, snapshot retence | Vault se odblokuje sám po uvolnění | oddělený mount/kvóta pro logy; P0 disk alert | **P0** |
| 6 | Vault unavailable during deploy | deploy čte prázdný render | deploy STOP (do-not-proceed); poslední rendered env platí pro běžící službu | obnova Vaultu (restart/unseal) | opakovat deploy | deploy gate: `vault status` check do `just pre-deploy-validate` | P1 |
| 7 | Bad policy grants too much | policy diff review / audit ukazuje nečekaně povolený read | `vault policy write` opravené verze z gitu (git = zdroj pravdy, drift se přepíše) | zjistit, zda bylo zneužito (audit) | rotace zasažených secrets pokud čteny | povinný negative test nové policy v lab (runbook §A krok 3) | **P0** pokud čteno; jinak P1 |
| 8 | Secret committed to git | pre-commit SEAL hook hit / `git log -S` nález | NEPŘEPISOVAT historii potichu: hodnotu okamžitě **rotovat** (hodnota v historii = spálená navždy) | po rotaci: history rewrite jen pokud repo není sdílené (jinak marné) | — | rozšířit SEAL scan i na `docs/`, `scripts/`; `.gitignore` audit | **P0** |
| 9 | Lost unseal/recovery key(s) | drill selhal / fyzická ztráta | dokud ≥ threshold (3/5) drží: **ihned** `vault operator rekey` na nové keys | — | rekey dokončen, nové offline kopie 2× | kvartální drill (T8); zápis místa uložení (ne keys!) do offline obálky | **P0** (< threshold = neodvratná ztráta při příštím seal) |
| 10 | Broken cert chain | agent auth failures, `x509` chyby v logu | agent má cached token do TTL — okno na opravu | reissue listener cert z offline CA | restart agent | cert expiry alert 30 d (monitoring) | P1 |
| 11 | Edge node stolen (future) | node offline + fyzická ztráta | revoke node cert (`pki` CRL) / approle secret-id destroy; Tailscale: odstranit zařízení | rotace všech secrets v `kv/edge/prod/<node>/*` | nový node = nová identita, nikdy recyklovat | full-disk encryption na edge uzlech povinné od prvního dne | **P0** |
| 12 | Backup corrupted | restore drill selže | okamžitý mimořádný snapshot (pokud Vault živý) na nové médium | zjistit od kdy (testovat starší snapshoty) | nejnovější validní snapshot = nový baseline | drill častěji; checksum (`sha256sum`) při uložení + při kopii | P1 (P0 pokud současně incident 4/5) |

Společné: každý P0 incident končí zápisem (co, kdy, root cause, co se mění) — bez zápisu není incident uzavřen. Owner: operátor (korczis). Eskalace neexistuje (bus factor 1) — proto jsou preventivní gates (drilly, negative testy) přísnější, než by byly v týmu.

## Decisions

Seal Vaultu je legitimní containment nástroj (incident 1) — aplikace to díky variantě A přežije; tato vlastnost je důvod, proč varianta A vyhrála.

## Unknowns

Off-host backup cíl (ovlivňuje incident 12 recovery).

## Validation

Každý threat T1–T10 má mapovaný incident scénář; scénáře 4+6 explicitně testované v Batch 2 rollback nácviku.

## Rollback

Dokument.

## Next actions

Po Batch 2: nácvik scénářů 4 a 6 (vypnout lab Vault, ověřit, že app žije).
