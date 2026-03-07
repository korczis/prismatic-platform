#!/usr/bin/env bash
set -euo pipefail
# Production Database Query Aliases

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROD_QUERY="$SCRIPT_DIR/prod-query.sh"

# Main commands
alias pvet="$PROD_QUERY vet"
alias prod-console="$PROD_QUERY console"
alias prod="$PROD_QUERY"

echo "✅ Production aliases loaded!"
echo "  pvet <ID>       - Quick VET lookup"
echo "  prod-console    - Open production console"
echo ""
echo "Example: pvet VET-20251207-915696"
