#!/bin/bash
set -euo pipefail
# Tooling Status - Quick overview of all available tooling
# Usage: ./scripts/tooling-status.sh [category]

set -Eeuo pipefail

show_category() {
    local category="$1"
    local pattern="$2"
    local count=$(mix help 2>/dev/null | grep -E "$pattern" | wc -l | tr -d ' ')
    echo "  $category: $count tasks"
}

echo "╔═══════════════════════════════════════════════════════════════╗"
echo "║              Prismatic Platform Tooling Status               ║"
echo "╚═══════════════════════════════════════════════════════════════╝"
echo ""

# Quick metrics
TOTAL_TASKS=$(mix help 2>/dev/null | wc -l | tr -d ' ')
AGENTS=$(ls .aiad/agents/*.agent.md 2>/dev/null | wc -l | tr -d ' ')
COMMANDS=$(ls .aiad/commands/*.cmd.md 2>/dev/null | wc -l | tr -d ' ')
SCRIPTS=$(ls scripts/*.sh 2>/dev/null | wc -l | tr -d ' ')

echo "📊 Quick Metrics:"
echo "  Mix Tasks:     $TOTAL_TASKS"
echo "  AIAD Agents:   $AGENTS"
echo "  AIAD Commands: $COMMANDS"
echo "  Shell Scripts: $SCRIPTS"
echo ""

echo "🔧 Mix Task Categories:"
show_category "Quality" "quality"
show_category "Evolution" "evolve|evolution"
show_category "Testing" "test"
show_category "Database" "ecto|migration"
show_category "OSINT" "osint"
show_category "Security" "security|sobelow"
echo ""

echo "⚡ Quick Commands:"
echo "  mix quality.gates.check   # Fast quality check"
echo "  mix autoevolve status     # Evolution status"
echo "  mix autoheal.baseline     # Health baseline"
echo "  mix git_trees             # Fast codebase navigation"
echo ""

echo "🚀 Key Scripts:"
echo "  ./scripts/chatgpt-prep.sh      # Pack for ChatGPT"
echo "  ./scripts/pack-sources.sh      # Full source pack"
echo "  ./scripts/quality.sh           # Quality enforcement"
echo "  ./scripts/setup-hooks.sh       # Setup git hooks"
echo ""

if [ "$1" == "detailed" ]; then
    echo "📋 All Quality Tasks:"
    mix help 2>/dev/null | grep -E "quality" | head -20
    echo ""
    echo "🧬 All Evolution Tasks:"
    mix help 2>/dev/null | grep -E "evolve|evolution|genetic|mycelial" | head -15
fi
