#!/bin/bash
# ============================================================================
# ONTOLOGY LOADER - 3NL + AIAD + GitLab Integration
# ============================================================================
# Version: 1.0.0
# Created: 2025-12-28
# Authority: ARCHER SUPREME
# Doctrine: NO MERCY, NO DOUBTS
#
# Loads and validates ontology files for the Prismatic Platform
# ============================================================================

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AIAD_DIR="$(dirname "$SCRIPT_DIR")"
PROJECT_ROOT="$(dirname "$AIAD_DIR")"

# Ontology paths
ONTOLOGY_DIR="${AIAD_DIR}/ontology"
LOGIC_DIR="${AIAD_DIR}/logic"
PROLOG_RULES_DIR="${PROJECT_ROOT}/apps/prismatic/priv/prolog_rules"
PROLOG_KNOWLEDGE_DIR="${PROJECT_ROOT}/apps/prismatic_logic_prolog/knowledge"

# ============================================================================
# FUNCTIONS
# ============================================================================

print_header() {
    echo ""
    echo -e "${CYAN}============================================================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}============================================================================${NC}"
    echo ""
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

# ============================================================================
# CHECK DEPENDENCIES
# ============================================================================

check_dependencies() {
    print_header "CHECKING DEPENDENCIES"

    local missing=0

    # Check for rapper (Raptor RDF Syntax Library)
    if command -v rapper &> /dev/null; then
        print_success "rapper (Raptor) is installed: $(rapper --version 2>&1 | head -1)"
    else
        print_warning "rapper (Raptor) not found - TTL validation will be skipped"
        print_info "Install with: brew install raptor"
    fi

    # Check for SWI-Prolog
    if command -v swipl &> /dev/null; then
        print_success "SWI-Prolog is installed: $(swipl --version)"
    else
        print_warning "SWI-Prolog not found - Prolog validation will be skipped"
        print_info "Install with: brew install swi-prolog"
    fi

    # Check for mix (Elixir)
    if command -v mix &> /dev/null; then
        print_success "Elixir/Mix is installed: $(elixir --version | head -1)"
    else
        print_error "Elixir/Mix not found - this is required"
        missing=1
    fi

    return $missing
}

# ============================================================================
# VALIDATE TTL FILES
# ============================================================================

validate_ttl_files() {
    print_header "VALIDATING TURTLE (TTL) ONTOLOGY FILES"

    local ttl_files=(
        "${ONTOLOGY_DIR}/prismatic-core.ttl"
        "${ONTOLOGY_DIR}/3nl-integration.ttl"
    )

    for file in "${ttl_files[@]}"; do
        if [[ -f "$file" ]]; then
            if command -v rapper &> /dev/null; then
                if rapper -i turtle -c "$file" 2>/dev/null; then
                    print_success "$(basename "$file") - Valid Turtle syntax"
                else
                    print_error "$(basename "$file") - Invalid Turtle syntax"
                    rapper -i turtle -c "$file" 2>&1 | head -5
                fi
            else
                print_info "$(basename "$file") - Exists (validation skipped)"
            fi
        else
            print_warning "$(basename "$file") - File not found"
        fi
    done
}

# ============================================================================
# VALIDATE PROLOG FILES
# ============================================================================

validate_prolog_files() {
    print_header "VALIDATING PROLOG KNOWLEDGE BASES"

    local prolog_files=(
        "${LOGIC_DIR}/integration-rules.pl"
        "${PROLOG_KNOWLEDGE_DIR}/formal_reasoning_specialist.pl"
        "${PROLOG_RULES_DIR}/osint_validation.pl"
    )

    for file in "${prolog_files[@]}"; do
        if [[ -f "$file" ]]; then
            if command -v swipl &> /dev/null; then
                # Try to compile the file
                if swipl -g "halt" -s "$file" 2>/dev/null; then
                    print_success "$(basename "$file") - Valid Prolog syntax"
                else
                    print_error "$(basename "$file") - Prolog compilation error"
                    swipl -g "halt" -s "$file" 2>&1 | head -5
                fi
            else
                print_info "$(basename "$file") - Exists (validation skipped)"
            fi
        else
            print_warning "$(basename "$file") - File not found"
        fi
    done
}

# ============================================================================
# LOAD INTO KUZUDB
# ============================================================================

load_kuzudb_ontology() {
    print_header "LOADING KUZUDB GRAPH ONTOLOGY"

    local cypher_file="${ONTOLOGY_DIR}/garden-ontology.cypher"

    if [[ -f "$cypher_file" ]]; then
        print_info "Found: $(basename "$cypher_file")"

        # Check if KuzuDB is available via mix
        if mix run -e "IO.puts(Code.ensure_loaded?(KuzuEx))" 2>/dev/null | grep -q "true"; then
            print_success "KuzuDB adapter available"
            print_info "Load with: mix run -e 'Prismatic.Storage.Kuzudb.load_cypher(\"$cypher_file\")'"
        else
            print_warning "KuzuDB adapter not available - skipping load"
        fi
    else
        print_warning "KuzuDB ontology file not found"
    fi
}

# ============================================================================
# GENERATE STATS
# ============================================================================

generate_stats() {
    print_header "ONTOLOGY STATISTICS"

    echo ""
    echo -e "${CYAN}TTL Ontology Files:${NC}"
    find "${ONTOLOGY_DIR}" -name "*.ttl" -exec wc -l {} \; 2>/dev/null || echo "  No TTL files found"

    echo ""
    echo -e "${CYAN}Cypher Ontology Files:${NC}"
    find "${ONTOLOGY_DIR}" -name "*.cypher" -exec wc -l {} \; 2>/dev/null || echo "  No Cypher files found"

    echo ""
    echo -e "${CYAN}Prolog Rule Files:${NC}"
    find "${LOGIC_DIR}" -name "*.pl" -exec wc -l {} \; 2>/dev/null || echo "  No Prolog files in logic dir"
    find "${PROLOG_KNOWLEDGE_DIR}" -name "*.pl" -exec wc -l {} \; 2>/dev/null || echo "  No Prolog files in knowledge dir"
    find "${PROLOG_RULES_DIR}" -name "*.pl" -exec wc -l {} \; 2>/dev/null || echo "  No Prolog files in rules dir"

    echo ""
    echo -e "${CYAN}Knowledge Chunks:${NC}"
    find "${AIAD_DIR}/knowledge-chunks" -name "*.yaml" -exec wc -l {} \; 2>/dev/null | tail -1 || echo "  No chunks found"

    echo ""
    echo -e "${CYAN}Knowledge Bases:${NC}"
    find "${AIAD_DIR}/knowledge" -name "*.kb.md" 2>/dev/null | wc -l | xargs echo "  Total KB files:"
}

# ============================================================================
# TEST INTEGRATION
# ============================================================================

test_integration() {
    print_header "TESTING ONTOLOGY INTEGRATION"

    cd "${PROJECT_ROOT}"

    # Run integration tests
    print_info "Running 3NL + AIAD + GitLab integration tests..."

    if mix test apps/prismatic/test/integration/full_circle_3nl_aiad_gitlab_integration_test.exs --trace 2>&1 | tail -20; then
        print_success "Integration tests completed"
    else
        print_warning "Some integration tests may have failed"
    fi
}

# ============================================================================
# MAIN
# ============================================================================

main() {
    print_header "PRISMATIC ONTOLOGY LOADER"
    echo "Authority: ARCHER SUPREME"
    echo "Doctrine: NO MERCY, NO DOUBTS"
    echo ""

    local command="${1:-all}"

    case "$command" in
        validate|check)
            check_dependencies || true
            validate_ttl_files
            validate_prolog_files
            ;;
        load)
            check_dependencies || true
            load_kuzudb_ontology
            ;;
        stats)
            generate_stats
            ;;
        test)
            test_integration
            ;;
        all|"")
            check_dependencies || true
            validate_ttl_files
            validate_prolog_files
            load_kuzudb_ontology
            generate_stats
            ;;
        help|--help|-h)
            echo "Usage: $0 [command]"
            echo ""
            echo "Commands:"
            echo "  validate  - Validate TTL and Prolog files"
            echo "  load      - Load ontology into KuzuDB"
            echo "  stats     - Show ontology statistics"
            echo "  test      - Run integration tests"
            echo "  all       - Run all commands (default)"
            echo "  help      - Show this help"
            ;;
        *)
            print_error "Unknown command: $command"
            echo "Run '$0 help' for usage"
            exit 1
            ;;
    esac

    echo ""
    print_success "Ontology loader completed"
}

main "$@"
