# Migration Backlog — env vars → Vault (po dávkách)

## České shrnutí

Šest dávek od dokumentace po produkční secrets. Každá dávka má tvrdé preconditions a „do-not-proceed-if". Produkční secrets (Batch 5) jsou poslední a podmíněné backup+restore drillem a audit logem — ne naopak.

## Scope / Non-goals

Scope: migrace mechanismu doručení secrets. Non-goal: rotace hodnot (samostatně po migraci, per incident I1/I2), změny kódu.

## Evidence

Vlny W1–W3 z `01-secrets-inventory.md`; wedge kritéria z `../04-first-wedge-plan.md`.

## Detailed plan

### Batch 0 — documentation only (TENTO prompt) ✅
- **Objective**: inventory, taxonomy, policies, runbook, threat model — hotovo tímto adresářem.
- **Zbývá v Batch 0**: dotazník zdrojů (U1–U4 z inventáře): kde žijí reálné hodnoty; obsah `audio.env`/`perf.env` (secret vs tuning); `MEILISEARCH_MASTER_KEY` v root unitu.
- **Preconditions**: žádné. **Files**: jen `docs/`. **Validation**: `grep -R "REPLACE_ME\|CHANGE_ME" docs/infrastructure/hashicorp/vault` nachází jen záměrné placeholdery. **Rollback**: smazání docs. **Do-not-proceed-if**: —

### Batch 1 — lab Vault only
- **Objective**: runbook §A end-to-end s fake hodnotami; negative testy policies; agent render flow.
- **Preconditions**: vault binary nainstalován (jediná systémová změna; vyžaduje souhlas — binary, ne služba).
- **Files touched**: žádné v repu; scratch `/tmp`, render do `/run/user/1000/`.
- **Commands**: runbook §A kroky 0–5; navíc `ss -tlnp | grep -E '5432|7700|9000|6379'` (zavření threat UNKNOWN — bindy služeb).
- **Validation**: positive+negative policy test; fake env doručen procesu; `vault policy fmt` na skeletonech.
- **Rollback**: kill dev server (in-memory). **Do-not-proceed-if**: reálná hodnota by měla vstoupit do lab instance.

### Batch 2 — non-critical dev secret
- **Objective**: JEDNA bezpečná dev hodnota (`MEILISEARCH_API_KEY` dev instance = `prismatic_search_key`, incident I1) tekoucí přes trvalejší lab/dev Vault (stále ne produkční bootstrap — může běžet lab server s file storage v `$HOME/.vault-lab`, jasně označený).
- **Preconditions**: Batch 1 OK.
- **Files touched**: `~/.config/systemd/user/prismatic-platform.service` — náhrada 1 řádku `Environment=MEILISEARCH_API_KEY=...` za `EnvironmentFile=` (git-verzovaná záloha unitu PŘED změnou — unit není v repu, zálohu uložit do `docs/infrastructure/hashicorp/vault/backups/unit-backup-YYYY-MM-DD.txt`? NE — unit není secret-free jen po migraci; záloha mimo git).
- **Commands**: agent run; `systemctl --user daemon-reload && systemctl --user restart prismatic-platform`; `curl -fsS localhost:4100/api/v1/health`.
- **Validation**: app běží, search funguje, `grep MEILISEARCH ~/.config/systemd/user/prismatic-platform.service` → už ne plaintext hodnota.
- **Rollback**: vrácení řádku ze zálohy + restart (<2 min).
- **Do-not-proceed-if**: health check po restartu neprošel v rollback okně; Vault lab neběží jako spravovaný proces (agent bez serveru = prázdný render).

### Batch 3 — CI read-only secret
- **Objective**: GitLab CI čte 1 read-only hodnotu přes `jwt` auth (15m TTL).
- **Preconditions**: UNKNOWN zavřen (kde běží runnery, issuer URL); produkční Vault NEBO vědomé rozhodnutí, že CI mluví s lab instancí přes Tailscale (spíš odložit do po-Phase-2).
- **Validation**: pipeline job získá token, přečte hodnotu, token expiruje. **Rollback**: GitLab variable zpět. **Do-not-proceed-if**: Vault by musel být vystaven internetu (nikdy — runner musí dosáhnout přes Tailscale/self-hosted).

### Batch 4 — non-critical worker
- **Objective**: worker/crawler job čte OSINT klíč z Vaultu (policy `prismatic-crawler-prod`).
- **Preconditions**: Batch 2 stabilní; worker release existuje (dnes ne — all-in-one; může počkat na Nomad fázi = varianta C).
- **Do-not-proceed-if**: job má write policy (nesmí existovat).

### Batch 5 — production runtime secrets (W1+W2)
- **Objective**: plná migrace vln W1 (phoenix/DB/search) a W2 (LLM/GitLab/ISDS/OSINT) na produkční Vault z runbooku §B.
- **Preconditions (VŠECHNY)**: produkční bootstrap dokončen vč. audit logu; snapshot timer běží; **restore drill proveden a zapsán**; HA gate rozhodnut; rollback nacvičen v Batch 2.
- **Files touched**: systemd unit(y), agent configy; NIC v `config/`/`apps/`.
- **Commands**: `vault kv put` per dokument (hodnoty z bezpečného zdroje, ne z shell history — `-` stdin input); template rozšíření; restart; poté **rotace** I1/I2 hodnot.
- **Validation**: checklist v `08-backup-restore-audit-monitoring.md` §Validation + `just post-deploy-validate` vzor (three-phase doctrine).
- **Rollback**: EnvironmentFile nahradit statickou kopií (break-glass env file vygenerovaný při migraci, uložený šifrovaně offline) + restart.
- **Do-not-proceed-if**: restore drill chybí; audit log neaktivní; nekryté unknowns U1–U3.

## Decisions

Batch pořadí fixní; Batch 3 a 4 lze prohodit podle toho, co bude dřív reálné (CI issuer vs worker release).

## Unknowns

U1–U4 (inventory), CI runner umístění, `audio.env` obsah.

## Validation / Rollback

Per batch výše.

## Next actions

Batch 0 dokončit (dotazník zdrojů), pak GO/NO-GO na Batch 1 (instalace binary).
