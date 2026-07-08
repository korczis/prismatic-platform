# Prompt 9/10 — G7 Postgres backup drill

## České shrnutí

G7 splněna: reálný backup + restore drill běžícího Postgresu, ověřený proti struktuře zdroje, s denním timerem. Zavírá unknown #1 z prvního discovery auditu (žádný doložený backup) — jediná zbývající čistě infrastrukturní položka nezávislá na HW. Reálná data se během celého drillu nedotkla.

## Provedeno (`docs/infrastructure/postgres-backup/`)

- **Backup**: `pg_dump -Fc` prismatic_dev (501 MB → 23.8 MB custom dump) + globals + SHA256. Read-only.
- **Restore drill**: obnova do throwaway `prismatic_restore_drill`, Timescale-aware (`pre_restore`/`post_restore`), verifikace vs zdroj → **4/4 PASS** (189 public tabulek, 1 hypertable, 12 extensions, row-count hypertable), throwaway zahozen.
- **Schedule**: user systemd `pg-backup.timer` denně 03:30 (aktivní; restore drill zůstává manuální — vytváří 500 MB throwaway).
- **Ověřeno**: všech 5 reálných DB nedotčeno (`prismatic_dev` stále 501 MB), throwaway pryč.

## Klíčové nálezy

- **F-G7.1**: `prismatic_dev` má TimescaleDB 2.28.1 + PostGIS 3.6.4; pg_dump hlásí circular-FK warning na Timescale `continuous_agg` → naivní restore by hypertable poškodil. Drill proto obaluje restore Timescale pre/post procedurou. **Platforma dosud neměla žádný backup postup, který by tohle řešil** — to je reálné riziko, které G7 odhalila.
- **F-G7.2**: `postgres` OS user nevidí do `$HOME` → dump/restore přes soubor selže na permission; řešeno streamem stdout/stdin.
- **F-G7.3**: `timescaledb_post_restore()` v drillu „skipped" (struktura přesto OK) — produkční follow-up: ověřit čistý post_restore před ostrým použitím obnovené DB.

## Produkční mezery (explicitně)

Backup je dnes na **témže disku sda jako DB** (stejná failure domain — chybí off-host kopie); chybí šifrování a PITR/WAL archiving. Stejná doktrína jako Vault snapshoty. Pro reálný workload zapisující do DB je tohle nutné dořešit, ale samotná restorability je teď ověřená.

## Readiness gate po Promptu 9

Splněno: runtime pattern (P3–6), G2, G3, G4, G5, **G7**. Zbývá: **G6** (druhý uzel / izolační důvod — blokováno absencí HW), **G1** (reálný kandidát, type=service). G7 odemyká Batch 5 z migračního backlogu i reálný worker po stránce „máme ověřený backup".

## Doporučení pro Prompt 10/10

Série se blíží konci. Zbývající položky jsou buď blokované HW (G6), nebo už jen orchestrace hotových dílů (G1 reálný workload = kombinace G2 release + G3 Vault + G4 Nomad + G7 backup, s off-host backup jako jedinou tvrdou precondition navíc). **Prompt 10/10 by měl být konsolidace**: end-to-end doktrína „first real dev worker", souhrn celé série (co běží, co je gate, co je produkční mezera), a rozhodnutí, které trvalé dev služby ponechat vs uklidit. Ne otevírat novou frontu.
