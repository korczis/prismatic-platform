#!/bin/bash
set -euo pipefail
# Helper script to review never-matching case clauses
# Generated: 2025-10-29

set -Eeuo pipefail

echo "========================================"
echo "Never-Matching Clause Review Tool"
echo "========================================"
echo ""
echo "This script analyzes never-matching case clauses and suggests fixes."
echo ""

# Compile and capture warnings
TMPFILE=$(mktemp)
mix compile --force 2>&1 > "$TMPFILE"

# Extract never-matching warnings with context
NEVER_MATCHING=$(grep -c "will never match" "$TMPFILE" || echo "0")

if [ "$NEVER_MATCHING" -eq 0 ]; then
  echo "✓ No never-matching clauses found!"
  rm "$TMPFILE"
  exit 0
fi

echo "Found $NEVER_MATCHING never-matching clause(s)"
echo ""
echo "========================================"
echo "Analysis by File"
echo "========================================"
echo ""

# Group by file
grep "will never match" -A 10 "$TMPFILE" | \
  grep "└─" | \
  sed 's/.*└─ //' | \
  sed 's/ (prismatic[^)]*)//' | \
  cut -d':' -f1 | \
  sort | uniq -c | sort -rn | \
  while read count file; do
    echo "File: $file"
    echo "  Never-matching clauses: $count"
    echo ""

    # Show specific line numbers for this file
    grep "will never match" -A 10 "$TMPFILE" | \
      grep -A 10 "$file" | \
      grep "│" | head -3 | \
      sed 's/^/  /'

    echo ""
    echo "  Suggested fix:"

    # Determine fix based on file pattern
    if echo "$file" | grep -q "disclosure_live.ex"; then
      echo "    - All functions return {:error, :not_implemented}"
      echo "    - Remove {:ok, ...} clauses (dead code)"
      echo "    - Keep only {:error, :not_implemented} handler"
    elif echo "$file" | grep -q "prompt_library_live.ex"; then
      echo "    - Functions return {:ok, []} or {:ok, %{}}"
      echo "    - Replace case with direct pattern match:"
      echo "      {:ok, result} = function_call()"
    elif echo "$file" | grep -q "cognition.*live.ex"; then
      echo "    - create_* functions always succeed"
      echo "    - Replace case with pattern match:"
      echo "      {:ok, entity} = create_entity(params)"
    elif echo "$file" | grep -q "adapter.ex"; then
      echo "    - Streaming functions always succeed"
      echo "    - Replace case with pattern match + exception handling:"
      echo "      {:ok, stream_fn} = make_streaming_request(...)"
      echo "      try do"
      echo "        stream_fn.()"
      echo "      rescue"
      echo "        e -> {:error, inspect(e)}"
      echo "      end"
    else
      echo "    - Review function return type"
      echo "    - Either remove unreachable clause or fix function to return errors"
    fi

    echo ""
    echo "  ────────────────────────────────────"
    echo ""
  done

# Provide specific examples
echo ""
echo "========================================"
echo "Common Fix Patterns"
echo "========================================"
echo ""

echo "Pattern 1: Function ALWAYS succeeds"
echo "────────────────────────────────────"
cat << 'EOF'
# BEFORE (with warning):
case always_succeeds() do
  {:ok, result} -> handle_success(result)
  {:error, reason} ->  # NEVER MATCHES
    handle_error(reason)
end

# AFTER (no warning):
{:ok, result} = always_succeeds()
handle_success(result)
EOF

echo ""
echo ""
echo "Pattern 2: Function ALWAYS fails (stub)"
echo "────────────────────────────────────"
cat << 'EOF'
# BEFORE (with warning):
case not_implemented_stub() do
  {:ok, result} ->  # NEVER MATCHES
    handle_success(result)
  {:error, :not_implemented} ->
    show_not_implemented_message()
end

# AFTER (no warning):
case not_implemented_stub() do
  {:error, :not_implemented} ->
    show_not_implemented_message()
end

# OR better:
{:error, :not_implemented} = not_implemented_stub()
socket
|> put_flash(:info, "Feature not yet implemented")
EOF

echo ""
echo ""
echo "Pattern 3: Wrong error atom expected"
echo "────────────────────────────────────"
cat << 'EOF'
# BEFORE (with warning):
case load_snapshot(id) do
  {:ok, snapshot} -> process(snapshot)
  {:error, :not_found} ->  # WRONG - function returns :load_failed
    handle_not_found()
  {:error, :load_failed} ->
    handle_load_failed()
end

# AFTER (no warning):
case load_snapshot(id) do
  {:ok, snapshot} ->
    process(snapshot)
  {:error, :load_failed} ->
    socket |> put_flash(:error, "Failed to load snapshot")
end
EOF

echo ""
echo ""
echo "========================================"
echo "Automated Fix (EXPERIMENTAL)"
echo "========================================"
echo ""
echo "WARNING: This will modify files. Review changes carefully!"
echo ""
read -p "Generate automated fix patches? (y/N) " -n 1 -r
echo ""

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
  echo "Skipping automated fixes."
  rm "$TMPFILE"
  exit 0
fi

echo ""
echo "Creating patch files in /tmp/warning-fixes/"
mkdir -p /tmp/warning-fixes

# Generate individual fix patches for each file
grep "will never match" -A 10 "$TMPFILE" | \
  grep "└─" | \
  sed 's/.*└─ //' | \
  sed 's/ (prismatic[^)]*)//' | \
  cut -d':' -f1 | \
  sort -u | \
  while read file; do
    filename=$(basename "$file")
    echo "Creating patch for: $filename"

    # Extract relevant warnings for this file
    grep -A 15 "$file" "$TMPFILE" | \
      grep -A 10 "will never match" > "/tmp/warning-fixes/${filename}.warnings.txt"

    echo "  → /tmp/warning-fixes/${filename}.warnings.txt"
  done

echo ""
echo "Patch files created. Review them before applying."
echo ""
echo "To manually fix:"
echo "  1. Review warnings in /tmp/warning-fixes/*.warnings.txt"
echo "  2. Edit the corresponding source files"
echo "  3. Remove never-matching clauses or fix return types"
echo "  4. Run: mix compile --force"
echo "  5. Verify: ./scripts/report_remaining_warnings.sh"

# Cleanup
rm "$TMPFILE"

echo ""
echo "========================================"
echo "Done!"
echo "========================================"
