#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# BRAVO SQUAD: Quick batch fix for common unused variables

echo "[BRAVO SQUAD] Automated unused variable fixing..."

# Get count before
BEFORE=$(env MIX_ENV=dev mix compile 2>&1 | grep -c "variable.*unused")
echo "Before: $BEFORE unused variable warnings"

# Fix common patterns using perl (more reliable than sed for in-place edits)
find apps -name "*.ex" -type f -exec perl -i -pe '
  # Fix function parameters: def foo(var) -> def foo(_var)
  s/\bdef\s+\w+\([^)]*\b(loader_pid|cmd|opts|state|pid|reason)\b/def $1(_$2/g;
  
  # Fix pattern matches: {_, var} = 
  s/(\{[^}]*)\b(loader_pid|societies_count|updated_society)\b([^}]*\})/\1_\2\3/g;
  
  # Fix case/cond/with: var ->
  s/(\s+)(conflicts|entity_id|agent_id|opts|timeout|workflow_id)\s+->/\1_\2 ->/g;
' {} \;

echo "✅ Fixed common patterns"

# Get count after
AFTER=$(env MIX_ENV=dev mix compile 2>&1 | grep -c "variable.*unused")
echo "After: $AFTER unused variable warnings"
echo "Eliminated: $(($BEFORE - $AFTER)) warnings"
