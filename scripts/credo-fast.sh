#!/bin/bash
set -euo pipefail
# Fast Credo analysis - only changed files vs main branch

set -Eeuo pipefail

# Get changed files
CHANGED_FILES=$(git diff --name-only HEAD origin/main 2>/dev/null | grep -E '\.(ex|exs)$' || echo "")

if [ -z "$CHANGED_FILES" ]; then
  # No changes vs main, check unstaged changes
  CHANGED_FILES=$(git diff --name-only HEAD | grep -E '\.(ex|exs)$' || echo "")
fi

if [ -z "$CHANGED_FILES" ]; then
  echo "✅ No Elixir files changed - skipping Credo analysis"
  exit 0
fi

CHANGED_COUNT=$(echo "$CHANGED_FILES" | wc -l | tr -d ' ')
echo "🔍 Running Credo on $CHANGED_COUNT changed files..."

# Create temporary config with only changed files
TEMP_CONFIG=$(mktemp)
cat > "$TEMP_CONFIG" << EOF
%{
  configs: [
    %{
      name: "incremental",
      strict: true,
      parse_timeout: 5000,
      color: true,
      files: %{
        included: [$(echo "$CHANGED_FILES" | sed 's/^/"/; s/$/",/' | tr -d '\n' | sed 's/,$//')],
        excluded: []
      },
      checks: %{
        enabled: [
          ## P0 Critical Checks Only
          {Credo.Check.Regression.StringToAtomMemoryLeak, [priority: :high]},
          {Credo.Check.Regression.ProcessSleepInLib, [priority: :high]},
          {Credo.Check.Regression.MergeConflictMarkers, [priority: :high]},
          {Credo.Check.Regression.HardcodedSecrets, [priority: :high]},
          {Credo.Check.Warning.IExPry, []},
          {Credo.Check.Warning.Dbg, []},
          {Credo.Check.Warning.IoInspect, []}
        ]
      }
    }
  ]
}
EOF

# Run Credo with temporary config
time mix credo --config-file "$TEMP_CONFIG" --strict

# Cleanup
rm "$TEMP_CONFIG"
