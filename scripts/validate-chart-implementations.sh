#!/bin/bash

# Validate Chart.js implementations in glossary terms
# Usage: ./scripts/validate-chart-implementations.sh

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "Validating Chart.js implementations in glossary terms..."

GLOSSARY_DIR="$PROJECT_ROOT/sites/promo/content/glossary"
TARGET_FILES=("mutation-score.md" "entity-graph.md" "performance-testing.md")

validation_passed=true

# Function to check for Chart.js patterns
validate_chart_implementation() {
    local file="$1"
    local file_path="$GLOSSARY_DIR/$file"

    echo "📄 Checking $file..."

    # Check for Alpine.js data component
    if ! grep -q "x-data=" "$file_path"; then
        echo "❌ Missing Alpine.js x-data attribute in $file"
        validation_passed=false
        return
    fi

    # Check for canvas element with correct ID
    if ! grep -q '<canvas id=".*Chart"' "$file_path"; then
        echo "❌ Missing canvas element with Chart ID in $file"
        validation_passed=false
        return
    fi

    # Check for Chart.js initialization
    if ! grep -q "Chart(" "$file_path"; then
        echo "❌ Missing Chart.js initialization in $file"
        validation_passed=false
        return
    fi

    # Check for dark theme compliance
    if ! grep -q "rgba(17, 24, 39" "$file_path"; then
        echo "❌ Missing dark theme colors in $file"
        validation_passed=false
        return
    fi

    # Check for interactive controls
    if ! grep -q "@click=" "$file_path"; then
        echo "❌ Missing interactive controls in $file"
        validation_passed=false
        return
    fi

    echo "✅ $file passed all validations"
}

# Validate each target file
for file in "${TARGET_FILES[@]}"; do
    if [[ ! -f "$GLOSSARY_DIR/$file" ]]; then
        echo "❌ File $file not found"
        validation_passed=false
        continue
    fi

    validate_chart_implementation "$file"
done

# Check for Chart.js CDN in base template
BASE_TEMPLATE="$PROJECT_ROOT/sites/promo/templates/base.html"
if [[ -f "$BASE_TEMPLATE" ]]; then
    echo "📄 Checking Chart.js CDN inclusion..."
    if grep -q "chart\.js" "$BASE_TEMPLATE"; then
        echo "✅ Chart.js CDN found in base template"
    else
        echo "❌ Chart.js CDN missing from base template"
        validation_passed=false
    fi
else
    echo "❌ Base template not found"
    validation_passed=false
fi

# Final result
if [[ "$validation_passed" == true ]]; then
    echo ""
    echo "🎉 All Chart.js implementations passed validation!"
    echo "✅ Interactive visualizations are properly configured"
    echo "✅ Dark theme Flowbite compliance verified"
    echo "✅ Alpine.js integration confirmed"
    exit 0
else
    echo ""
    echo "💥 Validation failed! Please fix the issues above."
    exit 1
fi