#!/usr/bin/env bash
# Postgres backup drill — common env + HARD guards.
# Backup is read-only (pg_dump). Restore drill runs ONLY into a throwaway DB,
# NEVER over a real database. This closes discovery unknown #1 (no backup) and
# gate G7. Postgres 17.10, native systemd (postgresql@17-main).
set -euo pipefail

PGSU="sudo -n -u postgres"                 # passwordless peer auth (verified Prompt 9)
SOURCE_DB="${SOURCE_DB:-prismatic_dev}"     # primary dev DB (501 MB, TimescaleDB+PostGIS)
RESTORE_DB="prismatic_restore_drill"        # throwaway target — hardcoded, never a real DB
BACKUP_DIR="$HOME/.pg-backups"              # outside the repo
mkdir -p "$BACKUP_DIR"

# Real databases that must NEVER be a restore/drop target.
REAL_DBS="prismatic_dev prismatic_ir_pvm_dev ai_drift_dev hawkeye_dev sparkline_dev postgres template0 template1"

guard_restore_target() {
  # RESTORE_DB must be the throwaway name AND must not be in the real list.
  [[ "$RESTORE_DB" == "prismatic_restore_drill" ]] || { echo "GUARD FAIL: restore target changed"; exit 1; }
  for d in $REAL_DBS; do
    [[ "$RESTORE_DB" == "$d" ]] && { echo "GUARD FAIL: refusing to target real DB $d"; exit 1; }
  done
  return 0   # last [[ ]] in the loop is false -> exit status 1; set -e would abort
}

pgsu() { $PGSU "$@"; }
db_exists() { pgsu psql -tAc "select 1 from pg_database where datname='$1'" 2>/dev/null | grep -q 1; }
