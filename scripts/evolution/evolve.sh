#!/usr/bin/env bash
set -euo pipefail
# Evolution Command Script - AIAD Ecosystem Evolution
# Version: 1.0.0 - Revolutionary Living Evolution System
# Authority: SUPREME | Classification: EVOLUTIONARY

set -Eeuo pipefail

# Evolution Configuration
EVOLUTION_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM_ROOT="$(cd "${EVOLUTION_ROOT}/../.." && pwd)"
EVOLUTION_SESSION_ID="evolution_$(date +%Y_%m_%d_%H_%M_%S)"
EVOLUTION_LOG="${PLATFORM_ROOT}/.claude/evolution-logs/${EVOLUTION_SESSION_ID}.log"

# Ensure log directory exists
mkdir -p "$(dirname "$EVOLUTION_LOG")"

# Logging function
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$EVOLUTION_LOG"
}

# Evolution phase execution
execute_phase() {
    local phase="$1"
    local scope="${2:-all}"
    local intensity="${3:-moderate}"

    log "🚀 Executing Evolution Phase: $phase (scope: $scope, intensity: $intensity)"

    case "$phase" in
        "plan")
            cd "$PLATFORM_ROOT"
            mix evolve.plan --scope "$scope" --session-id "$EVOLUTION_SESSION_ID"
            ;;
        "validate")
            cd "$PLATFORM_ROOT"
            mix evolve.validate --scope "$scope" --session-id "$EVOLUTION_SESSION_ID"
            ;;
        "apply")
            cd "$PLATFORM_ROOT"
            mix evolve.apply --scope "$scope" --session-id "$EVOLUTION_SESSION_ID" --staged
            ;;
        "verify")
            cd "$PLATFORM_ROOT"
            mix evolve.verify --scope "$scope" --session-id "$EVOLUTION_SESSION_ID" --kpi
            ;;
        "report")
            cd "$PLATFORM_ROOT"
            mix evolve.report --scope "$scope" --session-id "$EVOLUTION_SESSION_ID" --evidence
            ;;
        "full")
            execute_phase "plan" "$scope" "$intensity"
            execute_phase "validate" "$scope" "$intensity"
            execute_phase "apply" "$scope" "$intensity"
            execute_phase "verify" "$scope" "$intensity"
            execute_phase "report" "$scope" "$intensity"
            ;;
        *)
            log "❌ Unknown evolution phase: $phase"
            exit 1
            ;;
    esac
}

# Mycelial propagation
propagate_pattern() {
    local pattern="$1"
    local source_domain="$2"
    local target_domains="$3"

    log "🍄 Mycelial Propagation: $pattern from $source_domain to $target_domains"
    cd "$PLATFORM_ROOT"
    mix evolve.propagate --pattern "$pattern" --source "$source_domain" --targets "$target_domains"
}

# Genetic operations
genetic_operation() {
    local operation="$1"
    shift

    log "🧬 Genetic Operation: $operation"
    cd "$PLATFORM_ROOT"
    mix evolve.genetic --operation "$operation" "$@"
}

# Main command routing
main() {
    case "${1:-help}" in
        "plan"|"validate"|"apply"|"verify"|"report"|"full")
            execute_phase "$@"
            ;;
        "propagate")
            shift
            propagate_pattern "$@"
            ;;
        "genetic")
            shift
            genetic_operation "$@"
            ;;
        "health")
            log "🏥 Evolution System Health Check"
            cd "$PLATFORM_ROOT"
            mix evolve.health --ecosystem
            ;;
        "recursive")
            local iterations="${2:-2}"
            log "🔄 Recursive Evolution ($iterations iterations)"
            for i in $(seq 1 "$iterations"); do
                log "🔄 Recursive Iteration $i/$iterations"
                execute_phase "full" "all" "moderate"
                sleep 10  # Brief pause between iterations
            done
            ;;
        "help"|*)
            cat << 'EOF'
🚀 Evolution Command - AIAD Ecosystem Evolution System

USAGE:
    ./evolve.sh <command> [options]

COMMANDS:
    plan [scope] [intensity]     - Ecosystem analysis and planning
    validate [scope]             - Sandbox validation with quality gates
    apply [scope]                - Staged evolution deployment
    verify [scope]               - Post-evolution KPI verification
    report [scope]               - Evidence documentation
    full [scope] [intensity]     - Complete evolution cycle

    propagate <pattern> <source> <targets> - Mycelial propagation
    genetic <operation> [args]   - Genetic operations
    health                       - System health check
    recursive [iterations]       - Recursive evolution (default: 2)

SCOPE OPTIONS:
    all, commands, agents, workflows, mcp, docs, ui, tests
    osint, nabla, catch, societies, mycelial, genetic, emergence

INTENSITY LEVELS:
    conservative, moderate, aggressive

EXAMPLES:
    ./evolve.sh full all moderate
    ./evolve.sh propagate enhanced_coordination societies osint,nabla,catch
    ./evolve.sh genetic mutation intelligence-coordinator --fitness 95
    ./evolve.sh recursive 3

Authority: SUPREME | Domain: AIAD Ecosystem Evolution
EOF
            ;;
    esac
}

main "$@"