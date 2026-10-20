#!/bin/bash
set -euo pipefail
# generate_test_skeleton.sh - Generate test skeleton for a given module file
# Usage: ./scripts/generate_test_skeleton.sh <module_file>

set -Eeuo pipefail

# `${1:-}`: under `set -u` a bare `$1` aborted with "unbound variable" when no
# argument was given, so the usage text below was unreachable (#2109).
MODULE_FILE=${1:-}

if [ -z "$MODULE_FILE" ]; then
  echo "Usage: $0 <module_file>"
  echo "Example: $0 apps/prismatic/lib/prismatic/llm/supervisor.ex"
  exit 1
fi

if [ ! -f "$MODULE_FILE" ]; then
  echo "Error: File not found: $MODULE_FILE"
  exit 1
fi

# Extract module name
# grep exits 1 on a file without `defmodule`; under `set -e` + pipefail a bare
# assignment aborted here silently and the error below was unreachable (#2109).
if ! MODULE_NAME=$(grep -m 1 "defmodule" "$MODULE_FILE" \
    | sed 's/defmodule //' | sed 's/ do$//' | tr -d '\r') \
  || [ -z "$MODULE_NAME" ]; then
  echo "Error: Could not extract module name from $MODULE_FILE"
  exit 1
fi

# Convert lib path to test path
TEST_FILE=$(echo "$MODULE_FILE" | sed 's|/lib/|/test/|' | sed 's|\.ex$|_test.exs|')

# Check if test already exists
if [ -f "$TEST_FILE" ]; then
  echo "Test already exists: $TEST_FILE"
  exit 0
fi

# Create test directory if needed
TEST_DIR=$(dirname "$TEST_FILE")
mkdir -p "$TEST_DIR"

# Detect if module uses GenServer, Agent, Supervisor, etc.
IS_GENSERVER=$(grep -c "use GenServer" "$MODULE_FILE" || true)
IS_SUPERVISOR=$(grep -c "use Supervisor" "$MODULE_FILE" || true)
IS_SCHEMA=$(grep -c "use Ecto.Schema" "$MODULE_FILE" || true)

# Extract public functions (simplified - looks for 'def ' lines).
# A module with no `def` line (only macros or structs) made grep exit 1, which
# under pipefail aborted the script before any skeleton was written (#2109).
PUBLIC_FUNCTIONS=$({ grep -E "^\s*def " "$MODULE_FILE" || true; } | { grep -v "defp " || true; } \
  | sed 's/def //' | sed 's/(.*$//' | tr '\n' ' ')

# Generate test skeleton
cat > "$TEST_FILE" << EOF
defmodule ${MODULE_NAME}Test do
  use ExUnit.Case, async: $([ "$IS_GENSERVER" -eq 1 ] && echo "false" || echo "true")

  alias $MODULE_NAME

EOF

# Add setup block if GenServer or Supervisor
if [ "$IS_GENSERVER" -eq 1 ] || [ "$IS_SUPERVISOR" -eq 1 ]; then
  cat >> "$TEST_FILE" << EOF
  setup do
    # Start the $MODULE_NAME under test supervisor
    start_supervised!($MODULE_NAME)
    :ok
  end

EOF
fi

# Add describe blocks based on module type
if [ "$IS_SCHEMA" -eq 1 ]; then
  cat >> "$TEST_FILE" << EOF
  describe "schema" do
    test "has required fields" do
      # TODO: Test schema fields
      assert true
    end

    test "validates required fields" do
      # TODO: Test validations
      assert true
    end
  end

  describe "changesets" do
    test "changeset/2 with valid attributes" do
      # TODO: Test valid changeset
      assert true
    end

    test "changeset/2 with invalid attributes" do
      # TODO: Test invalid changeset
      assert true
    end
  end
EOF
elif [ "$IS_GENSERVER" -eq 1 ]; then
  cat >> "$TEST_FILE" << EOF
  describe "GenServer lifecycle" do
    test "starts successfully" do
      assert Process.whereis($MODULE_NAME) != nil
    end

    test "handles state correctly" do
      # TODO: Test state management
      assert true
    end
  end

  describe "public API" do
    # TODO: Add tests for public functions
EOF
  for func in $PUBLIC_FUNCTIONS; do
    if [ "$func" != "start_link" ] && [ "$func" != "init" ]; then
      echo "    test \"$func/N works correctly\" do" >> "$TEST_FILE"
      echo "      # TODO: Implement test for $func" >> "$TEST_FILE"
      echo "      assert true" >> "$TEST_FILE"
      echo "    end" >> "$TEST_FILE"
      echo "" >> "$TEST_FILE"
    fi
  done
  echo "  end" >> "$TEST_FILE"
else
  cat >> "$TEST_FILE" << EOF
  describe "public functions" do
EOF
  for func in $PUBLIC_FUNCTIONS; do
    echo "    test \"$func/N works correctly\" do" >> "$TEST_FILE"
    echo "      # TODO: Implement test for $func" >> "$TEST_FILE"
    echo "      assert true" >> "$TEST_FILE"
    echo "    end" >> "$TEST_FILE"
    echo "" >> "$TEST_FILE"
  done
  echo "  end" >> "$TEST_FILE"
fi

# Add error handling tests
cat >> "$TEST_FILE" << EOF

  describe "error handling" do
    test "handles invalid input gracefully" do
      # TODO: Test error cases
      assert true
    end
  end
end
EOF

echo "✅ Created test skeleton: $TEST_FILE"
echo "   Module: $MODULE_NAME"
echo "   Type: $([ "$IS_SCHEMA" -eq 1 ] && echo "Schema" || ([ "$IS_GENSERVER" -eq 1 ] && echo "GenServer" || echo "Module"))"
echo "   Functions found: $PUBLIC_FUNCTIONS"
