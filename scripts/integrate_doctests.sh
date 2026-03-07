#!/bin/bash
set -euo pipefail

# Script to automatically integrate doctests into test files
# Usage: ./scripts/integrate_doctests.sh [app_name]

set -Eeuo pipefail

APP_FILTER="${1:-}"
STATS_SCANNED=0
STATS_WITH_EXAMPLES=0
STATS_TEST_EXISTS=0
STATS_DOCTEST_ADDED=0
STATS_TEST_CREATED=0
STATS_SKIPPED=0
STATS_ERRORS=0

echo "=== DOCTEST INTEGRATION SCRIPT ==="
echo "Filter: ${APP_FILTER:-all apps}"
echo ""

# Function to extract module name from source file
extract_module_name() {
    local file="$1"
    grep -m1 "defmodule " "$file" | sed 's/.*defmodule \([A-Za-z0-9._]*\).*/\1/'
}

# Function to convert source path to test path
source_to_test_path() {
    local source_path="$1"
    echo "$source_path" | sed 's|/lib/|/test/|' | sed 's|\.ex$|_test.exs|'
}

# Function to check if file has doctest examples
has_doctest_examples() {
    local file="$1"
    grep -q "iex>" "$file" 2>/dev/null
}

# Function to check if test file already has doctest declaration
has_doctest_declaration() {
    local test_file="$1"
    local module_name="$2"
    grep -q "doctest $module_name" "$test_file" 2>/dev/null
}

# Function to add doctest to existing test file
add_doctest_to_test() {
    local test_file="$1"
    local module_name="$2"

    # Create a temporary file
    local temp_file=$(mktemp)

    # Try to insert after "use ExUnit.Case" or similar
    if grep -q "use ExUnit.Case\|use ExUnit.DataCase\|use PrismaticWeb.ConnCase" "$test_file"; then
        awk -v module="$module_name" '
        /use ExUnit.Case|use ExUnit.DataCase|use PrismaticWeb.ConnCase/ {
            print $0
            if (!doctest_added) {
                print "  doctest " module
                doctest_added = 1
            }
            next
        }
        { print }
        ' "$test_file" > "$temp_file"

        mv "$temp_file" "$test_file"
        return 0
    else
        # Try to insert after module declaration
        if grep -q "defmodule " "$test_file"; then
            awk -v module="$module_name" '
            /defmodule / {
                print $0
                if (!doctest_added) {
                    print "  doctest " module
                    print ""
                    doctest_added = 1
                }
                next
            }
            { print }
            ' "$test_file" > "$temp_file"

            mv "$temp_file" "$test_file"
            return 0
        else
            rm -f "$temp_file"
            return 1
        fi
    fi
}

# Function to create a new test file with doctest
create_test_file() {
    local test_file="$1"
    local module_name="$2"

    # Extract test module name from path
    local test_module=$(echo "$test_file" | \
        sed 's|.*/test/||' | \
        sed 's|_test\.exs$||' | \
        sed 's|/|.|g' | \
        awk '{for(i=1;i<=NF;i++){sub(/./,toupper(substr($i,1,1)),$i)}}1' FS='.' OFS='.')
    test_module="${test_module}Test"

    # Determine which test case to use
    local use_case="use ExUnit.Case, async: true"
    if [[ "$test_file" == *"prismatic_web"* ]]; then
        use_case="use PrismaticWeb.ConnCase"
    fi

    # Create directory if needed
    mkdir -p "$(dirname "$test_file")"

    # Create test file
    cat > "$test_file" << EOF
defmodule $test_module do
  $use_case
  doctest $module_name

  # Add your tests here
end
EOF
}

# Process a single source file
process_source_file() {
    local source_file="$1"

    ((STATS_SCANNED++))

    # Check if file has doctest examples
    if ! has_doctest_examples "$source_file"; then
        ((STATS_SKIPPED++))
        return 0
    fi

    ((STATS_WITH_EXAMPLES++))

    # Extract module name
    local module_name=$(extract_module_name "$source_file")

    if [ -z "$module_name" ]; then
        echo "⚠️  Could not extract module name from $source_file"
        ((STATS_ERRORS++))
        return 1
    fi

    # Find corresponding test file
    local test_file=$(source_to_test_path "$source_file")

    if [ -f "$test_file" ]; then
        ((STATS_TEST_EXISTS++))

        # Check if doctest already present
        if has_doctest_declaration "$test_file" "$module_name"; then
            # Already has doctest, skip
            return 0
        else
            # Add doctest declaration
            if add_doctest_to_test "$test_file" "$module_name"; then
                echo "✅ Added doctest to $test_file"
                ((STATS_DOCTEST_ADDED++))
            else
                echo "❌ Failed to add doctest to $test_file"
                ((STATS_ERRORS++))
            fi
        fi
    else
        # Create test file with doctest
        if create_test_file "$test_file" "$module_name"; then
            echo "✨ Created test file $test_file"
            ((STATS_TEST_CREATED++))
        else
            echo "❌ Failed to create test file $test_file"
            ((STATS_ERRORS++))
        fi
    fi
}

# Main processing loop
if [ -z "$APP_FILTER" ]; then
    # Process all apps
    while IFS= read -r source_file; do
        process_source_file "$source_file"
    done < <(find apps -name "*.ex" -type f)
else
    # Process specific app
    while IFS= read -r source_file; do
        process_source_file "$source_file"
    done < <(find "apps/$APP_FILTER" -name "*.ex" -type f 2>/dev/null)
fi

# Print summary
echo ""
echo "=== SUMMARY ==="
echo "Scanned: $STATS_SCANNED source files"
echo "With examples: $STATS_WITH_EXAMPLES files"
echo "Existing tests: $STATS_TEST_EXISTS files"
echo "Doctests added: $STATS_DOCTEST_ADDED files"
echo "Tests created: $STATS_TEST_CREATED files"
echo "Skipped: $STATS_SKIPPED files"
echo "Errors: $STATS_ERRORS files"
echo ""
echo "Total modifications: $((STATS_DOCTEST_ADDED + STATS_TEST_CREATED))"
