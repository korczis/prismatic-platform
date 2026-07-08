#!/usr/bin/env bash
# READ-ONLY backup: pg_dump -Fc of the source DB + globals (roles). Checksummed.
# Production adds age/GPG encryption + off-host copy (mirrors Vault snapshot doctrine).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

db_exists "$SOURCE_DB" || { echo "FAIL: source DB $SOURCE_DB not found"; exit 1; }
TS=$(date +%Y%m%d-%H%M%S)
DUMP="$BACKUP_DIR/${SOURCE_DB}-${TS}.dump"       # custom format (compressed, selective restore)
GLOBALS="$BACKUP_DIR/globals-${TS}.sql"

echo "backing up $SOURCE_DB (read-only pg_dump -Fc)…"
# Stream to stdout and redirect as $USER — the postgres user cannot write into
# $HOME. -Fc to stdout is fully supported.
pgsu pg_dump -Fc --no-owner --no-privileges -d "$SOURCE_DB" > "$DUMP.tmp"
mv "$DUMP.tmp" "$DUMP"
pgsu pg_dumpall --globals-only > "$GLOBALS" 2>/dev/null || true

sha256sum "$DUMP" | tee "$DUMP.sha256"
echo "backup: $DUMP ($(stat -c %s "$DUMP") bytes)"

# retention: keep 7 newest dumps + their sidecars
ls -1t "$BACKUP_DIR"/${SOURCE_DB}-*.dump 2>/dev/null | tail -n +8 | while read -r old; do
  rm -f "$old" "$old.sha256"
done
echo "BACKUP OK"
