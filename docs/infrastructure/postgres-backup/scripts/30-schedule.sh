#!/usr/bin/env bash
# Install the daily backup timer as a user systemd unit (no root).
# The RESTORE DRILL is intentionally NOT auto-scheduled here — it creates a
# throwaway 500MB DB and should be run deliberately (weekly/pre-release).
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$HOME/.config/systemd/user"
sed "s|REPLACE_ME_HOME|$HOME|g" "$SRC/systemd/pg-backup.service" > "$HOME/.config/systemd/user/pg-backup.service"
cp "$SRC/systemd/pg-backup.timer" "$HOME/.config/systemd/user/pg-backup.timer"
systemctl --user daemon-reload
systemctl --user enable --now pg-backup.timer
systemctl --user list-timers pg-backup.timer --no-pager | head -3
echo "SCHEDULED: daily backup at 03:30. Restore drill run manually: scripts/20-restore-drill.sh"
