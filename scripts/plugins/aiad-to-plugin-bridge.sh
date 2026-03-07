#!/usr/bin/env bash
set -euo pipefail
#
# AIAD-to-Plugin Bridge Converter
# Converts AIAD agents/commands to Claude Code Plugin format
#
# Usage: ./aiad-to-plugin-bridge.sh [--sync|--convert|--validate]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
AIAD_DIR="$PROJECT_ROOT/.aiad"
PLUGIN_DIR="$PROJECT_ROOT/.claude-plugin"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Convert AIAD command to Plugin command format
convert_command() {
    local src="$1"
    local filename=$(basename "$src")
    local name="${filename%.cmd.md}"
    name="${name%.md}"

    # Extract description from AIAD command-spec
    local description=$(grep -A 10 'command-spec' "$src" | grep 'description:' | head -1 | sed 's/.*description:\s*["'\'']\?\([^"'\'']*\)["'\'']\?.*/\1/' || echo "AIAD command")

    # Create plugin command format
    local dest="$PLUGIN_DIR/commands/${name}.md"

    if [[ ! -f "$dest" ]]; then
        cat > "$dest" << EOF
---
description: ${description}
---

$(cat "$src")
EOF
        log_success "Converted: $name"
    else
        log_warn "Exists: $name (skipped)"
    fi
}

# Convert AIAD agent to Plugin agent format
convert_agent() {
    local src="$1"
    local filename=$(basename "$src")
    local name="${filename%.agent.md}"

    local dest="$PLUGIN_DIR/agents/${name}.md"

    if [[ ! -f "$dest" ]]; then
        # Extract capabilities from agent-spec
        local capabilities=$(grep -A 20 'agent-spec' "$src" | grep -A 5 'roles:' | grep -E '^\s*-' | sed 's/.*-\s*//' | tr '\n' ',' | sed 's/,$//')

        cat > "$dest" << EOF
---
description: AIAD Agent - ${name}
capabilities: [${capabilities:-"general"}]
---

$(cat "$src")
EOF
        log_success "Converted agent: $name"
    else
        log_warn "Agent exists: $name (skipped)"
    fi
}

# Sync all AIAD components to Plugin format
sync_all() {
    log_info "Starting AIAD → Plugin sync..."

    mkdir -p "$PLUGIN_DIR/commands"
    mkdir -p "$PLUGIN_DIR/agents"
    mkdir -p "$PLUGIN_DIR/skills"

    local cmd_count=0
    local agent_count=0

    # Convert commands
    if [[ -d "$AIAD_DIR/commands" ]]; then
        for cmd in "$AIAD_DIR/commands"/*.cmd.md; do
            [[ -f "$cmd" ]] && convert_command "$cmd" && ((cmd_count++)) || true
        done
    fi

    # Also check .claude/commands
    if [[ -d "$PROJECT_ROOT/.claude/commands" ]]; then
        for cmd in "$PROJECT_ROOT/.claude/commands"/*.md; do
            [[ -f "$cmd" ]] && convert_command "$cmd" && ((cmd_count++)) || true
        done
    fi

    # Convert agents
    if [[ -d "$AIAD_DIR/agents" ]]; then
        for agent in "$AIAD_DIR/agents"/*.agent.md; do
            [[ -f "$agent" ]] && convert_agent "$agent" && ((agent_count++)) || true
        done
    fi

    log_info "Sync complete: $cmd_count commands, $agent_count agents"
}

# Validate plugin structure
validate() {
    log_info "Validating plugin structure..."

    local errors=0

    # Check plugin.json
    if [[ -f "$PLUGIN_DIR/plugin.json" ]]; then
        if jq empty "$PLUGIN_DIR/plugin.json" 2>/dev/null; then
            log_success "plugin.json is valid JSON"
        else
            log_error "plugin.json is invalid JSON"
            ((errors++))
        fi
    else
        log_error "plugin.json not found"
        ((errors++))
    fi

    # Check hooks.json
    if [[ -f "$PLUGIN_DIR/hooks/hooks.json" ]]; then
        if jq empty "$PLUGIN_DIR/hooks/hooks.json" 2>/dev/null; then
            log_success "hooks.json is valid JSON"
        else
            log_error "hooks.json is invalid JSON"
            ((errors++))
        fi
    fi

    # Check commands have frontmatter
    for cmd in "$PLUGIN_DIR/commands"/*.md; do
        if [[ -f "$cmd" ]]; then
            if head -1 "$cmd" | grep -q '^---'; then
                log_success "Command $(basename "$cmd") has frontmatter"
            else
                log_warn "Command $(basename "$cmd") missing frontmatter"
            fi
        fi
    done

    # Check skills have SKILL.md
    for skill_dir in "$PLUGIN_DIR/skills"/*/; do
        if [[ -d "$skill_dir" ]]; then
            if [[ -f "${skill_dir}SKILL.md" ]]; then
                log_success "Skill $(basename "$skill_dir") has SKILL.md"
            else
                log_error "Skill $(basename "$skill_dir") missing SKILL.md"
                ((errors++))
            fi
        fi
    done

    if [[ $errors -eq 0 ]]; then
        log_success "Validation passed!"
        return 0
    else
        log_error "Validation failed with $errors errors"
        return 1
    fi
}

# Generate stats
stats() {
    log_info "Plugin Statistics:"
    echo ""
    echo "Commands:  $(find "$PLUGIN_DIR/commands" -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
    echo "Agents:    $(find "$PLUGIN_DIR/agents" -name '*.md' 2>/dev/null | wc -l | tr -d ' ')"
    echo "Skills:    $(find "$PLUGIN_DIR/skills" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')"
    echo "Hooks:     $(jq '.hooks | keys | length' "$PLUGIN_DIR/hooks/hooks.json" 2>/dev/null || echo 0)"
    echo ""

    log_info "AIAD Statistics:"
    echo ""
    echo "Commands:  $(find "$AIAD_DIR/commands" -name '*.cmd.md' 2>/dev/null | wc -l | tr -d ' ')"
    echo "Agents:    $(find "$AIAD_DIR/agents" -name '*.agent.md' 2>/dev/null | wc -l | tr -d ' ')"
    echo "Pipelines: $(find "$AIAD_DIR/pipelines" -name '*.pipe.md' 2>/dev/null | wc -l | tr -d ' ')"
    echo "Workflows: $(find "$AIAD_DIR/workflows" -name '*.workflow.md' 2>/dev/null | wc -l | tr -d ' ')"
}

# Main
main() {
    case "${1:-sync}" in
        --sync|sync)
            sync_all
            ;;
        --convert|convert)
            shift
            if [[ -n "${1:-}" ]]; then
                convert_command "$1"
            else
                log_error "Specify file to convert"
                exit 1
            fi
            ;;
        --validate|validate)
            validate
            ;;
        --stats|stats)
            stats
            ;;
        --help|help)
            echo "AIAD-to-Plugin Bridge"
            echo ""
            echo "Usage: $0 [command]"
            echo ""
            echo "Commands:"
            echo "  sync      Sync all AIAD components to Plugin format (default)"
            echo "  convert   Convert single file"
            echo "  validate  Validate plugin structure"
            echo "  stats     Show statistics"
            echo "  help      Show this help"
            ;;
        *)
            log_error "Unknown command: $1"
            exit 1
            ;;
    esac
}

main "$@"
