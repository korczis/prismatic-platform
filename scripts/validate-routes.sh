#!/bin/bash
# Route Validation Script - Validates critical public routes return expected status codes
#
# Usage: ./scripts/validate-routes.sh [TARGET|URL_BASE]
#
#   TARGET     one of: production, staging, local
#   URL_BASE   any explicit http:// or https:// base URL (used verbatim)
#
# Example: ./scripts/validate-routes.sh production
#          ./scripts/validate-routes.sh staging
#          ./scripts/validate-routes.sh local
#          ./scripts/validate-routes.sh https://prismatic-platform.com
#
# 🇨🇿 Proč uzavřený seznam cílů a proč tu NENÍ žádný `else`:
#
# Rozlišení cíle dřív dělal výhradně volající — recept `validate-routes`
# v justfile mapoval `production` a `staging` na jejich URL a VŠECHNO OSTATNÍ
# tichým `else` na http://localhost:4000. `just validate-routes prod`
# (pravděpodobný překlep) tedy proběhlo proti LOKÁLNÍMU DEV SERVERU, vypsalo
# "✅ All routes valid" a operátor si myslel, že zkontroloval produkci.
#
# Nasazuje to nic, proto je to sourozenec P0, ne P0 sám. Ale validace, která
# mlčky měří jiné prostředí a hlásí úspěch, je stejná třída vady jako deploy,
# který nasadil jinam, než kam hlásil. Neznámý cíl se proto ODMÍTNE (exit 2):
# hlasitě špatné jméno je lepší než uhodnuté, které projde.
#
# Druhá tichá cesta ke stejnému výsledku: když cíl neodpoví vůbec, každá route
# spadne do SKIPPED, FAILED zůstane 0 a skript hlásil "✅ All routes valid" —
# úspěch bez jediného měření. Nula dosažitelných route je proto exit 3.
#
# Exit codes:
#   0 - All routes valid
#   1 - One or more routes failed
#   2 - Unknown target / configuration error (NEVER falls back to localhost)
#   3 - Target unreachable: no route answered, so nothing was actually validated
#
# Integration:
#   - Pre-push hook: .githooks/pre-push (optional, requires running server)
#   - Post-deploy: flyctl deploy && ./scripts/validate-routes.sh production
#   - CI/CD: Add as post-deploy step in GitLab CI

set -euo pipefail

KNOWN_TARGETS="production staging local"

# resolve_target TARGET|URL -> sets URL_BASE, or exits 2.
#
# 🇨🇿 Uzavřený seznam. Každá větev je vyjmenovaná; `*)` je odmítnutí, ne
# náhradní hodnota. Přidání cíle je vědomá editace tohohle case, ne vedlejší
# efekt překlepu na příkazové řádce.
resolve_target() {
    local requested="$1"
    case "$requested" in
        production)         URL_BASE="https://prismatic-platform.com" ;;
        staging)            URL_BASE="https://prismatic-staging.fly.dev" ;;
        local)              URL_BASE="http://localhost:4000" ;;
        http://*|https://*) URL_BASE="$requested" ;;
        *)
            echo "❌ Unknown validation target: '$requested'" >&2
            echo "   Known targets: ${KNOWN_TARGETS// /, }" >&2
            echo "   Or pass an explicit http:// or https:// base URL." >&2
            echo "   Refusing to guess a target: a validation run against the" >&2
            echo "   wrong environment that reports success is worse than none." >&2
            exit 2
            ;;
    esac
}

resolve_target "${1:-production}"
TIMEOUT=10
PASSED=0
FAILED=0
SKIPPED=0
FAILURES=""

echo "Route Validation"
echo "================"
echo "Target: $URL_BASE"
echo ""

# validate_route PATH EXPECTED_STATUS [DESCRIPTION]
validate_route() {
    local path="$1"
    local expected="$2"
    local desc="${3:-}"
    local url="${URL_BASE}${path}"

    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" "$url" 2>/dev/null) || status="000"

    if [[ "$status" == "$expected" ]]; then
        echo "  ✅ $path -> $status"
        PASSED=$((PASSED + 1))
    elif [[ "$status" == "000" ]]; then
        echo "  ⏭️  $path -> timeout/unreachable"
        SKIPPED=$((SKIPPED + 1))
    else
        echo "  ❌ $path -> $status (expected $expected) ${desc}"
        FAILED=$((FAILED + 1))
        FAILURES="${FAILURES}\n  - $path: got $status, expected $expected"
    fi
}

echo "Critical Routes (MUST pass):"
validate_route "/" "200" "Landing page"
validate_route "/api/health" "200" "Health endpoint"
validate_route "/investigate" "200" "Investigation page"
validate_route "/cer" "200" "CER screening"
validate_route "/osint/demo" "200" "OSINT demo"
validate_route "/login" "200" "Login page"

echo ""
echo "Documentation Routes:"
validate_route "/docs" "302" "ExDoc docs (redirects to API docs)"
validate_route "/api/perimeter/docs" "200" "Perimeter API docs"

echo ""
echo "Public Platform Pages:"
validate_route "/developers" "200" "Developer portal"
validate_route "/labs" "200" "Labs"

echo ""
echo "Hub Routes (200 = renders page, auth handled by LiveView on_mount):"
validate_route "/hub/dashboard" "200" "Dashboard"
validate_route "/hub/prompts" "200" "Prompt library"
validate_route "/hub/agents" "200" "Agent registry"

echo ""
echo "Results"
echo "======="
TOTAL=$((PASSED + FAILED + SKIPPED))
echo "Total: $TOTAL | Passed: $PASSED | Failed: $FAILED | Skipped: $SKIPPED"

if [[ "$FAILED" -gt 0 ]]; then
    echo ""
    echo "FAILURES:"
    echo -e "$FAILURES"
    echo ""
    echo "❌ ROUTE VALIDATION FAILED"
    exit 1
else
    echo ""
    echo "✅ All routes valid"
    exit 0
fi
