#!/bin/bash
# =============================================================================
# OpenAPI Validation Script
# =============================================================================
# Validates OpenAPI spec before deployment to prevent Swagger UI errors.
#
# Created after session learning: Module names instead of $ref caused
# Swagger UI "Could not render responses_Responses" errors.
#
# Usage:
#   ./scripts/validate_openapi.sh           # Validate generated spec
#   ./scripts/validate_openapi.sh --strict  # Fail on any warning
#   ./scripts/validate_openapi.sh --fix     # Show fix suggestions
#
# Run this BEFORE every deploy!
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OPENAPI_FILE="$PROJECT_DIR/priv/static/openapi.json"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

STRICT_MODE=false
SHOW_FIX=false

for arg in "$@"; do
  case $arg in
    --strict)
      STRICT_MODE=true
      ;;
    --fix)
      SHOW_FIX=true
      ;;
  esac
done

echo "=============================================="
echo "  OpenAPI Spec Validation"
echo "=============================================="
echo ""

# Check if openapi.json exists
if [ ! -f "$OPENAPI_FILE" ]; then
  echo -e "${YELLOW}OpenAPI spec not found at $OPENAPI_FILE${NC}"
  echo "Generating OpenAPI spec..."
  cd "$PROJECT_DIR"
  MIX_ENV=prod mix sparkline.openapi.generate
fi

echo "Validating: $OPENAPI_FILE"
echo ""

# Validation using Python (available on most systems)
VALIDATION_RESULT=$(python3 << 'PYTHON_SCRIPT'
import json
import sys
import re

def find_invalid_refs(obj, path="root"):
    """Find module name references that should be $ref"""
    issues = []

    if isinstance(obj, dict):
        for key, value in obj.items():
            new_path = f"{path}.{key}"

            # Check for Elixir module names as values
            if isinstance(value, str) and value.startswith("Elixir."):
                issues.append({
                    "path": new_path,
                    "value": value,
                    "type": "module_name_as_value"
                })
            elif key not in ["$ref", "title", "description", "example", "enum"]:
                issues.extend(find_invalid_refs(value, new_path))

    elif isinstance(obj, list):
        for i, item in enumerate(obj):
            issues.extend(find_invalid_refs(item, f"{path}[{i}]"))

    return issues

def check_refs_exist(spec):
    """Check all $ref point to existing schemas"""
    schemas = spec.get("components", {}).get("schemas", {})
    schema_names = set(schemas.keys())
    missing = []

    def collect_refs(obj, path="root"):
        refs = []
        if isinstance(obj, dict):
            if "$ref" in obj:
                ref = obj["$ref"]
                match = re.search(r"#/components/schemas/(.+)$", ref)
                if match:
                    refs.append({"path": path, "ref": ref, "schema": match.group(1)})
            for k, v in obj.items():
                refs.extend(collect_refs(v, f"{path}.{k}"))
        elif isinstance(obj, list):
            for i, item in enumerate(obj):
                refs.extend(collect_refs(item, f"{path}[{i}]"))
        return refs

    all_refs = collect_refs(spec)
    for ref_info in all_refs:
        if ref_info["schema"] not in schema_names:
            missing.append(ref_info)

    return missing

def validate_spec(filepath):
    with open(filepath, 'r') as f:
        spec = json.load(f)

    errors = []
    warnings = []

    # Check for invalid module references
    invalid_refs = find_invalid_refs(spec)
    for issue in invalid_refs:
        errors.append({
            "type": "INVALID_REF",
            "message": f"Module name instead of $ref at {issue['path']}: {issue['value']}",
            "fix": f"Replace with: %OpenApiSpex.Reference{{\"$ref\": \"#/components/schemas/ModuleName\"}}"
        })

    # Check for missing schema references
    missing_refs = check_refs_exist(spec)
    for ref_info in missing_refs:
        errors.append({
            "type": "MISSING_SCHEMA",
            "message": f"Reference to non-existent schema at {ref_info['path']}: {ref_info['ref']}",
            "fix": f"Add {ref_info['schema']} to components/schemas or fix the reference"
        })

    # Count schemas
    schemas = spec.get("components", {}).get("schemas", {})
    paths = spec.get("paths", {})

    return {
        "errors": errors,
        "warnings": warnings,
        "stats": {
            "schemas": len(schemas),
            "paths": len(paths)
        }
    }

try:
    result = validate_spec(sys.argv[1] if len(sys.argv) > 1 else "priv/static/openapi.json")
    print(json.dumps(result))
except Exception as e:
    print(json.dumps({"errors": [{"type": "PARSE_ERROR", "message": str(e)}], "warnings": [], "stats": {}}))
PYTHON_SCRIPT
)

# Parse results
ERRORS=$(echo "$VALIDATION_RESULT" | python3 -c "import json,sys; r=json.load(sys.stdin); print(len(r.get('errors', [])))")
WARNINGS=$(echo "$VALIDATION_RESULT" | python3 -c "import json,sys; r=json.load(sys.stdin); print(len(r.get('warnings', [])))")
SCHEMAS=$(echo "$VALIDATION_RESULT" | python3 -c "import json,sys; r=json.load(sys.stdin); print(r.get('stats', {}).get('schemas', 0))")
PATHS=$(echo "$VALIDATION_RESULT" | python3 -c "import json,sys; r=json.load(sys.stdin); print(r.get('stats', {}).get('paths', 0))")

echo "Stats: $SCHEMAS schemas, $PATHS paths"
echo ""

if [ "$ERRORS" -gt 0 ]; then
  echo -e "${RED}ERRORS: $ERRORS${NC}"
  echo ""
  echo "$VALIDATION_RESULT" | python3 -c "
import json, sys
r = json.load(sys.stdin)
for e in r.get('errors', []):
    print(f\"  [{e['type']}] {e['message']}\")
    if '$SHOW_FIX' == 'true' and 'fix' in e:
        print(f\"    FIX: {e['fix']}\")
    print()
"
  echo ""
  echo -e "${RED}VALIDATION FAILED${NC}"
  echo "Fix errors before deploying!"
  exit 1
fi

if [ "$WARNINGS" -gt 0 ]; then
  echo -e "${YELLOW}WARNINGS: $WARNINGS${NC}"
  echo "$VALIDATION_RESULT" | python3 -c "
import json, sys
r = json.load(sys.stdin)
for w in r.get('warnings', []):
    print(f\"  [WARNING] {w['message']}\")
"

  if [ "$STRICT_MODE" = true ]; then
    echo ""
    echo -e "${RED}VALIDATION FAILED (strict mode)${NC}"
    exit 1
  fi
fi

echo -e "${GREEN}VALIDATION PASSED${NC}"
echo ""
echo "OpenAPI spec is valid and Swagger UI compatible."
exit 0
