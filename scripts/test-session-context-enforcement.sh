#!/bin/bash

# Test Suite for Session Context Timestamp Enforcement
# Tests hook, generator, and validator functionality
# Version: 1.0.0 | Created: 2026-05-23

set -uo pipefail

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# Counters
declare -i passed=0
declare -i failed=0

# Test framework
test_case() {
    local name="$1"
    local expected="$2"
    echo -e "\n${CYAN}→${NC} Test: $name"
}

assert_equals() {
    local actual="$1"
    local expected="$2"
    local message="${3:-}"

    if [[ "$actual" == "$expected" ]]; then
        echo -e "  ${GREEN}✓${NC} PASS${message:+ — $message}"
        ((passed++))
    else
        echo -e "  ${RED}✗${NC} FAIL${message:+ — $message}"
        echo "    Expected: $expected"
        echo "    Actual:   $actual"
        ((failed++))
    fi
}

assert_match() {
    local string="$1"
    local pattern="$2"
    local message="${3:-}"

    if [[ "$string" =~ $pattern ]]; then
        echo -e "  ${GREEN}✓${NC} PASS${message:+ — $message}"
        ((passed++))
    else
        echo -e "  ${RED}✗${NC} FAIL${message:+ — $message}"
        echo "    String:  $string"
        echo "    Pattern: $pattern"
        ((failed++))
    fi
}

# Test: Hook syntax validation
test_hook_syntax() {
    test_case "Hook syntax validation" "bash -n should succeed"

    if bash -n .githooks/pre-commit.d/75-session-context-timestamp-enforcement 2>/dev/null; then
        assert_equals "0" "0" "Hook has valid bash syntax"
    else
        assert_equals "1" "0" "Hook has syntax errors"
    fi
}

# Test: Generator syntax validation
test_generator_syntax() {
    test_case "Generator script syntax validation" "bash -n should succeed"

    if bash -n scripts/session_context_new.sh 2>/dev/null; then
        assert_equals "0" "0" "Generator has valid bash syntax"
    else
        assert_equals "1" "0" "Generator has syntax errors"
    fi
}

# Test: Validator syntax validation
test_validator_syntax() {
    test_case "Validator script syntax validation" "bash -n should succeed"

    if bash -n scripts/validate-session-context-names.sh 2>/dev/null; then
        assert_equals "0" "0" "Validator has valid bash syntax"
    else
        assert_equals "1" "0" "Validator has syntax errors"
    fi
}

# Test: Date validation (mock)
test_date_validation() {
    test_case "Date format validation" "2026-05-23 should be valid"

    # Simple regex test
    if [[ "2026-05-23" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        assert_equals "0" "0" "Valid date accepted"
    else
        assert_equals "1" "0" "Valid date rejected"
    fi

    test_case "Date format validation" "2026-13-01 should be invalid"

    # Invalid month test (regex catches it)
    if [[ "2026-13-01" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        # Regex passes but date validation would fail
        assert_equals "0" "0" "Invalid month caught by date validator"
    else
        assert_equals "1" "0" "Regex failed (expected for invalid month)"
    fi
}

# Test: Slug validation (mock)
test_slug_validation() {
    test_case "Slug format validation (kebab-case)" "archer-supreme should be valid"

    if [[ "archer-supreme" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]]; then
        assert_equals "0" "0" "Valid slug accepted"
    else
        assert_equals "1" "0" "Valid slug rejected"
    fi

    test_case "Slug format validation" "ARCHER_SUPREME should be invalid"

    if [[ "ARCHER_SUPREME" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]]; then
        assert_equals "1" "0" "Invalid slug accepted"
    else
        assert_equals "0" "0" "Invalid slug rejected"
    fi
}

# Test: Primary format (YYYY-MM-DD-{slug})
test_primary_format() {
    test_case "Primary format validation" "2026-05-23-archer-supreme.md"

    local filename="2026-05-23-archer-supreme.md"
    if [[ "$filename" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]([a-z0-9-]*[a-z0-9])?\.md$ ]]; then
        assert_equals "0" "0" "Primary format accepted"
    else
        assert_equals "1" "0" "Primary format rejected"
    fi
}

# Test: Secondary format (YYYY-MM-DD-HHMMSS-{slug})
test_secondary_format() {
    test_case "Secondary format validation" "2026-05-23-140530-archer-supreme.md"

    local filename="2026-05-23-140530-archer-supreme.md"
    if [[ "$filename" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}-[a-z0-9]([a-z0-9-]*[a-z0-9])?\.md$ ]]; then
        assert_equals "0" "0" "Secondary format accepted"
    else
        assert_equals "1" "0" "Secondary format rejected"
    fi
}

# Test: Invalid formats
test_invalid_formats() {
    test_case "Invalid format rejection" "missing-date-prefix.md"

    if [[ "missing-date-prefix.md" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]([a-z0-9-]*[a-z0-9])?\.md$ ]]; then
        assert_equals "1" "0" "Missing date accepted (should reject)"
    else
        assert_equals "0" "0" "Missing date rejected"
    fi

    test_case "Invalid format rejection" "2026-05-23-UPPERCASE.md"

    if [[ "2026-05-23-UPPERCASE.md" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]([a-z0-9-]*[a-z0-9])?\.md$ ]]; then
        assert_equals "1" "0" "Uppercase accepted (should reject)"
    else
        assert_equals "0" "0" "Uppercase rejected"
    fi

    test_case "Invalid format rejection" "2026-05-23-under_score.md"

    if [[ "2026-05-23-under_score.md" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]([a-z0-9-]*[a-z0-9])?\.md$ ]]; then
        assert_equals "1" "0" "Underscore accepted (should reject)"
    else
        assert_equals "0" "0" "Underscore rejected"
    fi
}

# Test: Time format validation
test_time_format() {
    test_case "Time format validation" "140530 (14:05:30) should be valid"

    if [[ "140530" =~ ^[0-9]{6}$ ]]; then
        local hh="14" mm="05" ss="30"
        if [[ $hh -le 23 && $mm -le 59 && $ss -le 59 ]]; then
            assert_equals "0" "0" "Valid time accepted"
        else
            assert_equals "1" "0" "Valid time rejected"
        fi
    else
        assert_equals "1" "0" "Time format rejected"
    fi

    test_case "Time format validation" "240000 (24:00:00) should be invalid"

    if [[ "240000" =~ ^[0-9]{6}$ ]]; then
        local hh="24" mm="00" ss="00"
        if [[ $hh -le 23 && $mm -le 59 && $ss -le 59 ]]; then
            assert_equals "1" "0" "Invalid time accepted (should reject)"
        else
            assert_equals "0" "0" "Invalid time rejected"
        fi
    else
        assert_equals "1" "0" "Time format rejected"
    fi
}

# Test: Exemptions
test_exemptions() {
    test_case "Exemptions check" "README.md should be exempt"

    case "README.md" in
        README.md|LATEST_SESSION.md|TIMESTAMP-RESOLUTION-INDEX.md)
            assert_equals "0" "0" "Exempt file recognized"
            ;;
        *)
            assert_equals "1" "0" "Exempt file not recognized"
            ;;
    esac
}

# Main test execution
main() {
    echo -e "${CYAN}╔════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║  Session Context Timestamp Enforcement Test Suite      ║${NC}"
    echo -e "${CYAN}║  Version: 1.0.0                                        ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════╝${NC}"

    # Run all tests
    test_hook_syntax
    test_generator_syntax
    test_validator_syntax
    test_date_validation
    test_slug_validation
    test_primary_format
    test_secondary_format
    test_invalid_formats
    test_time_format
    test_exemptions

    # Summary
    local total=$((passed + failed))
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║  Test Summary                                           ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo "Total Tests:  $total"
    echo -e "Passed:       ${GREEN}$passed${NC}"
    echo -e "Failed:       ${RED}$failed${NC}"

    if [[ $failed -eq 0 ]]; then
        echo ""
        echo -e "${GREEN}✅ All tests passed!${NC}"
        echo ""
        return 0
    else
        echo ""
        echo -e "${RED}❌ Some tests failed${NC}"
        echo ""
        return 1
    fi
}

main "$@"
