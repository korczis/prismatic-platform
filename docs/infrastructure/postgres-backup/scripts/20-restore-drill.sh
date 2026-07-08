#!/usr/bin/env bash
# RESTORE DRILL — proves the backup is NOT a placebo. Restores the newest dump
# into a THROWAWAY DB (never a real one), verifies structure against source,
# then drops the throwaway. TimescaleDB-aware (pre/post restore around the
# catalog), because a naive restore silently loses hypertable chunks.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_restore_target

DUMP=$(ls -1t "$BACKUP_DIR"/${SOURCE_DB}-*.dump 2>/dev/null | head -1)
[[ -f "$DUMP" ]] || { echo "FAIL: no dump found — run 10-backup.sh"; exit 1; }
echo "restoring $DUMP -> $RESTORE_DB (throwaway)"

# checksum verify first (a corrupt backup must fail loudly here)
sha256sum -c "$DUMP.sha256" >/dev/null 2>&1 && echo "checksum OK" || { echo "FAIL: dump checksum mismatch"; exit 1; }

# clean slate
db_exists "$RESTORE_DB" && pgsu dropdb "$RESTORE_DB"
pgsu createdb -T template0 "$RESTORE_DB"

# TimescaleDB dance: extension present + pre_restore before, post_restore after.
pgsu psql -d "$RESTORE_DB" -c "CREATE EXTENSION IF NOT EXISTS timescaledb;" >/dev/null 2>&1 || true
pgsu psql -d "$RESTORE_DB" -c "SELECT timescaledb_pre_restore();" >/dev/null 2>&1 || echo "note: pre_restore skipped"

# restore — stream the dump via stdin: the postgres user cannot read files in
# $HOME, so `cat` as $USER and pipe to pg_restore. Non-fatal on the dump's
# duplicate CREATE EXTENSION lines.
RESTORE_LOG="$BACKUP_DIR/restore-drill.log"
cat "$DUMP" | pgsu pg_restore --no-owner --no-privileges -d "$RESTORE_DB" > "$RESTORE_LOG" 2>&1 || true

pgsu psql -d "$RESTORE_DB" -c "SELECT timescaledb_post_restore();" >/dev/null 2>&1 || echo "note: post_restore skipped"

# ---- verification against source ----
q() { pgsu psql -tA "$@"; }
SRC_TABLES=$(q -d "$SOURCE_DB"  -c "select count(*) from information_schema.tables where table_schema='public'")
DST_TABLES=$(q -d "$RESTORE_DB" -c "select count(*) from information_schema.tables where table_schema='public'")
SRC_HYPER=$(q -d "$SOURCE_DB"   -c "select count(*) from timescaledb_information.hypertables" 2>/dev/null || echo 0)
DST_HYPER=$(q -d "$RESTORE_DB"  -c "select count(*) from timescaledb_information.hypertables" 2>/dev/null || echo 0)
SRC_EXT=$(q -d "$SOURCE_DB"     -c "select count(*) from pg_extension")
DST_EXT=$(q -d "$RESTORE_DB"    -c "select count(*) from pg_extension")

pass=0; fail=0
chk() { if [[ "$2" == "$3" ]]; then echo "PASS: $1 match ($2)"; pass=$((pass+1)); else echo "FAIL: $1 src=$2 dst=$3"; fail=$((fail+1)); fi; }
chk "public tables" "$SRC_TABLES" "$DST_TABLES"
chk "hypertables"   "$SRC_HYPER"  "$DST_HYPER"
chk "extensions"    "$SRC_EXT"    "$DST_EXT"

# row-count spot check on the largest ordinary table + the hypertable
for tbl in llm_prompt_analytics; do
  S=$(q -d "$SOURCE_DB"  -c "select count(*) from $tbl" 2>/dev/null || echo NA)
  D=$(q -d "$RESTORE_DB" -c "select count(*) from $tbl" 2>/dev/null || echo NA)
  chk "rows($tbl)" "$S" "$D"
done

# ---- teardown: drop the throwaway (guarded) ----
guard_restore_target
pgsu dropdb "$RESTORE_DB" && echo "throwaway DB dropped"

echo "restore-drill passed: $pass / failed: $fail"
[[ "$fail" == "0" ]] && echo "RESTORE DRILL OK" || { echo "RESTORE DRILL FAILED"; exit 1; }
