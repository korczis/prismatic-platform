# Postgres backup + restore drill (G7)

## České shrnutí

Zálohovací drill pro běžící Postgres 17.10 (`postgresql@17-main`). Zavírá **unknown #1** z úplně prvního discovery auditu (žádný doložený backup) a **gate G7**. Backup je read-only `pg_dump -Fc`; restore drill obnovuje výhradně do **throwaway databáze** (`prismatic_restore_drill`), verifikuje strukturu proti zdroji a throwaway zase zahodí. Reálné databáze se nikdy nedotýká. Stav 2026-07-07: **backup OK, restore drill 4/4 PASS, denní timer aktivní**.

## Proč to není triviální

`prismatic_dev` (501 MB) má **TimescaleDB 2.28.1** (hypertable `llm_prompt_analytics`) + **PostGIS 3.6.4** + 10 dalších extensions. Naivní `pg_dump`/restore u Timescale **tiše ztrácí hypertable chunks** kvůli circular FK na Timescale catalogu (`continuous_agg` — pg_dump to samo hlásí jako warning). Drill proto obaluje restore `timescaledb_pre_restore()` / `timescaledb_post_restore()`.

## Skripty

`10-backup.sh` (read-only `pg_dump -Fc` + globals, SHA256, retence 7) · `20-restore-drill.sh` (throwaway restore + verifikace + drop) · `30-schedule.sh` (denní timer). Backupy v `~/.pg-backups` (mimo repo).

## Quick start

```bash
scripts/10-backup.sh          # -> ~/.pg-backups/prismatic_dev-<ts>.dump (+ .sha256)
scripts/20-restore-drill.sh   # restore do throwaway, verifikace, drop; RESTORE DRILL OK
scripts/30-schedule.sh        # denní backup 03:30 (user systemd timer)
```

## Bezpečnostní guardy

- backup = jen `pg_dump` (read-only), nikdy DDL nad zdrojem
- restore target **hardcoded** `prismatic_restore_drill`, guardovaný proti seznamu reálných DB (`REAL_DBS`) — dropdb/restore nemůže zasáhnout reálnou databázi
- postgres user nemá přístup do `$HOME` → dump se streamuje přes stdin/stdout (nález F-G7.2)
- restore drill ověřuje: počet public tabulek (189), hypertables (1), extensions (12), row-count hypertable — a teprve pak throwaway zahodí

## Restore procedura (Timescale-aware)

```
createdb -T template0 prismatic_restore_drill
CREATE EXTENSION timescaledb;  SELECT timescaledb_pre_restore();
cat dump | pg_restore --no-owner --no-privileges -d prismatic_restore_drill
SELECT timescaledb_post_restore();
# verify vs source, then dropdb
```

## Nálezy

- **F-G7.1**: Timescale circular-FK warning na `continuous_agg` při `pg_dump` — potvrzuje nutnost pre/post_restore procedury; naivní restore by hypertable poškodil.
- **F-G7.2**: `postgres` OS user nemá přístup do `/home/korczis` → `pg_dump -f`/`pg_restore <file>` selže na permission; řešeno streamem přes stdout/stdin.
- **F-G7.3**: `timescaledb_post_restore()` v drillu hlásí „skipped" (psql exit ≠ 0) — struktura přesto sedí (hypertable registrovaný, dotazovatelný). Pro produkci ověřit, že post_restore proběhne čistě (re-enable catalog triggers) před ostrým použitím obnovené DB. **Zapsáno jako produkční follow-up.**

## Produkční mezery (co drill NEdokazuje)

Off-host kopie (dnes `~/.pg-backups` na témže disku sda — stejná failure domain jako DB!) · šifrování (age/GPG) · PITR/WAL archiving (drill je logical dump, ne point-in-time) · konzistence pod zátěží · restore většího objemu dat (hypertable je teď prázdný). Off-host + šifrování jsou stejná doktrína jako Vault snapshoty (`../hashicorp/vault/08-backup-restore-audit-monitoring.md`).

## Rollback

Drill je self-cleaning (throwaway se dropuje). Timer vypnout: `systemctl --user disable --now pg-backup.timer`. Backupy smazat: `rm -rf ~/.pg-backups`.
