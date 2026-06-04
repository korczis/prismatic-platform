#!/bin/bash
set -euo pipefail

# OSINT Adapter Migration Script
# Adds register_tool configurations to OSINT adapters
# Usage: ./scripts/migrate-osint-adapters.sh [category]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "🚀 OSINT Adapter Migration Script"
echo "=================================="

# Function to migrate a single Czech adapter
migrate_czech_adapter() {
    local adapter_file="$1"
    local adapter_name="$(basename "$adapter_file" .ex)"

    echo "📝 Processing: $adapter_name"

    # Skip if already migrated
    if grep -q "use PrismaticOsintCore.Tool" "$adapter_file"; then
        echo "   ✅ Already migrated"
        return 0
    fi

    # Skip MLIntelligence (internal routing, no Source behaviour)
    if [[ "$adapter_name" == "ml_intelligence" ]]; then
        echo "   ⏭️  Skipped (internal routing engine)"
        return 0
    fi

    # Extract module name and description
    local module_line="$(grep -n "defmodule.*\.Czech\." "$adapter_file" | head -1)"
    if [[ -z "$module_line" ]]; then
        echo "   ❌ No Czech module found"
        return 1
    fi

    local module_name="$(echo "$module_line" | grep -o '\.[A-Z][A-Za-z]*$' | cut -c2-)"

    # Create slug from module name
    local slug="czech-$(echo "$module_name" | sed 's/\([A-Z]\)/-\1/g' | tr '[:upper:]' '[:lower:]' | sed 's/^-//')"

    # Extract first paragraph of @moduledoc for description
    local description="$(awk '/^  @moduledoc """/,/^  """/ {if (NR > 1 && !/^  """/ && !/^  @moduledoc/ && !/^  $/ && !/^  ##/) {gsub(/^  /, ""); if (desc == "") desc = $0; else if (length(desc) < 100) desc = desc " " $0}} END {print desc}' "$adapter_file")"

    # Fallback description if extraction failed
    if [[ -z "$description" || "$description" == "null" ]]; then
        description="Czech government registry and intelligence source"
    fi

    # Generate register_tool configuration
    local register_config="  # Self-registration for UI + API exposure
  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: \"$slug\",
    name: \"Czech $module_name\",
    description: \"$description\",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: \"Search Query\",
        placeholder: \"Company name or identifier\",
        required: true
      },
      %{
        name: :limit,
        type: :text,
        label: \"Result Limit\",
        placeholder: \"20\",
        required: false
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: [\"czech\", \"government\", \"registry\"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source"

    # Find the @behaviour line and replace it
    local behaviour_line_num="$(grep -n "@behaviour PrismaticOsintCore.Behaviours.Source" "$adapter_file" | cut -d: -f1)"

    if [[ -n "$behaviour_line_num" ]]; then
        # Create backup
        cp "$adapter_file" "$adapter_file.backup"

        # Replace the @behaviour line with register_tool config + @behaviour
        sed -i.tmp "${behaviour_line_num}s|.*|$register_config|" "$adapter_file"
        rm "$adapter_file.tmp"

        echo "   ✅ Migrated successfully"
    else
        echo "   ❌ No @behaviour line found"
        return 1
    fi
}

# Main migration function
case "${1:-all}" in
    "czech")
        echo "🇨🇿 Migrating Czech adapters..."
        find "$PROJECT_ROOT/apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech" -name "*.ex" 2>/dev/null | while read -r file; do
            migrate_czech_adapter "$file"
        done
        ;;
    "test")
        echo "🧪 Testing migration on 3 Czech adapters..."
        find "$PROJECT_ROOT/apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech" -name "*.ex" 2>/dev/null | head -3 | while read -r file; do
            migrate_czech_adapter "$file"
        done
        ;;
    "count")
        echo "📊 Counting adapters..."
        total=$(find "$PROJECT_ROOT"/apps/prismatic_osint_* -name "*.ex" -path "*/adapters/*" 2>/dev/null | wc -l)
        # shellcheck disable=SC2038
        migrated=$(find "$PROJECT_ROOT"/apps/prismatic_osint_* -name "*.ex" -path "*/adapters/*" 2>/dev/null | xargs grep -l "use PrismaticOsintCore.Tool" 2>/dev/null | wc -l)
        remaining=$((total - migrated))
        echo "   Total adapters: $total"
        echo "   Migrated: $migrated"
        echo "   Remaining: $remaining"
        echo "   Progress: $(echo "scale=1; $migrated * 100 / $total" | bc -l)%"
        ;;
    "verify")
        echo "🔍 Verifying migrations..."
        cd "$PROJECT_ROOT"
        if mix compile 2>&1 | grep -E "(warning|error)"; then
            echo "   ❌ Compilation issues found"
        else
            echo "   ✅ All adapters compile successfully"
        fi
        ;;
    *)
        echo "Usage: $0 [czech|test|count|verify]"
        echo ""
        echo "Commands:"
        echo "  czech   - Migrate all Czech adapters"
        echo "  test    - Test migration on 3 adapters"
        echo "  count   - Count total vs migrated adapters"
        echo "  verify  - Compile and verify migrations"
        exit 1
        ;;
esac

echo ""
echo "🎉 Migration completed!"