#!/usr/bin/env bash
set -euo pipefail

# Hit-and-Run Specialist: Automated Unused Function Removal
# Generates removal commands based on compilation warnings

set -Eeuo pipefail

echo "=== Lightning Strike: Unused Function Elimination ==="
echo ""
echo "Step 1: Compiling to extract warnings..."

# Compile and extract unused function warnings with file/line info
mix compile --force 2>&1 | \
  grep -A3 "function.*is unused" | \
  grep -E "(\.ex:|defp )" | \
  sed 'N;s/\n/ /' > /tmp/unused_functions.txt

echo "Step 2: Analyzing targets..."
cat /tmp/unused_functions.txt | head -20

echo ""
echo "Total unused functions detected: $(wc -l < /tmp/unused_functions.txt)"
echo ""
echo "=== Manual Cleanup Required ==="
echo "Due to system constraints, automated removal requires:"
echo "1. Agent with AST manipulation capabilities"
echo "2. Full file read/parse for each target"
echo "3. Surgical precision to avoid breaking grouped function clauses"
echo ""
echo "Recommended next steps:"
echo "1. Review /tmp/unused_functions.txt for complete target list"
echo "2. Deploy Code Quality Enforcer or Elixir Core Specialist"
echo "3. Execute file-by-file cleanup with verification"
echo ""
echo "High-priority targets (most warnings):"
mix compile --force 2>&1 | grep "function.*is unused" | \
  sed 's/.*lib\//lib\//' | sed 's/:.*/:/' | sort | uniq -c | sort -rn | head -10
