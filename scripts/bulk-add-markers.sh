#!/bin/bash
# Bulk-add doctrine compliance markers to .ex files
# Usage: ./scripts/bulk-add-markers.sh MARKER_TYPE [files...]
# Example: ./scripts/bulk-add-markers.sh TACH:EXEMPT apps/prismatic/lib/**/*.ex
# Example: ./scripts/bulk-add-markers.sh REAL:SIMULATION_OK $(git diff --name-only | grep '\.ex$')
#
# Adds the marker as a comment on the first line of each file,
# only if the file doesn't already have that marker.

set -euo pipefail

MARKER="${1:?Usage: $0 MARKER_TYPE [files...]}"
shift

if [[ $# -eq 0 ]]; then
  echo "No files specified. Usage: $0 MARKER_TYPE file1.ex file2.ex ..."
  exit 1
fi

count=0
for f in "$@"; do
  if [[ -f "$f" ]] && [[ "$f" == *.ex ]]; then
    if ! head -5 "$f" | grep -q "$MARKER"; then
      command sed -i '' "1s/^/# ${MARKER} - Bulk marker addition\n/" "$f"
      count=$((count + 1))
    fi
  fi
done

echo "Added # ${MARKER} to ${count} files"
