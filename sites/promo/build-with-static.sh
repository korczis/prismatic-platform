#!/usr/bin/env bash
# build-with-static.sh — legacy shim → scripts/safe-zola-build.sh.
#
# 🇨🇿 Původní script používal `set -e` + přímý `zola build` bez ohraničení.
#     Nyní deleguje na bezpečný wrapper. Zola už neignoruje static/ — ten se
#     kopíruje automaticky během buildu, takže žádný post-build `cp` není
#     potřeba (původní `cp -r static/* public/` byl workaround pro starší bug,
#     který je dávno opraven).

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[build-with-static] DELEGATING to scripts/safe-zola-build.sh"
exec bash "$SCRIPT_DIR/scripts/safe-zola-build.sh"
