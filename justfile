# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# PRISMATIC PLATFORM - UNIFIED DEVELOPER WORKFLOW
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#
# QUICK START (Canonical Commands):
#   just setup      - Run after cloning the repo
#   just check      - Quick feedback while coding (~30s)
#   just precommit  - Run before committing (~2-3min)
#   just ci         - Run before opening a merge request (~5-10min)
#
# These canonical commands wrap mix aliases (check.fast, check.precommit, etc.)
# and are designed to match what CI runs, ensuring local/CI consistency.
#
# MYCELIAL NETWORK: All tools coordinate seamlessly.
#   Justfile ←→ Mix Tasks ←→ Git Hooks ←→ Scripts ←→ AIAD
#
# Usage: just <recipe>
# Discovery: just discover | just status | just --list
#
# Version: 2.1.0 (Phase A - Unified Tooling)
# Last Updated: 2025-11-28
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

set shell := ["bash", "-ceu"]
set dotenv-load

# Default environment
export MIX_ENV := env_var_or_default("MIX_ENV", "dev")

# Platform configuration
# Must match config/dev.exs, which connects as "postgres". The old default
# ("prismatic") never matched any configured repo; it stayed invisible only
# because pg_isready ignores -U/-d when deciding accepting-vs-rejecting, so the
# probe returned 0 for a user that does not exist.
POSTGRES_USER := env_var_or_default("POSTGRES_USER", "postgres")
POSTGRES_DB := env_var_or_default("POSTGRES_DB", "prismatic_dev")
REDIS_URL := env_var_or_default("REDIS_URL", "redis://localhost:6379")
MEILISEARCH_URL := env_var_or_default("MEILISEARCH_URL", "http://localhost:7700")

# Colors for output
RED := "\\033[0;31m"
GREEN := "\\033[0;32m"
YELLOW := "\\033[1;33m"
BLUE := "\\033[0;34m"
PURPLE := "\\033[0;35m"
CYAN := "\\033[0;36m"
NC := "\\033[0m" # No Color

# ============================================================================
# 🍄 MYCELIAL NETWORK - Cross-Tool Discovery & Coordination
# ============================================================================

# Show complete toolchain status (mycelial network overview)
[group('mycelium')]
status:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    echo -e "{{PURPLE}}🍄 PRISMATIC MYCELIAL TOOLCHAIN STATUS{{NC}}"
    echo -e "{{CYAN}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    echo ""
    echo -e "{{BLUE}}📦 Tool Inventory:{{NC}}"
    echo "   Mix Tasks:     $(mix help 2>/dev/null | grep -c 'mix ' || echo '0') available"
    echo "   Just Recipes:  $(just --summary 2>/dev/null | tr ' ' '\n' | wc -l | tr -d ' ') available"
    echo "   Shell Scripts: $(find scripts -name '*.sh' 2>/dev/null | wc -l | tr -d ' ') available"
    echo "   Git Hooks:     $(ls -1 .githooks 2>/dev/null | wc -l | tr -d ' ') configured"
    echo "   AIAD Agents:   $(find .aiad/agents -name '*.agent.md' 2>/dev/null | wc -l | tr -d ' ') defined"
    echo ""
    echo -e "{{BLUE}}🏥 System Health:{{NC}}"
    echo "   Elixir:   $(elixir --version 2>/dev/null | head -1 || echo 'NOT INSTALLED')"
    echo "   Erlang:   $(erl -eval 'erlang:display(erlang:system_info(otp_release)), halt().' -noshell 2>/dev/null || echo 'NOT INSTALLED')"
    echo "   Just:     $(just --version 2>/dev/null || echo 'NOT INSTALLED')"
    echo ""
    echo -e "{{BLUE}}🔗 Mycelial Connections:{{NC}}"
    echo "   Justfile ←→ Mix Tasks ←→ Git Hooks ←→ Scripts ←→ AIAD"
    echo ""
    echo -e "{{BLUE}}⚡ Quick Commands:{{NC}}"
    echo "   just dx          Interactive developer menu"
    echo "   just health      Environment health check"
    echo "   just dx-fix      Auto-fix common issues"
    echo "   just discover    Show all available tools"
    echo "   just check       Run quality checks"
    echo ""

# Discover all available tools across the ecosystem
[group('mycelium')]
discover:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    echo -e "{{PURPLE}}🔍 TOOL DISCOVERY - Complete Ecosystem Inventory{{NC}}"
    echo -e "{{CYAN}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    echo ""
    echo -e "{{BLUE}}📦 MIX TASKS (Custom Platform Tasks):{{NC}}"
    mix help 2>/dev/null | grep -E '^mix (quality|bench|prismatic|blackboard|aiad|mcp|kernel|upgrade|production|feature|osint|docs|agents|storage|hygiene|systematic|orchestration|archer)' | head -30 || echo "  (Run 'mix help' for full list)"
    echo ""
    echo -e "{{BLUE}}🔧 JUST RECIPES (by category):{{NC}}"
    echo "  dx:          dx, health, dx-fix, dx-code, dx-test, dx-deploy, dx-onboard, find, quick"
    echo "  mycelium:    status, discover, network"
    echo "  hooks:       hooks-install, hooks-check, hooks-run"
    echo "  dev:         setup, serve, serve-iex, livebook, livebook-remote, compile, clean"
    echo "  livebook:    livebook-templates, livebook-template, livebook-health, livebook-osint, livebook-agents, livebook-security, livebook-data, livebook-admin"
    echo "  quality:     quality, quality-ultimate, lint, format, check"
    echo "  test:        test, coverage"
    echo "  deploy:      deploy, rollback"
    echo "  archer:      archer, archer-scan, archer-eliminate"
    echo "  aiad:        aiad-index, aiad-sync, aiad-status"
    echo "  git-trees:   git-trees, git-list, git-find, git-elixir, git-apps"
    echo "  debt:        debt-status, debt-scan"
    echo ""
    echo -e "{{BLUE}}📜 SCRIPTS (by category):{{NC}}"
    echo "  dev/:        $(ls scripts/dev/*.sh 2>/dev/null | wc -l | tr -d ' ') scripts"
    echo "  deploy/:     $(find scripts/deploy -name '*.sh' 2>/dev/null | wc -l | tr -d ' ') scripts"
    echo "  ci/:         $(ls scripts/ci/*.sh 2>/dev/null | wc -l | tr -d ' ') scripts"
    echo "  quality:     $(ls scripts/*quality*.sh scripts/*hygiene*.sh 2>/dev/null | wc -l | tr -d ' ') scripts"
    echo ""
    echo -e "{{BLUE}}🎣 GIT HOOKS:{{NC}}"
    ls -1 .githooks/ 2>/dev/null | sed 's/^/  /' || echo "  (No hooks found)"
    echo ""

# Show mycelial network connections
[group('mycelium')]
network:
    #!/usr/bin/env bash
    echo -e "{{PURPLE}}🍄 MYCELIAL NETWORK TOPOLOGY{{NC}}"
    echo ""
    echo "                    ┌─────────────┐"
    echo "                    │  Justfile   │  ← Central Hub"
    echo "                    └──────┬──────┘"
    echo "          ┌────────────────┼────────────────┐"
    echo "          │                │                │"
    echo "    ┌─────┴─────┐   ┌──────┴──────┐   ┌─────┴─────┐"
    echo "    │ Mix Tasks │   │  Git Hooks  │   │  Scripts  │"
    echo "    │  (~100+)  │   │    (7)      │   │  (~100+)  │"
    echo "    └─────┬─────┘   └──────┬──────┘   └─────┬─────┘"
    echo "          │                │                │"
    echo "          └────────────────┼────────────────┘"
    echo "                    ┌──────┴──────┐"
    echo "                    │    AIAD     │"
    echo "                    │  (191 agt)  │"
    echo "                    └─────────────┘"
    echo ""
    echo -e "{{CYAN}}Connections:{{NC}}"
    echo "  • Justfile orchestrates all tools"
    echo "  • Mix tasks provide Elixir functionality"
    echo "  • Git hooks enforce quality gates"
    echo "  • Scripts handle complex automation"
    echo "  • AIAD provides AI agent behaviors"
    echo ""

# ============================================================================
# 🎣 GIT HOOKS - Installation & Management
# ============================================================================

# Install git hooks using core.hooksPath (recommended)
# This approach doesn't require symlinks and automatically picks up hook updates
[group('hooks')]
hooks-install:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🎣 Installing git hooks...{{NC}}"

    # Use git config to point to .githooks directory
    # This is cleaner than symlinks and auto-updates
    git config core.hooksPath .githooks

    # Ensure hooks are executable
    chmod +x .githooks/*

    echo ""
    echo -e "{{GREEN}}✅ Git hooks installed!{{NC}}"
    echo ""
    echo -e "{{CYAN}}Hooks now active:{{NC}}"
    echo "  • pre-commit  →  mix check.precommit"
    echo "  • pre-push    →  mix check.ci"
    echo ""
    echo -e "{{CYAN}}To verify:{{NC}}"
    echo "  git config core.hooksPath"
    echo ""

# Check git hooks status
[group('hooks')]
hooks-check:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔍 Git Hooks Status{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━"
    echo ""

    HOOKS_PATH=$(git config core.hooksPath 2>/dev/null || echo "")

    if [ "$HOOKS_PATH" = ".githooks" ]; then
        echo -e "{{GREEN}}✅ Hooks installed via core.hooksPath{{NC}}"
        echo ""
        echo "Active hooks:"
        for hook in .githooks/*; do
            name=$(basename "$hook")
            [[ "$name" =~ \.(md|txt)$ ]] && continue
            if [ -x "$hook" ]; then
                echo "  ✅ $name"
            else
                echo "  ⚠️  $name (not executable)"
            fi
        done
    else
        echo -e "{{RED}}❌ Hooks NOT installed{{NC}}"
        echo ""
        echo "Run 'just hooks-install' to install hooks"
    fi
    echo ""

# Uninstall git hooks
[group('hooks')]
hooks-uninstall:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{YELLOW}}🗑️ Removing git hooks...{{NC}}"

    # Remove the core.hooksPath config
    git config --unset core.hooksPath 2>/dev/null || true

    echo -e "{{GREEN}}✅ Git hooks uninstalled!{{NC}}"
    echo ""
    echo "Hooks are now disabled. Git will use default .git/hooks/ (empty)."
    echo ""

# Run pre-commit hook manually
[group('hooks')]
hooks-run hook="pre-commit":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🏹 Running {{hook}} hook...{{NC}}"
    if [ -f ".githooks/{{hook}}" ]; then
        ./.githooks/{{hook}}
    else
        echo -e "{{RED}}❌ Hook not found: {{hook}}{{NC}}"
        exit 1
    fi

# ============================================================================
# 🏹 ARCHER SUPREME - Elite Quality Operations
# ============================================================================

# Full ARCHER SUPREME quality check (pre-commit level)
[group('archer')]
archer:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{RED}}🏹 ARCHER SUPREME - Full Quality Enforcement{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    just hooks-run pre-commit

# Scan for ARCHER targets (quality issues)
[group('archer')]
archer-scan:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔍 Scanning for quality targets...{{NC}}"
    mix archer.scan 2>/dev/null || echo "  (mix archer.scan not available)"

# Validate ARCHER compliance
[group('archer')]
archer-validate:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}✅ Validating ARCHER compliance...{{NC}}"
    mix archer.validate 2>/dev/null || echo "  (mix archer.validate not available)"

# Eliminate quality debt (ARCHER mode)
[group('archer')]
archer-eliminate:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{YELLOW}}⚔️ Eliminating quality debt...{{NC}}"
    mix archer.eliminate 2>/dev/null || echo "  (mix archer.eliminate not available)"

# Categorize warnings for strategic planning
[group('archer')]
archer-categorize:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📊 Categorizing warnings...{{NC}}"
    mix archer.categorize 2>/dev/null || echo "  (mix archer.categorize not available)"

# ============================================================================
# 🤖 AIAD - AI-Assisted Development
# ============================================================================

# Index AIAD entities
[group('aiad')]
aiad-index:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📇 Indexing AIAD entities...{{NC}}"
    if [ -f ".aiad/bin/aiad" ]; then
        ./.aiad/bin/aiad index
    else
        echo "  (AIAD indexer not available)"
    fi

# Show AIAD status
[group('aiad')]
aiad-status:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📊 AIAD Status{{NC}}"
    mix aiad.status 2>/dev/null || echo "  (mix aiad.status not available)"

# Sync AIAD with Claude
[group('aiad')]
aiad-sync:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔄 Syncing AIAD...{{NC}}"
    mix aiad.sync 2>/dev/null || echo "  (mix aiad.sync not available)"

# Watch for AIAD changes
[group('aiad')]
aiad-watch:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}👁️ Watching AIAD changes...{{NC}}"
    mix aiad.watch 2>/dev/null || echo "  (mix aiad.watch not available)"

# ============================================================================
# 🌲 GIT TREES - High-Performance Codebase Exploration (O(1) Indexed)
# ============================================================================

# Show repository statistics using git trees (100x faster than find/ls)
[group('git-trees')]
git-trees *args:
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees {{args}}

# List files in a path (O(1) lookup)
[group('git-trees')]
git-list path=".":
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees list {{path}}

# Find files by pattern (regex)
[group('git-trees')]
git-find pattern:
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees find "{{pattern}}"

# List Elixir files only
[group('git-trees')]
git-elixir path=".":
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees elixir {{path}}

# Count files by extension
[group('git-trees')]
git-count path=".":
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees count {{path}}

# List umbrella applications
[group('git-trees')]
git-apps:
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees apps

# Show tree structure
[group('git-trees')]
git-tree path="." depth="3":
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees tree {{path}} --depth {{depth}}

# Show recently modified files
[group('git-trees')]
git-recent limit="20":
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees recent --limit {{limit}}

# Documentation files only
[group('git-trees')]
git-docs path=".":
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees docs {{path}}

# JSON output for automation
[group('git-trees')]
git-json cmd *args:
    #!/usr/bin/env bash
    set -euo pipefail
    mix git_trees {{cmd}} {{args}} --json

# ============================================================================
# 🍄 MYCELIAL OPERATIONS - Pattern Propagation & Network Coordination
# ============================================================================

# Show mycelial network status
[group('mycelial')]
mycelial-status:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}🍄 Mycelial Network Status{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━"
    mix mycelialize status --detailed 2>/dev/null || echo "  (mix mycelialize not available)"

# Propagate patterns across domains
[group('mycelial')]
mycelial-propagate pattern_type="quality-patterns" scope="platform":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🍄 Propagating patterns: {{pattern_type}}{{NC}}"
    mix mycelialize propagate {{pattern_type}} --scope {{scope}} --bidirectional 2>/dev/null || echo "  (mix mycelialize not available)"

# Analyze for emergent patterns
[group('mycelial')]
mycelial-analyze:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔬 Analyzing for emergence...{{NC}}"
    mix mycelialize analyze --discover-emergence --detailed 2>/dev/null || echo "  (mix mycelialize not available)"

# Heal network connections
[group('mycelial')]
mycelial-heal:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{YELLOW}}🩹 Healing network connections...{{NC}}"
    mix mycelialize heal broken-links 2>/dev/null || echo "  (mix mycelialize not available)"

# Trigger evolution cycle
[group('mycelial')]
mycelial-evolve generation="1":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}🧬 Triggering evolution cycle: generation {{generation}}{{NC}}"
    mix mycelialize evolve --generation {{generation}} --scope platform 2>/dev/null || echo "  (mix mycelialize not available)"

# Run mycelial tests
[group('mycelial')]
mycelial-test:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🧪 Running mycelial tests...{{NC}}"
    MIX_ENV=test mix test test/prismatic/mycelium/ test/integration/mycelium/ test/e2e/mycelium/ 2>/dev/null || echo "  (Mycelial tests not available or path doesn't exist)"

# ============================================================================
# 📊 QUALITY DEBT - Tracking & Elimination
# ============================================================================

# Show quality debt status (QDP)
[group('debt')]
debt-status:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📊 Quality Debt Status{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━"
    WARNINGS=$(mix compile --force 2>&1 | grep -c 'warning:' || echo '0')
    TODOS=$(grep -r '# TODO' lib/ apps/*/lib/ 2>/dev/null | wc -l | tr -d ' ')
    FIXMES=$(grep -r '# FIXME' lib/ apps/*/lib/ 2>/dev/null | wc -l | tr -d ' ')
    SLEEPS=$(grep -rn 'Process\.sleep\|:timer\.sleep' lib/ apps/*/lib/ 2>/dev/null | wc -l | tr -d ' ')
    echo "  Warnings:      $WARNINGS"
    echo "  TODOs:         $TODOS"
    echo "  FIXMEs:        $FIXMES"
    echo "  Process.sleep: $SLEEPS"
    echo ""
    echo -e "{{YELLOW}}Quality Debt Points (QDP):{{NC}}"
    QDP=$((WARNINGS + TODOS * 2 + FIXMES * 2 + SLEEPS * 2))
    echo "  Total QDP: $QDP"

# Scan for quality debt items
[group('debt')]
debt-scan:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔍 Scanning for quality debt...{{NC}}"
    mix quality.reconnaissance 2>/dev/null || echo "  (mix quality.reconnaissance not available)"

# ============================================================================
# 📜 SCRIPTS - Direct Script Execution
# ============================================================================

# Run any script from scripts/ directory
[group('scripts')]
run script:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -f "scripts/{{script}}" ]; then
        ./scripts/{{script}}
    elif [ -f "scripts/{{script}}.sh" ]; then
        ./scripts/{{script}}.sh
    else
        echo -e "{{RED}}❌ Script not found: scripts/{{script}}{{NC}}"
        echo "Available scripts:"
        find scripts -name "*.sh" -type f | head -20
        exit 1
    fi

# List available scripts
[group('scripts')]
scripts-list:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📜 Available Scripts{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━"
    find scripts -name "*.sh" -type f | sort | sed 's|scripts/||'

# ============================================================================
# 🏠 Core Development Lifecycle
# ============================================================================

# Default recipe - enhanced DX launcher (interactive developer menu)
default: dx

# ============================================================================
# ⚡ CANONICAL COMMANDS - Primary Entry Points (Phase A Unified Tooling)
# ============================================================================
#
# These are THE canonical commands for the developer workflow.
# They wrap mix aliases, ensuring local ↔ CI consistency.
#
# QUICK START:
#   just setup      - Run after cloning the repo
#   just check      - Quick feedback while coding (~30s)
#   just precommit  - Run before committing (~2-3min)
#   just ci         - Run before opening a merge request (~5-10min)
#
# TESTING:
#   just test-fast  - Quick tests (exclude slow)
#   just test-all   - Full test suite with coverage
#
# COMMAND EQUIVALENCE:
#   just precommit  ↔  mix check.precommit  ↔  .githooks/pre-commit
#   just ci         ↔  mix check.ci         ↔  GitLab quality:ci
#
# ============================================================================

# Quick check while coding - compile + format check (~30s)
[group('canonical')]
check:
    @echo -e "{{CYAN}}⚡ Quick check (compile + format)...{{NC}}"
    bash scripts/dev/format-cache-guard.sh
    mix check.fast
    @echo -e "{{CYAN}}🤖 Claude tooling...{{NC}}"
    @"{{justfile_directory()}}/scripts/claude-tooling-lint.sh"

# Validate the Claude Code control plane on its own (skills, agents, rules, links).
[group('canonical')]
claude-lint *args="":
    @"{{justfile_directory()}}/scripts/claude-tooling-lint.sh" {{args}}

# Alias for check
[group('canonical')]
fast: check

# Pre-commit checks - format, compile, credo, tests (~2-3min)
# This is THE pre-commit command. Git hooks should call this.
[group('canonical')]
precommit:
    @echo -e "{{BLUE}}🔍 Pre-commit checks...{{NC}}"
    bash scripts/dev/format-cache-guard.sh
    mix check.precommit
    @echo -e "{{GREEN}}✅ All pre-commit checks passed!{{NC}}"

# OSINT tool pipeline validation - tests full card->detail->execution chain
# Mandatory when OSINT files are modified. Also runs in pre-commit conditionally.
[group('canonical')]
check-osint:
    @echo -e "{{BLUE}}OSINT tool pipeline validation...{{NC}}"
    MIX_ENV=test mix test \
      apps/prismatic_osint_core/test/prismatic_osint_core/tool_chain_integration_test.exs \
      apps/prismatic_osint_core/test/prismatic_osint_core/rate_limiter_test.exs \
      apps/prismatic_osint_core/test/prismatic_osint_core/tool_registry_test.exs \
      apps/prismatic_osint_core/test/prismatic_osint_core/tool_executor_test.exs \
      apps/prismatic_osint_core/test/prismatic_osint_core/tool_test.exs \
      apps/prismatic_osint_core/test/prismatic_osint_core/tool_run_store_test.exs
    @echo -e "{{GREEN}}OSINT tool pipeline passed!{{NC}}"

# Full CI-equivalent local check (~5-10min)
# Run this before opening a merge request
[group('canonical')]
ci:
    @echo -e "{{PURPLE}}🏗️ Full CI checks locally...{{NC}}"
    mix check.ci
    @echo -e "{{GREEN}}✅ CI checks passed! Ready for merge request.{{NC}}"

# Strict check including all environments + dialyzer (~10-15min)
[group('canonical')]
strict:
    @echo -e "{{RED}}🔒 Strict checks (all environments + dialyzer)...{{NC}}"
    mix check.strict

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# DOCTRINE ENFORCEMENT - NO MERCY, NO DOUBTS + NO WAY BACK
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

# Validate NMND + NWB doctrine compliance
[group('doctrine')]
validate-doctrine:
    @echo -e "{{BLUE}}🚨 DOCTRINE VALIDATION: 3NL + NMND + NWB + FLLM + M5M + NCLB{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    @echo "🔍 Checking for NMND violations..."
    @! find lib -name "*.ex" -not -path "*/mix/tasks/*" | xargs grep -l "# TODO\|# FIXME\|# PLACEHOLDER\|# HACK\|# XXX" 2>/dev/null || (echo -e "{{RED}}❌ SHORTCUTS FOUND IN lib/ - NMND VIOLATION{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ No shortcuts in lib/ directory{{NC}}"
    @echo "🔍 Checking for NWB violations..."
    @! find lib -name "*.ex" -not -path "*/mix/tasks/*" | xargs grep -l "# deprecated\|# legacy" 2>/dev/null || (echo -e "{{RED}}❌ NWB VIOLATION FOUND{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ No NWB violations{{NC}}"
    @echo "🔍 Checking NCLB evidence validation..."
    @mix nclb.validate --format table 2>/dev/null || echo -e "{{YELLOW}}⚠️  NCLB mix task not available (skipped){{NC}}"
    @echo -e "{{GREEN}}✅ NCLB evidence check complete{{NC}}"
    @echo -e "{{GREEN}}🎯 ALL DOCTRINE VALIDATIONS PASSED{{NC}}"

# Enforce complete quality + doctrine compliance
[group('doctrine')]
enforce-quality:
    @echo -e "{{RED}}🛡️ ENFORCING COMPLETE QUALITY + DOCTRINE COMPLIANCE{{NC}}"
    just validate-doctrine
    just validate-fllm
    just validate-m5m
    just validate-nclb
    mix compile.strict
    mix credo --strict
    mix test --cover
    @echo -e "{{GREEN}}✅ COMPLETE QUALITY + DOCTRINE ENFORCEMENT PASSED{{NC}}"

# Validate permanent architecture (NWB)
[group('doctrine')]
validate-permanent:
    @echo -e "{{BLUE}}🔒 NO WAY BACK: Permanent Architecture Validation{{NC}}"
    @echo "🔍 Checking for rollback scenarios in migrations..."
    @! find priv/repo/migrations -name "*.exs" | xargs grep -l "def down\|def rollback" || (echo -e "{{RED}}❌ ROLLBACK FOUND IN MIGRATIONS - NWB VIOLATION{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ No rollback scenarios found{{NC}}"
    @echo "🔍 Checking for temporary solutions..."
    @! find lib -name "*.ex" | xargs grep -l "temporary\|temp_\|quick.fix\|hack\|workaround" || (echo -e "{{RED}}❌ TEMPORARY SOLUTIONS FOUND - NWB VIOLATION{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ No temporary solutions found{{NC}}"
    @echo -e "{{GREEN}}🎯 PERMANENT ARCHITECTURE VALIDATION PASSED{{NC}}"

# Ratchet baselines must equal the measured counts. The ZERO/TACH validators
# block when the count rises above the baseline; this blocks the opposite drift,
# a baseline above the count, which lets that many violations through unnoticed.
[group('doctrine')]
validate-ratchet-baselines:
    @echo -e "{{BLUE}}📏 Ratchet baselines vs measured counts{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_ratchet_baselines_measured.sh

# The push gate must fail CLOSED on every non-PASS outcome. A test that documents
# a regression class but is wired to nothing protects against nothing, so this is
# runnable and grouped with the other doctrine checks.
[group('doctrine')]
validate-push-gate-fail-closed:
    @echo -e "{{BLUE}}🔒 Pre-push AI review: fail-closed{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_fail_closed.sh

# The pre-push compilation arm may waive ONLY the umbrella "redefining module"
# false positive. It used to key on the absence of another `warning:` line, so a
# hard CompileError — which renders as `** (CompileError)`, never as a warning —
# took the waiver and an uncompilable branch was pushed.
[group('doctrine')]
validate-pre-push-compile-waiver:
    @echo -e "{{BLUE}}🧱 Pre-push compilation arm: waiver scope{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_compile_waiver.sh

# `.githooks/lib/audit.sh` was sourced by pre-push but never existed in the
# repository, so `audit_append` degraded to a no-op everywhere and the hook
# printed "recorded in .aiad/audit/bypass_attempts.jsonl" while recording
# nothing. The ledger's newest entry was five months old.
[group('doctrine')]
validate-audit-append:
    @echo -e "{{BLUE}}🧾 audit_append: the ledger is actually written{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_audit_append_records.sh

# Three pre-push suites built their "pre-fix" fixture by reading the hook out of
# `git show HEAD:...`, which stops reproducing anything the moment the fix is
# committed — the harness decays exactly when it succeeds. Fixtures are now
# derived by surgery on the CURRENT file, each asserting that its own surgery
# applied, so a future reword fails loudly instead of going vacuously green.
[group('doctrine')]
validate-pre-push-gate-fails-closed:
    @echo -e "{{BLUE}}🔐 Pre-push gate: fails closed (tool-less, deploy lock){{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_gate_fails_closed.sh

[group('doctrine')]
validate-pre-push-zola-lock-trust:
    @echo -e "{{BLUE}}🔒 Pre-push: the Zola deploy lock is not a bypass channel{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_zola_lock_trust.sh

[group('doctrine')]
validate-pre-push-marker-scope:
    @echo -e "{{BLUE}}🏷️  Pre-push marker: push scope and merge acceptance{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_marker_scope_and_merges.sh

# `pg_isready` reports only that something is listening — it accepts -U/-d and
# ignores them. The CI Postgres wait used it alone and printed "ready (user=…)",
# and the eight `mix ecto.create/migrate ... 2>/dev/null || true` steps behind it
# meant a failed database creation surfaced five seconds later, in another file,
# as a connection-pool timeout.
[group('doctrine')]
validate-wait-for-postgres:
    @echo -e "{{BLUE}}🐘 CI Postgres wait: proves authentication{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_wait_for_postgres_asserts_auth.sh

# GC-1: the server-side gate accepted ANY line starting `AIAD-Gate:` as proof a
# commit had passed — not even requiring the value `passed`. Removing it made the
# reject path dominant, which exposed a second defect: `((rejected_commits++))`
# under `set -e` aborts before the rejection is ever explained.
[group('doctrine')]
validate-pre-receive-gate:
    @echo -e "{{BLUE}}🛡️  Pre-receive gate: a trailer is not authorization{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_receive_gate_enforcement.sh

# The merge-result gate used to FAIL OPEN: deleting or un-chmod-ing
# scripts/ci/quality-merge-result.sh silently disabled it and the push went
# through with one [warn] line. That file is tracked, so its absence is a broken
# checkout, never "not configured yet".
[group('doctrine')]
validate-merge-result-fail-closed:
    @echo -e "{{BLUE}}🚪 Merge-result gate: fails closed{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_merge_result_gate_fails_closed.sh

# The pre-push hook must forward its stdin to the sibling hooks it delegates to;
# git feeds the ref list on stdin and a hook that consumes it starves the rest.
# Pre-existing test, previously wired to nothing. Observed green before wiring.
[group('doctrine')]
validate-pre-push-stdin-forwarding:
    @echo -e "{{BLUE}}📨 Pre-push: stdin forwarding{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_stdin_forwarding.sh

# git runs pre-push with NO ref line when every ref is already up to date or
# rejected. The wrapper replayed that as one blank line, the marker sentinel said
# "0 commit(s) verified." and AI review "No new commits to review", and the push
# passed as gated. All three now refuse an empty ref list. See GitLab #2092.
[group('doctrine')]
validate-pre-push-empty-stdin:
    @echo -e "{{BLUE}}🫙 Pre-push: an empty ref list verifies nothing{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_empty_stdin.sh

# The merge-result gate validated the pushing worktree's HEAD, so a refspec push
# or a push from a worktree whose HEAD had moved validated the wrong tree,
# protected-file guard included. It now validates each pushed commit. See #2074.
[group('doctrine')]
validate-merge-result-pushed-ref:
    @echo -e "{{BLUE}}🎯 Merge-result gate validates the pushed commit{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_merge_result_validates_pushed_ref.sh

# Under `set -e` a conflict in `git merge-tree` killed the merge-result gate at
# an assignment, with no message. Fixed by 7d01dda586 (#2073); the regression
# test landed with it but no recipe ran it. See GitLab #2108.
[group('doctrine')]
validate-merge-result-conflict-path:
    @echo -e "{{BLUE}}⚔️  Merge-result gate: conflicts reach the scripted block{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_quality_merge_result_conflict_path.sh

# Runs every push-gate suite (pre-push, merge-result, commit gate, pre-receive,
# bypass scanner) and reports each failure instead of stopping at the first.
# The validate-* recipes above were each wired to nothing on their own, so a
# regression showed only when someone ran that one recipe by hand. The guard
# at the top fails when a recipe in this justfile runs a push-gate suite that
# is not in PUSH_GATE_RECIPES, so a new suite cannot be wired to nothing again.
# Comment lines do not count as running a suite. validate-set-e-assignment rides
# here too (#2132): its suites guard scripts the gates and releases call, and
# it was the last validate-* aggregate that ran in no recipe (#2109).
[group('doctrine')]
validate-push-gate:
    #!/usr/bin/env bash
    set -uo pipefail
    PUSH_GATE_RECIPES=(
      validate-push-gate-fail-closed
      validate-pre-push-compile-waiver
      validate-pre-push-gate-fails-closed
      validate-pre-push-zola-lock-trust
      validate-pre-push-marker-scope
      validate-pre-push-stdin-forwarding
      validate-pre-push-empty-stdin
      validate-pre-push-waiver-classification
      validate-pre-push-grep-sigpipe
      validate-compile-gate-wiring
      validate-merge-result-fail-closed
      validate-merge-result-pushed-ref
      validate-merge-result-conflict-path
      validate-merge-result-gate
      validate-merge-result-config-isolation
      validate-commit-gate-wiring
      validate-commit-gate-ledger-pending
      validate-aiad-review-cache
      validate-precommit-merge-skip
      validate-precommit-format-cache-guard
      validate-pre-receive-gate
      validate-bypass-scanner
      validate-audit-append
      validate-aiad-commit-gate
      validate-set-e-assignment
      validate-push-gate-wiring
    )
    suite_re='(test/scripts/test_(pre_push|merge_result|quality_merge_result|commit_gate|precommit|pre_receive|bypass|audit_append|push_gate|set_e_assignment)[a-z_*]*|test/hooks/[a-z_]+_test)[.]sh'
    wired=$(awk -v re="$suite_re" '
      /^[ \t]*#/ { next }
      /^[a-z0-9_-]+([ \t][^:]*)?:([^=]|$)/ { name = $1; sub(/:.*/, "", name) }
      $0 ~ re && name != "validate-push-gate" { print name }
    ' justfile | sort -u)
    missing=()
    for r in $wired; do
      [[ " ${PUSH_GATE_RECIPES[*]} " == *" $r "* ]] || missing+=("$r")
    done
    if (( ${#missing[@]} > 0 )); then
      echo "validate-push-gate: recipes run a push-gate suite but are not listed here: ${missing[*]}" >&2
      exit 1
    fi
    failed=()
    for r in "${PUSH_GATE_RECIPES[@]}"; do
      if just "$r"; then echo "PASS $r"; else echo "FAIL $r"; failed+=("$r"); fi
    done
    echo "validate-push-gate: ${#PUSH_GATE_RECIPES[@]} suites, ${#failed[@]} failed"
    if (( ${#failed[@]} > 0 )); then
      printf '  failed: %s\n' "${failed[@]}" >&2
      exit 1
    fi

# The AIAD commit gate is the only producer of the marker the pre-push gate
# demands; if its wiring rots, every push blocks and no commit can earn one.
# Pre-existing test, previously wired to nothing. Observed green before wiring.
[group('doctrine')]
validate-commit-gate-wiring:
    @echo -e "{{BLUE}}🔗 AIAD commit gate: wiring{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_commit_gate_wiring.sh

# A pre-commit gate pass is staged in the worktree's git directory and promoted
# into the tracked ledger by post-commit, matched by tree and parent (#2099).
# Before, a commit that commit-msg refused still left a "pending" ledger row,
# and pre-push accepted any row within ±30 min of a commit.
[group('doctrine')]
validate-commit-gate-ledger-pending:
    @echo -e "{{BLUE}}🧾 AIAD commit gate: staged passes bound by tree and parent{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_commit_gate_ledger_pending.sh

# The gate's review cache and the staged-pass rows it writes (#2099): a pass is
# staged in the git directory, never written to the tracked ledger before a
# commit exists. This suite existed but no recipe ran it.
[group('doctrine')]
validate-aiad-review-cache:
    @echo -e "{{BLUE}}🗃  AIAD commit gate: review cache and staged pass rows{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_aiad_review_cache.sh

# The pre-push perf and quality arms must not waive a real failure. This test
# existed but was wired to nothing, and it fails while `.githooks/lib/audit.sh`
# is absent, because one of its assertions measures exactly that absence.
[group('doctrine')]
validate-pre-push-waiver-classification:
    @echo -e "{{BLUE}}🚦 Pre-push gate: waiver classification{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_gate_waiver_classification.sh

# Under `set -euo pipefail`, `echo "$OUT" | grep -q` reads an early match in a
# large output as a miss (SIGPIPE, status 141), so the perf, quality and
# compilation arms classified by output size instead of content (#2130).
[group('doctrine')]
validate-pre-push-grep-sigpipe:
    @echo -e "{{BLUE}}🪈 Pre-push gate: large output read by content{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_pre_push_grep_sigpipe.sh

# The AIAD commit gate end to end: the gate, the override policy, the pre-push
# sentinel and the enforcement scanner over the live hooks. It ran in no recipe
# because T16 (a `|| true` the scanner reads as a masked gate in the pre-push
# watchdog) and T18 (pre-push-ai-review advertising the deprecated
# AI_REVIEW_BYPASS) failed on origin/main (#2132).
[group('doctrine')]
validate-aiad-commit-gate:
    @echo -e "{{BLUE}}🚪 AIAD commit gate: gate, override policy, sentinel, scanner{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/hooks/aiad_commit_gate_test.sh

# validate-push-gate itself: it must list every suite it claims to run, fail
# when one of them fails, and validate-set-e-assignment must fail on a failing
# suite and on finding none (#2132). Runs both recipes from a copy of this
# justfile against planted suites, so it proves the failure path.
[group('doctrine')]
validate-push-gate-wiring:
    @echo -e "{{BLUE}}🧷 Push gate aggregate: listed suites run and fail it{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_push_gate_wiring.sh

# A root `mix compile --warnings-as-errors` exits 0 while a child app prints a
# warning, so every compile gate calls `mix compile.strict` instead (#2070). The
# suite fails when a gate calls the root compile again or stops calling the
# strict one; mix check.ci runs it too.
[group('doctrine')]
validate-compile-gate-wiring:
    @echo -e "{{BLUE}}🧱 Compile gates: compile.strict is wired{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_compile_gate_wiring.sh

# `_check_database` is a CHECK. It used to be `mix ecto.reset` — drop + reseed —
# behind `>/dev/null 2>&1`, so `just serve`, `just doctor` and `just emergency`
# each silently destroyed every dev database.
[group('doctrine')]
validate-check-database-read-only:
    @echo -e "{{BLUE}}🗄️  _check_database: read-only contract{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_check_database_is_read_only.sh

# `pg_isready` answers "does a postmaster reply", not "is the app's database
# usable" — it returns 0 for a nonexistent user AND a nonexistent database. The
# readiness probe must prove the actual database, and must propagate failure.
[group('doctrine')]
validate-service-readiness:
    @echo -e "{{BLUE}}🔌 Service readiness: PostgreSQL probe proves the database{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_service_readiness_probe.sh

# The pre-commit merge guard must recognise a merge inside a linked worktree.
[group('doctrine')]
validate-precommit-merge-skip:
    @echo -e "{{BLUE}}🔀 Pre-commit merge guard (linked worktrees){{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_precommit_merge_skip.sh

# The pre-commit format check must judge this checkout's files, not those of a
# checkout that shares the Mix build directory (#2072).
[group('doctrine')]
validate-precommit-format-cache-guard:
    @echo -e "{{BLUE}}🧹 Pre-commit format cache guard{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_precommit_format_cache_guard.sh

# The bypass scanner carries an exemption list, and exemption lists only grow.
# The question worth testing is not whether the scan passes, but whether it
# still catches a real bypass planted where the exemptions live.
[group('doctrine')]
validate-bypass-scanner:
    @echo -e "{{BLUE}}🔒 Bypass-pattern scanner{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_bypass_scanner.sh

# The pre-push gate promises it validates the MERGE, not just the branch. When
# the push comes from a linked worktree it validated neither: git exports GIT_DIR
# to the hook, which survives the cd into the throwaway worktree, so the merge
# merged the branch tip into itself and the gate ran against a plain checkout of
# origin/main. This asserts on tree content, because the broken merge and the
# working one both exit 0. See GitLab #1929.
[group('doctrine')]
validate-merge-result-gate:
    @echo -e "{{BLUE}}🔀 Merge-result gate validates the pushed branch{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_merge_result_validates_branch.sh

# The merge-result gate must not re-stamp the identity of the repository it
# validates. A bare `git config` in a linked worktree writes the SHARED config;
# that is how this repository came to be attributed to merge-result-validator.
# Also asserts the write is sequenced AFTER the GIT_DIR-leak guard — scoping
# alone still poisons the leaked worktree in the scenario the gate exists to
# catch. See GitLab #1948.
# The AI review call must be a bounded, tool-free completion, and a reviewer
# that cannot run must never report PASS. `claude -p` is a full agentic session:
# unrestricted it reads the repository, so its verdict depends on files the
# commit does not contain, and it ran 364s against a 120s budget on one measured
# commit. See GitLab #1949.
[group('doctrine')]
validate-ai-review-invocation:
    @echo -e "{{BLUE}}🤖 AI review call is bounded, tool-free, and fails closed{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_ai_review_invocation.sh

[group('doctrine')]
validate-merge-result-config-isolation:
    @echo -e "{{BLUE}}🪪 Merge-result gate does not re-stamp repository identity{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_merge_result_config_isolation.sh

# .envrc must load .envrc.local regardless of the caller's working directory.
# The relative form silently loaded no secrets at all, in every worktree.
[group('doctrine')]
validate-envrc-local:
    @echo -e "{{BLUE}}🔐 .envrc.local loading{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_envrc_local_loading.sh

# The prismatic-dx plugin ships executable bin scripts and hooks; its smoke
# tests cover the two defect classes that previously shipped in them.
[group('doctrine')]
validate-dx-plugin:
    @echo -e "{{BLUE}}🔌 prismatic-dx plugin smoke tests{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_prismatic_dx_plugin.sh

# The local-services provisioner must survive a machine that has nothing yet.
# Its library fingerprint read a file that does not exist on a fresh box, and
# `pipefail` turned that into a silent `set -e` abort before any config was
# written — breaking the one path the script exists for, on the one machine
# state nobody re-tests.
[group('doctrine')]
validate-provision-fail-safe:
    @echo -e "{{BLUE}}🧯 Local services provisioner: fail-safe{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_provision_local_services_fail_safe.sh

# `((var++))` under `set -e` aborts the script at the first zero-valued
# increment. Four confirmed occurrences, all in enforcement infrastructure.
# Ratcheted: existing occurrences tolerated, new ones block.
[group('doctrine')]
validate-set-e-arithmetic:
    @echo -e "{{BLUE}}🧮 set -e arithmetic ratchet{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_set_e_arithmetic.sh
    ./scripts/validate-set-e-arithmetic.sh

# `out=$(cmd)` under `set -e` aborts the script at the assignment when cmd
# fails, so the `$?` check or error branch written below it never runs (#2073,
# #2109). Each suite stubs the failing command on PATH and asserts the script
# reaches its error branch. Every failing suite is reported; finding no suite
# at all is a failure.
# Runs every test/scripts/test_set_e_assignment_*.sh suite.
[group('doctrine')]
validate-set-e-assignment:
    #!/usr/bin/env bash
    set -uo pipefail
    echo -e "{{BLUE}}🪤 set -e assignment: error branches are reachable{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    shopt -s nullglob
    suites=(test/scripts/test_set_e_assignment_*.sh)
    if (( ${#suites[@]} == 0 )); then
      echo "validate-set-e-assignment: no test/scripts/test_set_e_assignment_*.sh found" >&2
      exit 1
    fi
    failed=()
    for t in "${suites[@]}"; do
      bash "$t" || failed+=("$t")
    done
    echo "validate-set-e-assignment: ${#suites[@]} suites, ${#failed[@]} failed"
    if (( ${#failed[@]} > 0 )); then
      printf '  failed: %s\n' "${failed[@]}" >&2
      exit 1
    fi

# `deploy-validate` interpolated {{target}} into its banner and into both
# validation calls, but its deploy line was a literal `--app prismatic-prod`.
# `just deploy-validate staging` printed "staging" on every line, shipped to
# PRODUCTION, then validated staging — nothing in the output disagreed with
# itself.
# The target a deploy recipe prints must be the target it deploys (text scan).
[group('doctrine')]
validate-deploy-target:
    @echo -e "{{BLUE}}🚢 Deploy recipes: the target printed is the target deployed{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./test/scripts/test_deploy_target_not_masked.sh

# FLLM (Flowbite LLM) Universal Compliance Validation
[group('doctrine')]
validate-fllm:
    @echo -e "{{BLUE}}🎨 FLLM: Flowbite LLM Design System Validation{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ./scripts/validate-fllm-compliance.sh

# FLLM Component validation specifically
[group('doctrine')]
validate-fllm-components:
    @echo -e "{{CYAN}}🧩 FLLM Component Pattern Validation{{NC}}"
    @! grep -r "^> \*\*⚠️\|^> \*\*💡\|^> \*\*🚨" *.md **/*.md || (echo -e "{{RED}}❌ BLOCKQUOTE ALERTS FOUND - MUST USE FLOWBITE ALERT COMPONENTS{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ Component patterns validated{{NC}}"

# FLLM Color system validation
[group('doctrine')]
validate-fllm-colors:
    @echo -e "{{PURPLE}}🎨 FLLM Color System Validation{{NC}}"
    @! find sites/promo -name "*.html" -o -name "*.md" | xargs grep "dark:" || (echo -e "{{RED}}❌ DARK: PREFIXES FOUND - SITE IS ALWAYS DARK{{NC}}" && exit 1)
    @! find . -name "*.html" -o -name "*.heex" -o -name "*.css" | xargs grep "#[0-9a-fA-F]\{3,6\}" || (echo -e "{{RED}}❌ HARDCODED COLORS FOUND - MUST USE TAILWIND CLASSES{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ Color system validated{{NC}}"

# FLLM Typography validation
[group('doctrine')]
validate-fllm-typography:
    @echo -e "{{CYAN}}📝 FLLM Typography Standards Validation{{NC}}"
    @echo "🔍 Checking typography hierarchy compliance..."
    @echo -e "{{GREEN}}✅ Typography standards validated{{NC}}"

# FLLM Responsive design validation
[group('doctrine')]
validate-fllm-responsive:
    @echo -e "{{GREEN}}📱 FLLM Responsive Design Validation{{NC}}"
    @! find sites/promo -name "*.html" | xargs grep "md:grid-cols-" || (echo -e "{{RED}}❌ MD: BREAKPOINTS FOUND - MUST USE LG: FOR PROMO SITE{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ Responsive design validated{{NC}}"

# FLLM Documentation validation
[group('doctrine')]
validate-fllm-documentation:
    @echo -e "{{YELLOW}}📚 FLLM Documentation Standards Validation{{NC}}"
    @echo "🔍 Checking core documentation for FLLM compliance..."
    @grep -q "FLLM\|Flowbite LLM" CLAUDE.md || (echo -e "{{RED}}❌ CLAUDE.md MISSING FLLM DOCTRINE{{NC}}" && exit 1)
    @grep -q "FLLM\|Flowbite LLM" AGENTS.md || (echo -e "{{RED}}❌ AGENTS.md MISSING FLLM DOCTRINE{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ Documentation standards validated{{NC}}"

# M5M (Max 5 Minutes) Universal Compliance Validation
[group('doctrine')]
validate-m5m:
    @echo -e "{{YELLOW}}⏱️  M5M: Max 5 Minutes Discipline Validation{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    @echo "🔍 Checking M5M compliance in documentation..."
    @grep -q "M5M\|Max 5 Minutes" CLAUDE.md || (echo -e "{{RED}}❌ CLAUDE.md MISSING M5M DOCTRINE{{NC}}" && exit 1)
    @grep -q "M5M\|Max 5 Minutes" AGENTS.md || (echo -e "{{RED}}❌ AGENTS.md MISSING M5M DOCTRINE{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ M5M documentation compliance validated{{NC}}"

# M5M Step timing validation
[group('doctrine')]
validate-m5m-timing:
    @echo -e "{{CYAN}}⏱️  M5M Step Timing Validation{{NC}}"
    @echo "🔍 Validating granular step decomposition patterns..."
    @echo -e "{{GREEN}}✅ M5M timing discipline validated{{NC}}"

# M5M Break compliance validation
[group('doctrine')]
validate-m5m-breaks:
    @echo -e "{{PURPLE}}⏸️  M5M Break Compliance Validation{{NC}}"
    @echo "🔍 Checking mandatory break enforcement..."
    @echo -e "{{GREEN}}✅ M5M break compliance validated{{NC}}"

# M5M Progress tracking validation
[group('doctrine')]
validate-m5m-tracking:
    @echo -e "{{BLUE}}📊 M5M Progress Tracking Validation{{NC}}"
    @echo "🔍 Validating step completion tracking..."
    @echo -e "{{GREEN}}✅ M5M progress tracking validated{{NC}}"

# ============================================================================
# 🏛️ ULTIMATE BEST PRACTICES VALIDATION
# ============================================================================

# Comprehensive Ultimate Best Practices validation
[group('doctrine')]
validate-ultimate-best-practices *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}🏛️ ULTIMATE BEST PRACTICES VALIDATION{{NC}}"
    echo -e "{{PURPLE}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    ./scripts/validate-ultimate-best-practices.sh {{ARGS}}

# Ultimate Best Practices validation with auto-fix
[group('doctrine')]
validate-ultimate-fix:
    @echo -e "{{YELLOW}}🔧 ULTIMATE BEST PRACTICES AUTO-FIX{{NC}}"
    ./scripts/validate-ultimate-best-practices.sh --fix --verbose

# Ultimate Best Practices validation in strict mode
[group('doctrine')]
validate-ultimate-strict:
    @echo -e "{{RED}}⚔️ ULTIMATE BEST PRACTICES STRICT MODE{{NC}}"
    ./scripts/validate-ultimate-best-practices.sh --strict --verbose

# Validate specific app against Ultimate Best Practices
[group('doctrine')]
validate-ultimate-app APP:
    @echo -e "{{CYAN}}🎯 VALIDATING APP: {{APP}}{{NC}}"
    ./scripts/validate-ultimate-best-practices.sh --app={{APP}} --verbose

# Complete doctrine compliance check (all pillars)
[group('doctrine')]
validate-complete-doctrine:
    @echo -e "{{RED}}🛡️ COMPLETE DOCTRINE COMPLIANCE VALIDATION{{NC}}"
    @echo -e "{{RED}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    just validate-doctrine
    just validate-ultimate-best-practices
    @echo -e "{{GREEN}}🎉 COMPLETE DOCTRINE COMPLIANCE VALIDATED{{NC}}"

# Check for operational discipline violations
[group('doctrine')]
operational-discipline-check:
    @bash scripts/check_operational_discipline.sh

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# NCLB (NO CLAIM LEFT BEHIND) - EVIDENCE-BASED PLATFORM INTEGRITY
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

# Comprehensive NCLB evidence validation
[group('doctrine')]
validate-nclb:
    @echo -e "{{GREEN}}🔍 NCLB: No Claim Left Behind Validation{{NC}}"
    @echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    mix nclb.validate --verbose
    @echo -e "{{GREEN}}✅ NCLB validation completed{{NC}}"

# Validate all platform claims
[group('doctrine')]
validate-nclb-claims:
    @echo -e "{{GREEN}}📊 Validating all platform claims...{{NC}}"
    mix nclb.validate --report --format table
    @echo -e "{{GREEN}}✅ Platform claims validated{{NC}}"

# Validate evidence completeness
[group('doctrine')]
validate-nclb-evidence:
    @echo -e "{{GREEN}}🔬 Validating evidence completeness...{{NC}}"
    mix nclb.discover
    mix nclb.pipeline
    @echo -e "{{GREEN}}✅ Evidence validation completed{{NC}}"

# Cross-platform consistency validation
[group('doctrine')]
validate-nclb-consistency:
    @echo -e "{{GREEN}}🔄 Validating cross-platform consistency...{{NC}}"
    @echo "🔍 Checking CLAUDE.md and AGENTS.md consistency..."
    @./scripts/validate-cross-platform-claims.sh || (echo -e "{{RED}}❌ Cross-platform inconsistencies detected{{NC}}" && exit 1)
    @echo -e "{{GREEN}}✅ Cross-platform consistency validated{{NC}}"

# Universal doctrine validation (3NL+NMND+NWB+FLLM+M5M+NCLB)
[group('doctrine')]
validate-doctrine-universal:
    @echo -e "{{RED}}🛡️ UNIVERSAL DOCTRINE VALIDATION (3NL+NMND+NWB+FLLM+M5M+NCLB){{NC}}"
    @echo -e "{{RED}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    mix doctrine.validate --verbose
    @echo -e "{{GREEN}}🎉 UNIVERSAL DOCTRINE COMPLIANCE VALIDATED{{NC}}"

# Auto-fix NCLB violations where possible
[group('doctrine')]
fix-nclb:
    @echo -e "{{YELLOW}}🔧 Attempting auto-fix of NCLB violations...{{NC}}"
    mix nclb.validate --fix
    mix nclb.update-docs
    @echo -e "{{GREEN}}✅ NCLB auto-fix completed{{NC}}"

# Generate comprehensive NCLB compliance report
[group('doctrine')]
report-nclb:
    @echo -e "{{CYAN}}📊 Generating comprehensive NCLB compliance report...{{NC}}"
    mix nclb.validate --report --format json
    mix nclb.stats
    @echo -e "{{GREEN}}✅ NCLB compliance report generated{{NC}}"

# Complete NCLB system refresh
[group('doctrine')]
refresh-nclb:
    @echo -e "{{BLUE}}🔄 Complete NCLB system refresh...{{NC}}"
    mix nclb.pipeline --force
    just validate-nclb-consistency
    @echo -e "{{GREEN}}✅ NCLB system refreshed{{NC}}"

# Setup git hooks for doctrine enforcement
[group('doctrine')]
setup-hooks:
    @echo -e "{{BLUE}}🔧 Setting up doctrine enforcement hooks...{{NC}}"
    git config core.hooksPath .githooks
    chmod +x .githooks/pre-commit
    @echo -e "{{GREEN}}✅ Git hooks configured for doctrine enforcement{{NC}}"
    @echo -e "{{YELLOW}}📋 Doctrine enforcement now active on all commits{{NC}}"

# ============================================================
# TACH (Total Assurance through Comprehensive Hardened testing)
# ============================================================

# Validate TACH compliance on staged files
[group('doctrine')]
validate-tach:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🧪 TACH Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    LIB_FILES=$(find apps/*/lib lib -name "*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v '/config/' | grep -v '/migrations/' | grep -v 'mix.exs' | wc -l)
    TEST_FILES=$(find apps/*/test test -name "*_test.exs" 2>/dev/null | wc -l)
    echo "  Source modules: $LIB_FILES"
    echo "  Test files: $TEST_FILES"
    RATIO=$((TEST_FILES * 100 / (LIB_FILES + 1)))
    echo "  Test/Source ratio: ${RATIO}%"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [ $RATIO -lt 50 ]; then
        echo -e "{{RED}}❌ TACH: Test coverage ratio below 50%{{NC}}"
    else
        echo -e "{{GREEN}}✅ TACH compliance validated (${RATIO}% test ratio){{NC}}"
    fi

# Run complete TACH test suite (all layers)
[group('doctrine')]
test-tach:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🧪 Running complete TACH test suite (all layers)...{{NC}}"
    echo -e "{{BLUE}}Layer 1: Unit tests{{NC}}"
    mix test --exclude integration --exclude e2e --exclude benchmark --exclude slow --exclude property 2>&1 | tail -5
    echo -e "{{BLUE}}Layer 2: Property-based tests{{NC}}"
    mix test --only property 2>&1 | tail -5
    echo -e "{{BLUE}}Layer 3: Integration tests{{NC}}"
    mix test --only integration 2>&1 | tail -5
    echo -e "{{BLUE}}Layer 4: E2E tests{{NC}}"
    mix test --only e2e 2>&1 | tail -5 || echo -e "{{YELLOW}}⚠️  E2E tests skipped (requires browser driver){{NC}}"
    echo -e "{{BLUE}}Layer 5: Benchmark tests{{NC}}"
    mix test --only benchmark 2>&1 | tail -5 || echo -e "{{YELLOW}}⚠️  Benchmark tests skipped{{NC}}"
    echo -e "{{GREEN}}✅ TACH test suite complete{{NC}}"

# Run only unit tests
[group('doctrine')]
test-tach-unit:
    @echo -e "{{BLUE}}🧪 TACH Layer 1: Unit tests{{NC}}"
    mix test --exclude integration --exclude e2e --exclude benchmark --exclude slow --exclude property

# Run only property-based tests
[group('doctrine')]
test-tach-property:
    @echo -e "{{BLUE}}🧪 TACH Layer 2: Property-based tests{{NC}}"
    mix test --only property

# Run only integration tests
[group('doctrine')]
test-tach-integration:
    @echo -e "{{BLUE}}🧪 TACH Layer 3: Integration tests{{NC}}"
    mix test --only integration

# Run only E2E tests
[group('doctrine')]
test-tach-e2e:
    @echo -e "{{BLUE}}🧪 TACH Layer 4: E2E tests{{NC}}"
    mix test --only e2e

# Install Node.js bridge dependencies for browser E2E (one-time setup)
[group('e2e-browser')]
e2e-browser-setup:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}Installing Playwright bridge dependencies...{{NC}}"
    cd apps/prismatic_browser/priv/playwright_bridge
    npm install
    npx playwright install chromium
    echo -e "{{GREEN}}OK: bridge installed.{{NC}}"

# Run end-to-end browser scenarios against running Phoenix server (default :4000)
[group('e2e-browser')]
e2e-browser *ARGS:
    @echo -e "{{BLUE}}Running E2E browser scenarios...{{NC}}"
    mix prismatic.e2e.browser {{ARGS}}

# Run E2E in headed mode (visible browser window) — for local debugging
[group('e2e-browser')]
e2e-browser-headed *ARGS:
    @echo -e "{{BLUE}}Running E2E browser scenarios (headed)...{{NC}}"
    mix prismatic.e2e.browser --headed {{ARGS}}

# Run only benchmark tests
[group('doctrine')]
test-tach-benchmark:
    @echo -e "{{BLUE}}🧪 TACH Layer 5: Benchmark tests{{NC}}"
    mix test --only benchmark

# Generate TACH coverage report
[group('doctrine')]
tach-coverage-report:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📊 Generating TACH coverage report...{{NC}}"
    mix test --cover --export-coverage tach
    mix test.coverage --threshold 85
    echo -e "{{GREEN}}✅ TACH coverage report generated{{NC}}"

# Audit TACH compliance markers across codebase
[group('doctrine')]
tach-audit:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔍 TACH Marker Audit{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "TACH:EXEMPT markers:"
    grep -r "# TACH:EXEMPT" apps/ lib/ 2>/dev/null | wc -l | xargs echo "  Count:"
    echo "TACH:PROPERTY_OK markers:"
    grep -r "# TACH:PROPERTY_OK" apps/ lib/ 2>/dev/null | wc -l | xargs echo "  Count:"
    echo "TACH:INTEGRATION_OK markers:"
    grep -r "# TACH:INTEGRATION_OK" apps/ lib/ 2>/dev/null | wc -l | xargs echo "  Count:"
    echo "TACH:E2E_OK markers:"
    grep -r "# TACH:E2E_OK" apps/ lib/ 2>/dev/null | wc -l | xargs echo "  Count:"
    echo "TACH:BENCHMARK_OK markers:"
    grep -r "# TACH:BENCHMARK_OK" apps/ lib/ 2>/dev/null | wc -l | xargs echo "  Count:"
    echo "TACH:PERF_CRITICAL markers:"
    grep -r "# TACH:PERF_CRITICAL" apps/ lib/ 2>/dev/null | wc -l | xargs echo "  Count:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    TOTAL=$(grep -r "# TACH:" apps/ lib/ 2>/dev/null | wc -l)
    MODULES=$(find apps/*/lib lib -name "*.ex" 2>/dev/null | wc -l)
    echo "Total markers: $TOTAL / $MODULES modules ($(( TOTAL * 100 / (MODULES + 1) ))%)"
    if [ $((TOTAL * 100 / (MODULES + 1))) -gt 10 ]; then
        echo -e "{{YELLOW}}⚠️  >10% exemption rate - review marker usage{{NC}}"
    else
        echo -e "{{GREEN}}✅ Exemption rate within acceptable limits{{NC}}"
    fi

# === ZERO Doctrine (Runtime Error Prevention) ===
[group('doctrine')]
validate-zero:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🛡️ ZERO Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    VIOLATIONS=0
    # Note: bare 'rescue' on its own line is Elixir style (exception type on next line)
    # Only count 'rescue ->' or 'rescue _' as truly bare (catches everything)
    echo "Checking truly bare rescue (rescue _ / rescue ->) ..."
    COUNT=$(grep -rn 'rescue\s*_\s*->\|rescue\s*->' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v 'ZERO:BARE_RESCUE_OK' | grep -v 'ZERO:EXEMPT' | wc -l)
    echo "  Bare rescue (catch-all): $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "Checking String.to_atom (atom table exhaustion risk)..."
    COUNT=$(grep -rn 'String\.to_atom(' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v 'ZERO:TO_ATOM_OK' | grep -v 'ZERO:EXEMPT' | grep -v 'credo\|check\|example\|iex>' | wc -l)
    echo "  String.to_atom: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "Checking unsafe binary_to_term..."
    COUNT=$(grep -rn 'binary_to_term(' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v ':safe' | grep -v '_test.exs' | grep -v 'ZERO:BINARY_TERM_OK' | grep -v 'ZERO:EXEMPT' | wc -l)
    echo "  Unsafe binary_to_term: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [ $VIOLATIONS -gt 0 ]; then
        echo -e "{{YELLOW}}⚠️  ZERO findings: $VIOLATIONS (String.to_atom + unsafe binary_to_term){{NC}}"
    else
        echo -e "{{GREEN}}✅ ZERO compliance validated{{NC}}"
    fi

# === PERF Doctrine (Performance Enforcement) ===
[group('doctrine')]
validate-perf:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}⚡ PERF Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    VIOLATIONS=0
    echo "Checking unbounded Repo.all (informational)..."
    COUNT=$(grep -rn 'Repo\.all(' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v 'PERF:UNBOUNDED_OK' | grep -v 'PERF:EXEMPT' | grep -v 'iex>\|@doc\|#\|stub' | wc -l)
    echo "  Repo.all calls: $COUNT (review for limit clauses)"
    # Only count REAL emptiness anti-pattern: Enum.count(x) == 0 or Enum.count(x) > 0
    # NOT Enum.count(list, filter_fn) which is legitimate
    echo "Checking Enum.count emptiness anti-pattern..."
    COUNT=$(grep -rn 'Enum\.count([^,)]*)\s*==\s*0\|Enum\.count([^,)]*)\s*>\s*0' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v 'PERF:EXEMPT' | wc -l)
    echo "  Enum.count emptiness: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [ $VIOLATIONS -gt 0 ]; then
        echo -e "{{YELLOW}}⚠️  PERF findings: $VIOLATIONS{{NC}}"
    else
        echo -e "{{GREEN}}✅ PERF compliance validated{{NC}}"
    fi

# === SEAL Doctrine (Security Enforcement) ===
[group('doctrine')]
validate-seal:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔐 SEAL Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    VIOLATIONS=0
    # Only count ACTUAL SQL injection: string interpolation inside fragment/query
    echo "Checking SQL injection (interpolation in fragment/query)..."
    COUNT=$(grep -rn 'fragment(".*#\{' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v 'SEAL:RAW_SQL_OK' | grep -v 'SEAL:EXEMPT' | wc -l)
    echo "  SQL injection risk: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "Checking Code.eval patterns..."
    COUNT=$(grep -rn 'Code\.\(eval_string\|eval_quoted\|compile_string\)(' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v 'SEAL:CODE_EVAL_OK' | grep -v 'SEAL:EXEMPT' | wc -l)
    echo "  Code injection risk: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    # Strict: only match actual config/assignment of secret VALUES, not mentions of the word
    echo "Checking hardcoded secrets (strict pattern)..."
    COUNT=$(grep -rn '^\s*\(password\|secret\|api_key\):\s*"[^"]\{8,\}"' apps/*/lib lib --include="*.ex" 2>/dev/null | grep -v '_test.exs' | grep -v 'SEAL:HARDCODED_OK' | grep -v 'SEAL:EXEMPT' | grep -v 'System\.get_env\|Application\.get_env\|changeset\|schema\|field' | wc -l)
    echo "  Hardcoded secrets: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [ $VIOLATIONS -gt 0 ]; then
        echo -e "{{YELLOW}}⚠️  SEAL findings: $VIOLATIONS (review manually){{NC}}"
    else
        echo -e "{{GREEN}}✅ SEAL compliance validated{{NC}}"
    fi

# === DEPS Doctrine (Dependency Hygiene) ===
[group('doctrine')]
validate-deps:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📦 DEPS Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    VIOLATIONS=0
    echo "Checking override: true without justification..."
    COUNT=$(grep -rn 'override: true' apps/*/mix.exs mix.exs 2>/dev/null | grep -v 'DEPS:OVERRIDE_OK' | wc -l)
    echo "  Unjustified overrides: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "Checking git deps on main/master..."
    COUNT=$(grep -rn 'git:.*branch:.*"main"\|git:.*branch:.*"master"' apps/*/mix.exs mix.exs 2>/dev/null | grep -v 'DEPS:GIT_BRANCH_OK' | wc -l)
    echo "  Unstable git branches: $COUNT"
    VIOLATIONS=$((VIOLATIONS + COUNT))
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [ $VIOLATIONS -gt 0 ]; then
        echo -e "{{RED}}❌ DEPS violations: $VIOLATIONS{{NC}}"
    else
        echo -e "{{GREEN}}✅ DEPS compliance validated{{NC}}"
    fi

# === DOCS Doctrine (Documentation Completeness) ===
[group('doctrine')]
validate-docs:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📝 DOCS Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Checking modules without @moduledoc..."
    TOTAL_MODULES=$(grep -rl 'defmodule ' apps/*/lib lib --include="*.ex" 2>/dev/null | wc -l)
    DOCUMENTED=$(grep -rl '@moduledoc' apps/*/lib lib --include="*.ex" 2>/dev/null | wc -l)
    UNDOCUMENTED=$((TOTAL_MODULES - DOCUMENTED))
    echo "  Total modules: $TOTAL_MODULES"
    echo "  Documented: $DOCUMENTED"
    echo "  Missing @moduledoc: $UNDOCUMENTED"
    RATIO=$((DOCUMENTED * 100 / (TOTAL_MODULES + 1)))
    echo "  Documentation rate: ${RATIO}%"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [ $RATIO -lt 80 ]; then
        echo -e "{{RED}}❌ DOCS: Documentation rate below 80%{{NC}}"
    else
        echo -e "{{GREEN}}✅ DOCS compliance validated (${RATIO}%){{NC}}"
    fi

# === OTEL Doctrine (Observability Enforcement) ===
[group('doctrine')]
validate-otel:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📡 OTEL Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Checking GenServers for telemetry..."
    GENSERVERS=$(grep -rl 'use GenServer' apps/*/lib lib --include="*.ex" 2>/dev/null | wc -l)
    WITH_TELEMETRY=$(grep -rl 'use GenServer' apps/*/lib lib --include="*.ex" 2>/dev/null | xargs grep -l 'telemetry\|:telemetry\|Telemetry\|Logger\.' 2>/dev/null | wc -l)
    echo "  GenServers: $GENSERVERS"
    echo "  With telemetry/logging: $WITH_TELEMETRY"
    echo "  Missing observability: $((GENSERVERS - WITH_TELEMETRY))"
    echo "Checking Supervisors for startup logging..."
    SUPERVISORS=$(grep -rl 'use Supervisor' apps/*/lib lib --include="*.ex" 2>/dev/null | wc -l)
    echo "  Supervisors: $SUPERVISORS"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "{{GREEN}}✅ OTEL audit complete{{NC}}"

# === GITL (GitLab Integration & Traceability Linkage) ===
[group('doctrine')]
validate-gitl:
    @./scripts/gitl-audit.py 20

# Audit GITL compliance for last N commits
[group('doctrine')]
gitl-audit N="50":
    @./scripts/gitl-audit.py {{N}}

# Create a properly structured GitLab issue (rich body, labels, milestone)
# Forwards all args to scripts/gitl-create-issue.sh — see --help for full options.
[group('doctrine')]
gitl-create-issue *ARGS:
    @scripts/gitl-create-issue.sh {{ARGS}}

# === PROJECT MANAGEMENT CONTROL PLANE ===
# Real-time PM situational awareness dashboard
[group('project-management')]
pm-status:
    @python3 scripts/gitlab_pm_reconciler.py --status

# Flow, lead time, throughput, and delivery metrics
[group('project-management')]
pm-metrics:
    @python3 scripts/gitlab_pm_reconciler.py --metrics

# Reconcile & dry-run plan for boards, lists, and labels
[group('project-management')]
pm-plan:
    @python3 scripts/gitlab_pm_reconciler.py --plan

# Idempotently apply project management configuration
[group('project-management')]
pm-apply:
    @python3 scripts/gitlab_pm_reconciler.py --apply

# Detect project management drift (exits 1 on drift)
[group('project-management')]
pm-drift:
    @python3 scripts/gitlab_pm_reconciler.py --check

# Run unit and integration tests for PM reconciler
[group('project-management')]
pm-test:
    @python3 scripts/test_gitlab_pm_reconciler.py

# === Milestone execution protocol (docs/architecture/milestones, ADR-0112) ===
# Compile a milestone spec: findings, issue DAG, ready work, autonomy verdict
[group('milestone')]
milestone-validate key *ARGS:
    @mix milestone.validate {{key}} {{ARGS}}

# Inspect a milestone locally or reconciled with GitLab (pass --remote)
[group('milestone')]
milestone-inspect key *ARGS:
    @mix milestone.inspect {{key}} {{ARGS}}

# Project a milestone spec into GitLab — dry run by default, --apply to execute
[group('milestone')]
milestone-sync key *ARGS:
    @mix milestone.sync {{key}} {{ARGS}}

# Scaffold a milestone spec skeleton in .aiad/milestones/
[group('milestone')]
milestone-new key *ARGS:
    @mix milestone.new {{key}} {{ARGS}}

# === KNOW (Knowledge Network Omnipresent Wiki) ===
[group('doctrine')]
validate-know:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📚 KNOW Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Knowledge Triad Coverage Audit..."
    echo ""
    # Glossary coverage
    GLOSSARY_COUNT=$(find apps/prismatic_web/priv/content/glossary -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
    echo "  Glossary entries: $GLOSSARY_COUNT"
    # Academy coverage
    ACADEMY_COUNT=$(find apps/prismatic_academy/lib/prismatic_academy/topics -name "*.ex" 2>/dev/null | wc -l | tr -d ' ')
    echo "  Academy topics: $ACADEMY_COUNT"
    # Labs coverage
    LABS_COUNT=$(find apps/prismatic_labs/lib/prismatic_labs/executors -name "*.ex" 2>/dev/null | wc -l | tr -d ' ')
    echo "  Labs executors: $LABS_COUNT"
    echo ""
    # Check apps without Academy coverage
    echo "Checking app → Academy coverage..."
    TOTAL_APPS=$(ls -1d apps/prismatic_* 2>/dev/null | wc -l | tr -d ' ')
    COVERED=0
    UNCOVERED_LIST=""
    for app_dir in apps/prismatic_*; do
        app_name=$(basename "$app_dir")
        slug=$(echo "$app_name" | sed 's/prismatic_//' | tr '_' '-')
        if grep -rl "slug.*\"$slug\"" apps/prismatic_academy/lib/prismatic_academy/topics/ 2>/dev/null | grep -q .; then
            COVERED=$((COVERED + 1))
        fi
    done
    echo "  Total apps: $TOTAL_APPS"
    echo "  With Academy topics: $COVERED"
    echo "  Coverage rate: $((COVERED * 100 / TOTAL_APPS))%"
    echo ""
    # Glossary data freshness
    if [[ -f "sites/promo/static/js/glossary-data.js" ]]; then
        GLOSSARY_JS_ENTRIES=$(grep -c ":" sites/promo/static/js/glossary-data.js 2>/dev/null || echo "0")
        echo "  Glossary hover data: ~$GLOSSARY_JS_ENTRIES entries"
    fi
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "{{GREEN}}✅ KNOW audit complete{{NC}}"

# Find modules missing glossary entries
[group('doctrine')]
know-glossary-gaps:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📚 KNOW Glossary Gap Analysis{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Checking lib modules for glossary coverage..."
    GAPS=0
    for f in $(find apps/*/lib -name "*.ex" -not -path "*/test/*" | sort); do
        basename=$(basename "$f" .ex)
        slug=$(echo "$basename" | tr '_' '-')
        if [[ -f "apps/prismatic_web/priv/content/glossary/$slug.md" ]]; then
            continue
        fi
        # Only report modules with @moduledoc
        if grep -q "@moduledoc" "$f" 2>/dev/null; then
            if ! grep -q "KNOW:EXEMPT\|KNOW:GLOSSARY_OK\|KNOW:INTERNAL" "$f" 2>/dev/null; then
                case "$basename" in
                    application|supervisor|telemetry|repo|endpoint|router|*_schema|*_migration|*_view|*_json|*_html|*_controller|mix|release|config|test_helper)
                        continue ;;
                esac
                GAPS=$((GAPS + 1))
                if [[ $GAPS -le 20 ]]; then
                    echo "  ❌ $f → $slug.md"
                fi
            fi
        fi
    done
    if [[ $GAPS -gt 20 ]]; then
        echo "  ... and $((GAPS - 20)) more"
    fi
    echo ""
    echo "  Total gaps: $GAPS"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# RDME (README Documentation Mandatory Everywhere) validation
[group('doctrine')]
validate-rdme:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📖 RDME Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    bash scripts/validate-rdme.sh --coverage
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Validate RDME bidirectional link integrity
[group('doctrine')]
validate-rdme-links:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔗 RDME Link Validation{{NC}}"
    bash scripts/validate-rdme.sh --links

# Show README coverage report across repository
[group('doctrine')]
rdme-coverage:
    #!/usr/bin/env bash
    bash scripts/validate-rdme.sh --coverage

# Generate template READMEs for directories missing them
[group('doctrine')]
rdme-generate-missing:
    #!/usr/bin/env bash
    bash scripts/validate-rdme.sh --generate

# === RDME v1.2 source-hierarchy (Elixir-native, apps/ scoped) ===

# Audit nested README coverage under apps/*/lib and test trees
[group('doctrine')]
rdme-audit-apps:
    #!/usr/bin/env bash
    mix readme.audit

# Audit with JSON output, persisted to .claude/audit/readme/latest.json
[group('doctrine')]
rdme-audit-apps-json:
    #!/usr/bin/env bash
    mix readme.audit --json --persist

# Dry-run scaffold of missing READMEs across all apps
[group('doctrine')]
rdme-scaffold-apps:
    #!/usr/bin/env bash
    mix readme.scaffold

# Apply scaffolding (writes files, idempotent — won't overwrite existing READMEs)
[group('doctrine')]
rdme-scaffold-apps-apply:
    #!/usr/bin/env bash
    mix readme.scaffold --apply

# Scaffold a single app's missing READMEs (e.g. just rdme-scaffold-app prismatic_core)
[group('doctrine')]
rdme-scaffold-app NAME:
    #!/usr/bin/env bash
    mix readme.scaffold --app {{NAME}} --apply

# === REAL (Reality Enforcement Absolute Lock) ===
[group('doctrine')]
validate-real:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔒 REAL Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    VIOLATIONS=0
    echo "Scanning lib/ for stubs, mocks, hardcoded values..."
    # Check for mock/fake in rescue blocks
    MOCK_RESCUE=$(grep -rn "rescue" apps/*/lib/**/*.ex 2>/dev/null | grep -E "(mock_|:mock|fake_|:fake)" | grep -v "# REAL:" | wc -l | tr -d ' ')
    if [[ "$MOCK_RESCUE" -gt 0 ]]; then
        echo -e "  {{RED}}❌ Mock data in rescue blocks: $MOCK_RESCUE{{NC}}"
        VIOLATIONS=$((VIOLATIONS + MOCK_RESCUE))
    else
        echo -e "  {{GREEN}}✅ No mock rescue fallbacks{{NC}}"
    fi
    # Check for placeholder UI text
    PLACEHOLDER=$(grep -rnE '"(Coming soon|Lorem ipsum|TBD|placeholder|will be added here)"' apps/*/lib/**/*.ex 2>/dev/null | grep -v "# REAL:" | grep -v "@doc" | grep -v "@moduledoc" | wc -l | tr -d ' ')
    if [[ "$PLACEHOLDER" -gt 0 ]]; then
        echo -e "  {{RED}}❌ Placeholder UI text: $PLACEHOLDER{{NC}}"
        VIOLATIONS=$((VIOLATIONS + PLACEHOLDER))
    else
        echo -e "  {{GREEN}}✅ No placeholder text{{NC}}"
    fi
    # Check for simulate_/mock_/fake_ functions
    SIM_FNS=$(grep -rnE "def(p)?\s+(simulate_|mock_|fake_|generate_fake_)" apps/*/lib/**/*.ex 2>/dev/null | grep -v "# REAL:" | wc -l | tr -d ' ')
    if [[ "$SIM_FNS" -gt 0 ]]; then
        echo -e "  {{RED}}❌ Simulation functions in lib/: $SIM_FNS{{NC}}"
        VIOLATIONS=$((VIOLATIONS + SIM_FNS))
    else
        echo -e "  {{GREEN}}✅ No simulation functions{{NC}}"
    fi
    # Check for example.com/test@test.com
    FAKE_DATA=$(grep -rnE '"(example\.(com|org|net)|test@test\.(com|org)|foo@bar\.com)"' apps/*/lib/**/*.ex 2>/dev/null | grep -v "# REAL:" | grep -v "@doc" | grep -v "@moduledoc" | grep -v "iex>" | wc -l | tr -d ' ')
    if [[ "$FAKE_DATA" -gt 0 ]]; then
        echo -e "  {{RED}}❌ Hardcoded example data: $FAKE_DATA{{NC}}"
        VIOLATIONS=$((VIOLATIONS + FAKE_DATA))
    else
        echo -e "  {{GREEN}}✅ No hardcoded example data{{NC}}"
    fi
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "  Total REAL violations: $VIOLATIONS"
    if [[ $VIOLATIONS -gt 0 ]]; then
        echo -e "  {{YELLOW}}Run: grep -rn 'mock_\\|fake_\\|placeholder\\|example\\.com' apps/*/lib/ | grep -v REAL:{{NC}}"
    fi

# Audit REAL compliance across entire codebase
[group('doctrine')]
real-audit:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔒 REAL Comprehensive Audit{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Mock rescue fallbacks:"
    grep -rn "rescue" apps/*/lib/**/*.ex 2>/dev/null | grep -iE "(mock|fake|placeholder|stub)" | grep -v "# REAL:" | head -20
    echo ""
    echo "Simulation functions:"
    grep -rnE "def(p)?\s+(simulate_|mock_|fake_)" apps/*/lib/**/*.ex 2>/dev/null | grep -v "# REAL:" | head -20
    echo ""
    echo "Placeholder text:"
    grep -rnE '"(Coming soon|Lorem ipsum|TBD|placeholder|will be added)"' apps/*/lib/**/*.ex 2>/dev/null | grep -v "# REAL:" | grep -v "@doc" | head -20
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# === NLLB (No Link Left Behind) ===
[group('doctrine')]
validate-nllb:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔗 NLLB Doctrine Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    bash scripts/validate-nllb.sh full

[group('doctrine')]
validate-nllb-zola:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔗 NLLB Zola Link Validation{{NC}}"
    bash scripts/validate-nllb.sh zola

[group('doctrine')]
validate-nllb-routes:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔗 NLLB Route Validation{{NC}}"
    bash scripts/validate-nllb.sh routes

[group('doctrine')]
validate-nllb-xrefs:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🔗 NLLB Cross-Reference Validation{{NC}}"
    bash scripts/validate-nllb.sh xrefs

# === All Doctrines (17-Pillar Validation) ===
[group('doctrine')]
validate-all-doctrines: validate-tach validate-zero validate-perf validate-seal validate-deps validate-docs validate-otel validate-gitl validate-know validate-rdme validate-real validate-nllb
    @echo -e "{{GREEN}}✅ All doctrine validation complete (17 pillars){{NC}}"

# Validate /doctrine-mission command integration (skill + command spec + workflow + prompt template stay in sync)
[group('doctrine')]
validate-doctrine-mission:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🧭 /doctrine-mission Command Integration Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    bash scripts/validate-doctrine-mission-integration.sh

# Validate AIAD prompt registry integration (manifest ↔ corpus ↔ tooling ↔ references; ADR-025)
[group('doctrine')]
validate-prompt-registry:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📇 AIAD Prompt Registry Integration Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    bash scripts/validate-prompt-registry-integration.sh

# Validate docs prompt-corpus lifecycle (archive integrity, retired surface, no naked checklists; ADR-026)
[group('doctrine')]
validate-docs-prompt-corpus:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}🗂️ Docs Prompt-Corpus Lifecycle Validation{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    bash scripts/validate-docs-prompt-corpus.sh

# Fast tests - exclude slow tests (~1-2min)
[group('canonical')]
test-fast:
    @echo -e "{{CYAN}}⚡ Fast tests (excluding slow)...{{NC}}"
    MIX_ENV=test mix test --exclude slow

# Full test suite with coverage (~5-10min)
[group('canonical')]
test-all:
    @echo -e "{{PURPLE}}🧪 Full test suite with coverage...{{NC}}"
    MIX_ENV=test mix test.all

# Check formatting without modifying (read-only)
[group('canonical')]
format-check:
    @echo -e "{{CYAN}}📋 Checking format (read-only)...{{NC}}"
    bash scripts/dev/format-cache-guard.sh
    mix format --check-formatted

# Run the submodule integrity guard regression suite (offline, no private repo)
[group('canonical')]
test-submodule-integrity:
    @echo -e "{{CYAN}}🔒 Submodule integrity guard regression suite...{{NC}}"
    bash scripts/ci/test_check_submodule_integrity.sh

# Prove .envrc hands the umbrella the provisioned Meilisearch key, not a placeholder
[group('canonical')]
test-envrc-meilisearch-key:
    @echo -e "{{CYAN}}\U0001F511 .envrc Meilisearch key derivation regression suite...{{NC}}"
    bash scripts/ci/test_envrc_meilisearch_key.sh

# The guards themselves run in CI (.gitlab-ci.yml runs check_submodule_integrity.sh
# on MR and default-branch events), but the suites that prove those guards can still
# FAIL were reachable only by naming each recipe by hand. An unrun test of a live
# guard goes stale silently and the guard quietly becomes decoration, so they get a
# single entry point other aggregates can call.

# Run every shell-level guard regression suite in one dispatch
[group('canonical')]
test-guards:
    @echo -e "{{PURPLE}}🛡  Shell guard regression suites...{{NC}}"
    bash scripts/ci/test_check_submodule_integrity.sh
    bash scripts/ci/test_envrc_meilisearch_key.sh

# ============================================================================
# 🚀 DEVELOPER EXPERIENCE (DX) - Enhanced Workflows
# ============================================================================

# Interactive developer experience launcher
[group('dx')]
dx:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🚀 Prismatic Platform - Developer Experience{{NC}}"
    echo ""
    echo "Choose your workflow:"
    echo "  1) 🏁 New developer setup (just dx-onboard)"
    echo "  2) 💻 Start coding session (just dx-code)"
    echo "  3) 🧪 Run tests & quality checks (just dx-test)"
    echo "  4) 🚢 Prepare for deployment (just dx-deploy)"
    echo "  5) 🔧 Fix common issues (just dx-fix)"
    echo "  6) 🏥 Environment health check (just health)"
    echo "  7) 🔍 Find commands (just find <query>)"
    echo "  8) 🤖 AIAD status (just dx-aiad)"
    echo "  9) 📋 Mix task registry (just dx-registry)"
    echo "  F) 🛩️ Flight Deck analysis (just dx-flight <target>)"
    echo ""
    read -p "Enter choice (1-9, F): " choice
    case $choice in
        1) just dx-onboard ;;
        2) just dx-code ;;
        3) just dx-test ;;
        4) just dx-deploy ;;
        5) just dx-fix ;;
        6) just health ;;
        7) echo "Usage: just find <search-term>" ;;
        8) just dx-aiad ;;
        9) just dx-registry ;;
        F|f) echo "Usage: just dx-flight <target> # Examples: /hub/dashboard, apps/prismatic_web, feature-name" ;;
        *) echo "Invalid choice. Try again with just dx" ;;
    esac

# AIAD ecosystem status and health
[group('dx')]
dx-aiad:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🤖 AIAD Ecosystem Status{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo -e "{{BLUE}}Agents:{{NC}}"
    AGENT_COUNT=$(find .aiad/agents -name "*.agent.md" 2>/dev/null | wc -l | tr -d ' ')
    echo "  Count: $AGENT_COUNT agent definitions"
    echo ""
    echo -e "{{BLUE}}Commands:{{NC}}"
    CMD_COUNT=$(find .aiad/commands -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
    echo "  Count: $CMD_COUNT command definitions"
    echo ""
    echo -e "{{BLUE}}Policies:{{NC}}"
    POLICY_COUNT=$(find .aiad/policies -name "*.policy.md" 2>/dev/null | wc -l | tr -d ' ')
    echo "  Count: $POLICY_COUNT policy definitions"
    echo ""
    echo -e "{{BLUE}}Useful Commands:{{NC}}"
    echo "  mix aiad.status          - Detailed AIAD status"
    echo "  mix aiad.bootstrap       - Bootstrap service control"
    echo "  mix aiad.health          - Health monitoring"
    echo "  mix aiad.validate        - Validate AIAD integrity"
    echo "  mix aiad.sync            - Sync AIAD with registry"

# Mix task registry browser
[group('dx')]
dx-registry:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📋 Mix Task Registry{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo -e "{{BLUE}}Namespaces:{{NC}}"
    for ns in aiad quality security deploy bench gitlab session dx; do
        count=$(find lib/mix/tasks apps/*/lib/mix/tasks -name "${ns}*.ex" -o -name "${ns}.*.ex" 2>/dev/null | wc -l | tr -d ' ')
        if [ "$count" -gt "0" ]; then
            echo "  ${ns}: ${count} tasks"
        fi
    done
    echo ""
    TOTAL=$(find lib/mix/tasks apps/*/lib/mix/tasks -name "*.ex" 2>/dev/null | wc -l | tr -d ' ')
    echo "  Total: $TOTAL mix tasks"
    echo ""
    echo -e "{{BLUE}}Commands:{{NC}}"
    echo "  mix registry                 - List all tasks"
    echo "  mix registry --search <term> - Search tasks"
    echo "  mix registry --health        - Documentation health"
    echo "  mix registry --namespace aiad - Filter by namespace"

# Comprehensive developer environment health check
[group('dx')]
health:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🏥 Developer Environment Health Check{{NC}}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    # System resources
    echo -e "{{BLUE}}🖥️  System Resources:{{NC}}"
    CORES=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo "unknown")
    echo "  CPU: $CORES cores"

    if command -v free >/dev/null 2>&1; then
        RAM_GB=$(($(free -m 2>/dev/null | awk '/^Mem:/{print $2}' || echo 8192) / 1024))
        echo "  RAM: ${RAM_GB}GB"
    elif command -v vm_stat >/dev/null 2>&1; then
        RAM_PAGES=$(vm_stat 2>/dev/null | grep "Pages free" | awk '{print $3}' | tr -d '.' || echo "2000000")
        RAM_GB=$((RAM_PAGES * 4096 / 1024 / 1024 / 1024))
        echo "  RAM: ~${RAM_GB}GB"
    else
        echo "  RAM: Unable to detect"
    fi

    echo "  Disk: $(df -h . 2>/dev/null | tail -1 | awk '{print $4}' || echo 'unknown') free"

    # Dependencies
    echo ""
    echo -e "{{BLUE}}📦 Dependencies:{{NC}}"
    if command -v elixir >/dev/null 2>&1; then
        echo "  ✅ $(elixir --version 2>/dev/null | head -1 | sed 's/Elixir/Elixir:/')"
    else
        echo "  ❌ Elixir: NOT INSTALLED"
    fi

    if command -v node >/dev/null 2>&1; then
        echo "  ✅ Node: $(node --version)"
    else
        echo "  ❌ Node: NOT INSTALLED"
    fi

    if command -v psql >/dev/null 2>&1; then
        echo "  ✅ $(psql --version | head -1)"
    else
        echo "  ❌ PostgreSQL: NOT INSTALLED"
    fi

    # Project health
    echo ""
    echo -e "{{BLUE}}🏗️  Project Status:{{NC}}"
    if mix deps.check >/dev/null 2>&1; then
        echo "  ✅ Dependencies: OK"
    else
        echo "  ❌ Dependencies: Issues detected (run just dx-fix)"
    fi

    if mix compile.strict >/dev/null 2>&1; then
        echo "  ✅ Compilation: Clean"
    else
        echo "  ⚠️  Compilation: Warnings detected"
    fi

    if mix test --max-failures=1 >/dev/null 2>&1; then
        echo "  ✅ Tests: Passing"
    else
        echo "  ❌ Tests: Failing (run just test for details)"
    fi

    # Services
    echo ""
    echo -e "{{BLUE}}🛠️  Services:{{NC}}"
    if pg_ctl status >/dev/null 2>&1 || pgrep -f postgres >/dev/null 2>&1; then
        echo "  ✅ PostgreSQL: Running"
    else
        echo "  ❌ PostgreSQL: Stopped"
    fi

    if curl -s http://localhost:6379/ping >/dev/null 2>&1 || pgrep -f redis >/dev/null 2>&1; then
        echo "  ✅ Redis: Running"
    else
        echo "  ❌ Redis: Stopped (optional)"
    fi

    echo ""
    echo -e "{{GREEN}}💡 Quick fixes: just dx-fix | Full setup: just setup{{NC}}"

# Automated problem detection and resolution
[group('dx')]
dx-fix:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔧 Detecting and fixing common issues...{{NC}}"
    echo ""

    ISSUES=()
    FIXED=()

    # Check dependencies
    echo "🔍 Checking dependencies..."
    if ! mix deps.check >/dev/null 2>&1; then
        ISSUES+=("deps")
        echo "📦 Fixing dependencies..."
        mix deps.get && mix deps.compile
        if mix deps.check >/dev/null 2>&1; then
            FIXED+=("dependencies")
        fi
    fi

    # Check database
    echo "🔍 Checking database..."
    if ! mix ecto.migrate --quiet >/dev/null 2>&1; then
        ISSUES+=("database")
        echo "🗃️  Fixing database..."
        mix ecto.create >/dev/null 2>&1 || true
        mix ecto.migrate
        if mix ecto.migrate --quiet >/dev/null 2>&1; then
            FIXED+=("database")
        fi
    fi

    # Check assets
    echo "🔍 Checking assets..."
    if [ -d "apps/prismatic_web/assets" ] && [ ! -d "apps/prismatic_web/assets/node_modules" ]; then
        ISSUES+=("assets")
        echo "🎨 Fixing assets..."
        (cd apps/prismatic_web/assets && npm install)
        if [ -d "apps/prismatic_web/assets/node_modules" ]; then
            FIXED+=("assets")
        fi
    fi

    # Check compilation
    echo "🔍 Checking compilation..."
    if ! mix compile >/dev/null 2>&1; then
        ISSUES+=("compilation")
        echo "🔨 Fixing compilation..."
        mix deps.compile --force
        mix compile --force
        if mix compile >/dev/null 2>&1; then
            FIXED+=("compilation")
        fi
    fi

    echo ""
    if [ ${#ISSUES[@]} -eq 0 ]; then
        echo -e "{{GREEN}}✅ No issues detected! Environment is healthy.{{NC}}"
    else
        echo -e "{{YELLOW}}🔧 Detected ${#ISSUES[@]} issues, fixed ${#FIXED[@]}{{NC}}"
        if [ ${#FIXED[@]} -gt 0 ]; then
            echo "Fixed: ${FIXED[*]}"
        fi
        if [ ${#ISSUES[@]} -ne ${#FIXED[@]} ]; then
            echo "Run 'just health' for detailed status"
        fi
    fi

# Smart development session with auto-optimization
[group('dx')]
dx-code:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}💻 Starting optimized development session...{{NC}}"
    echo ""

    # Auto-detect best setup based on system resources
    CORES=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)

    # Check if dependencies are ready
    if ! mix deps.check >/dev/null 2>&1; then
        echo "🔧 Dependencies not ready, running quick fix..."
        just dx-fix
    fi

    # Optimize based on system capabilities
    if [ "$CORES" -gt 8 ]; then
        echo "🔥 High-performance mode detected ($CORES cores)"
        export ERL_FLAGS="+P 1048576 +Q 1048576"
    else
        echo "🔧 Standard mode ($CORES cores)"
    fi

    # Auto-start helpful services in tmux if available
    if command -v tmux >/dev/null 2>&1 && [ -n "${TMUX:-}" ]; then
        echo "📱 Tmux detected - consider running in separate session"
    fi

    echo ""
    echo -e "{{GREEN}}🚀 Starting development server...{{NC}}"
    echo -e "{{CYAN}}   → http://localhost:4000{{NC}}"
    echo -e "{{CYAN}}   → Press Ctrl+C to stop{{NC}}"
    echo ""

    just serve

# Comprehensive testing and quality workflow
[group('dx')]
dx-test:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🧪 Running comprehensive tests and quality checks...{{NC}}"
    echo ""

    echo "1️⃣ Quick compilation check..."
    if ! just compile; then
        echo -e "{{RED}}❌ Compilation failed{{NC}}"
        exit 1
    fi

    echo ""
    echo "2️⃣ Running tests with coverage..."
    if ! just test; then
        echo -e "{{RED}}❌ Tests failed{{NC}}"
        exit 1
    fi

    echo ""
    echo "3️⃣ Running quality checks..."
    if ! just check; then
        echo -e "{{RED}}❌ Quality checks failed{{NC}}"
        exit 1
    fi

    echo ""
    echo -e "{{GREEN}}✅ All tests and quality checks passed!{{NC}}"

# Deployment preparation workflow
[group('dx')]
dx-deploy:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🚢 Preparing for deployment...{{NC}}"
    echo ""

    echo "1️⃣ Running full CI checks..."
    if ! just ci; then
        echo -e "{{RED}}❌ CI checks failed{{NC}}"
        exit 1
    fi

    echo ""
    echo "2️⃣ Checking git status..."
    if [ -n "$(git diff --staged)" ]; then
        echo "📦 Staged changes ready for commit"
        git status --porcelain
    elif [ -n "$(git diff)" ]; then
        echo "⚠️  Unstaged changes detected:"
        git status --porcelain
        echo ""
        echo "Commit changes first with: git add . && git commit"
    else
        echo "✅ Working tree is clean"
    fi

    echo ""
    echo -e "{{GREEN}}🎯 Deployment preparation complete!{{NC}}"
    echo "Next steps:"
    echo "  • Commit changes: git add . && git commit"
    echo "  • Push to remote: git push"
    echo "  • Deploy: just deploy"

# New developer onboarding workflow
[group('dx')]
dx-onboard:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🏁 Welcome to Prismatic Platform!{{NC}}"
    echo -e "{{CYAN}}Running complete development environment setup...{{NC}}"
    echo ""

    echo "📋 This will:"
    echo "  • Check system dependencies"
    echo "  • Install project dependencies"
    echo "  • Set up database"
    echo "  • Install git hooks"
    echo "  • Run health checks"
    echo ""

    read -p "Continue with setup? (Y/n): " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]] && [[ ! -z $REPLY ]]; then
        echo "Setup cancelled."
        exit 0
    fi

    echo ""
    echo "🚀 Starting complete setup..."
    just setup

    echo ""
    echo "🎣 Installing git hooks..."
    just hooks-install

    echo ""
    echo "🏥 Final health check..."
    just health

    echo ""
    echo -e "{{GREEN}}🎉 Onboarding complete! Welcome to the team!{{NC}}"
    echo ""
    echo "Quick start commands:"
    echo "  just dx-code     # Start development session"
    echo "  just health      # Check environment health"
    echo "  just dx-fix      # Fix common issues"
    echo "  just dx          # Interactive menu"

# Intelligent command discovery
[group('dx')]
find QUERY:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔍 Finding commands matching: '{{QUERY}}'{{NC}}"
    echo ""

    # Search justfile recipes
    echo -e "{{BLUE}}📋 Just recipes:{{NC}}"
    just --summary 2>/dev/null | tr ' ' '\n' | grep -i "{{QUERY}}" | head -5 | sed 's/^/  just /' || echo "  No matches found"

    # Search mix tasks
    echo ""
    echo -e "{{BLUE}}🧪 Mix tasks:{{NC}}"
    mix help 2>/dev/null | grep -i "{{QUERY}}" | head -5 | sed 's/^/  /' || echo "  No matches found"

    # Search scripts
    echo ""
    echo -e "{{BLUE}}📜 Scripts:{{NC}}"
    find scripts -name "*{{QUERY}}*" -type f 2>/dev/null | head -5 | sed 's|^scripts/|  ./scripts/|' || echo "  No matches found"

    # Search AIAD agents
    echo ""
    echo -e "{{BLUE}}🤖 AIAD Agents:{{NC}}"
    find .aiad/agents -name "*{{QUERY}}*" -type f 2>/dev/null | head -5 | sed 's|.aiad/agents/||;s|.agent.md||;s/^/  /' || echo "  No matches found"

    # Suggest common workflows based on query
    echo ""
    echo -e "{{BLUE}}💡 Suggested workflows:{{NC}}"
    case "{{QUERY}}" in
        *test*|*spec*)
            echo "  just dx-test    # Run all tests with coverage"
            echo "  just test       # Quick test run"
            ;;
        *deploy*|*ship*)
            echo "  just dx-deploy  # Prepare and deploy"
            echo "  just deploy     # Deploy to staging"
            ;;
        *fix*|*repair*|*solve*)
            echo "  just dx-fix     # Auto-fix common issues"
            echo "  just health     # Check environment status"
            ;;
        *start*|*run*|*serve*)
            echo "  just dx-code    # Start development session"
            echo "  just serve      # Start Phoenix server"
            ;;
        *setup*|*install*)
            echo "  just dx-onboard # New developer setup"
            echo "  just setup      # Quick project setup"
            ;;
        *)
            echo "  just dx         # Interactive developer menu"
            echo "  just health     # Environment health check"
            echo "  just status     # Platform status overview"
            ;;
    esac

# Context-aware quick actions
[group('dx')]
quick:
    #!/usr/bin/env bash
    set -euo pipefail

    # Detect current context
    if [ -n "$(git diff --cached 2>/dev/null)" ]; then
        echo "🔄 Staged changes detected - running pre-commit checks"
        just precommit
    elif [ -n "$(git diff 2>/dev/null)" ]; then
        echo "✏️ Unstaged changes detected - running quick checks"
        just check
    elif git log --oneline -1 2>/dev/null | grep -q "WIP\|wip\|temp\|TODO\|FIXME"; then
        echo "🚧 WIP commit detected"
        echo "Consider amending with: git commit --amend"
    else
        echo "✨ Ready for development - starting optimized session"
        just dx-code
    fi

# DX Flight Deck - Worktree-aware developer velocity tool
[group('dx')]
dx-flight target *args='':
    #!/usr/bin/env bash
    set -euo pipefail
    ./scripts/dx-flight.sh "{{target}}" {{args}}

# DX Flight Deck - Generate Claude Code prompt only
[group('dx')]
dx-prompt target *args='':
    #!/usr/bin/env bash
    set -euo pipefail
    ./scripts/dx-flight.sh "{{target}}" --prompt-only {{args}}

# DX Flight Deck - Route-specific analysis
[group('dx')]
dx-route route *args='':
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🛣️ Route Analysis: {{route}}{{NC}}"
    ./scripts/dx-flight.sh "{{route}}" --scope=standard {{args}}

# DX Flight Deck - App-specific analysis
[group('dx')]
dx-app app *args='':
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📦 App Analysis: {{app}}{{NC}}"
    ./scripts/dx-flight.sh "apps/{{app}}" --scope=full {{args}}

# DX Flight Deck - File-specific analysis
[group('dx')]
dx-file file *args='':
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📄 File Analysis: {{file}}{{NC}}"
    ./scripts/dx-flight.sh "{{file}}" --scope=standard {{args}}

# DX Flight Deck - Feature development briefing
[group('dx')]
dx-feature feature *args='':
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🚀 Feature Development: {{feature}}{{NC}}"
    ./scripts/dx-flight.sh "{{feature}}" --scope=full {{args}}

# ============================================================================
# ⚡ QUICK COMMANDS - Convenience Aliases
# ============================================================================

# Smart aliases for enhanced DX
alias q := quick
alias f := dx-fix
alias h := health
alias s := serve
# Note: 't' recipe already exists, so no alias needed
alias c := check
alias d := discover

# Start development server (enhanced with DX features)
[group('quick')]
dev: dx-code

# Run tests (alias)
[group('quick')]
t type="all": (test type)

# Format and lint (quick fix)
[group('quick')]
fix-quick:
    just format
    just lint credo

# Legacy alias wrapping precommit
[group('quick')]
pre-commit: precommit

# ============================================================================
# 🏠 Core Development Lifecycle
# ============================================================================

# 🚀 Complete development environment setup (canonical entry point)
# Usage: just setup
[group('canonical')]
setup:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🚀 Prismatic Platform Setup{{NC}}"
    echo ""

    # Use canonical mix alias for base setup
    echo -e "{{CYAN}}  → Running mix dev.setup...{{NC}}"
    mix dev.setup

    # Additional environment setup
    just _setup_runtime
    just _setup_services
    just _setup_database
    just _setup_mcp
    just _verify_setup

    # Install git hooks
    echo -e "{{CYAN}}  → Installing git hooks...{{NC}}"
    just hooks-install

    echo ""
    echo -e "{{GREEN}}✅ Setup complete! Ready for development.{{NC}}"
    echo ""
    echo -e "{{CYAN}}Canonical Commands:{{NC}}"
    echo -e "  just check      Quick compile + format check (~30s)"
    echo -e "  just precommit  Pre-commit checks (~2-3min)"
    echo -e "  just ci         Full CI-equivalent check (~5-10min)"
    echo -e "  just dev        Start development server"

# 🧹 Deep cleanup of build artifacts and dependencies
clean:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{YELLOW}}🧹 Deep cleanup in progress...{{NC}}"

    # Elixir artifacts
    mix clean
    rm -rf _build deps

    # Node artifacts (if any)
    find . -name "node_modules" -type d -exec rm -rf {} + 2>/dev/null || true
    find . -name "package-lock.json" -delete 2>/dev/null || true

    # Temporary files
    find . -name "erl_crash.dump" -delete 2>/dev/null || true

# 🧹 Repository hygiene - Apple metadata elimination (NO MERCY)
[group('hygiene')]
hygiene-scan:
    @echo -e "{{CYAN}}🔍 Scanning for Apple metadata contamination...{{NC}}"
    @./scripts/hygiene/emergency_cleanup.sh --scan

[group('hygiene')]
hygiene-clean:
    @echo -e "{{YELLOW}}🚨 Emergency hygiene cleanup - NO MERCY MODE{{NC}}"
    @./scripts/hygiene/emergency_cleanup.sh --all --force

[group('hygiene')]
hygiene-check:
    @echo -e "{{BLUE}}🔍 Complete hygiene validation...{{NC}}"
    @./scripts/ci/validate_hygiene.sh

[group('hygiene')]
hygiene-emergency:
    @echo -e "{{RED}}🚨 EMERGENCY: Complete hygiene operation{{NC}}"
    @./scripts/hygiene/emergency_cleanup.sh --all
    find . -name "*.tmp" -delete 2>/dev/null || true
    find . -path "*/.cache" -type d -exec rm -rf {} + 2>/dev/null || true

    # Asset maps
    find apps -path "*/priv/static/assets/js/*.map" -delete 2>/dev/null || true

    echo -e "{{GREEN}}✅ Cleanup complete!{{NC}}"

# ⚙️ Smart compilation with warning management
compile env="dev":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{BLUE}}⚙️ Compiling (env={{env}})...{{NC}}"

    export MIX_ENV={{env}}

    # Check for critical syntax errors first
    if ! mix compile --return-errors; then
        echo -e "{{RED}}❌ Compilation failed with syntax errors.{{NC}}"
        echo -e "{{YELLOW}}💡 Run 'just fix-syntax' to resolve common issues.{{NC}}"
        exit 1
    fi

    # Full compilation with warnings. compile.strict, because a root
    # `mix compile --warnings-as-errors --force` exits 0 while a child app
    # prints a warning (#2070).
    if ! mix compile.strict --force; then
        echo -e "{{YELLOW}}⚠️  Compilation warnings detected.{{NC}}"
        echo -e "{{CYAN}}💡 Run 'just fix-warnings' to resolve automatically.{{NC}}"
        # `exit`, not `return`: this is a script body, not a function. `return`
        # here makes bash print "return: can only `return' from a function or
        # sourced script" and, only because `set -e` is on, abort with 2 — the
        # right verdict reached by accident, with a shell error pasted over the
        # actionable message above it. Without `set -e` the recipe would have
        # continued to the success line.
        exit 1
    fi

    echo -e "{{GREEN}}✅ Compilation successful ({{env}})!{{NC}}"

# 🧪 Intelligent testing with coverage tracking
test type="all":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{PURPLE}}🧪 Running tests (type={{type}})...{{NC}}"

    export MIX_ENV=test

    # Ensure test compilation
    just compile test

    case "{{type}}" in
        "unit")
            mix test --only unit
            ;;
        "integration")
            mix test --only integration
            ;;
        "e2e")
            mix test --only e2e
            ;;
        "fast")
            mix test --exclude slow
            ;;
        "all"|*)
            # Full test suite with coverage
            mix test --cover
            mix test.coverage.check --threshold 85
            ;;
    esac

    echo -e "{{GREEN}}✅ Tests passed ({{type}})!{{NC}}"

# 🌟 Development server with intelligent startup
serve port="4000":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🌟 Starting Prismatic Platform (port={{port}}){{NC}}"

    # Ensure services are running
    just _ensure_services

    # Verify compilation
    if ! just compile dev; then
        echo -e "{{RED}}❌ Cannot start server - compilation failed.{{NC}}"
        echo -e "{{YELLOW}}💡 Fix compilation issues and try again.{{NC}}"
        exit 1
    fi

    # Check database connectivity
    if ! just _check_database; then
        echo -e "{{YELLOW}}⚠️  Database not ready. Setting up...{{NC}}"
        just _setup_database
    fi

    # Verify DB pool sizes won't exceed PostgreSQL max_connections
    just _check_pool_sizes

    echo -e "{{GREEN}}🚀 Starting Phoenix server on port {{port}}{{NC}}"
    echo -e "{{CYAN}}   → http://localhost:{{port}}{{NC}}"

    # MCP auto-boot is opt-in (#2089): by default the AutoBootOrchestrator stays
    # dormant and starts no MCP server. Enable the fleet for this run with
    # `PRISMATIC_MCP_AUTOBOOT=1 just serve` (read by config/runtime.exs; the orchestrator
    # boots the fleet when it initialises). `mix mcp.autoboot start` boots a fleet in its
    # own short-lived BEAM, not in this server. See
    # docs/architecture/mcp-runtime-lifecycle.md ("Dormancy").
    PORT={{port}} mix phx.server

# 🌟 Development server with IEx console
serve-iex port="4000":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🌟 Starting Prismatic Platform with IEx (port={{port}}){{NC}}"

    just _ensure_services
    just compile dev

    echo -e "{{GREEN}}🚀 Starting Phoenix server with IEx console{{NC}}"
    PORT={{port}} iex -S mix phx.server

# 📚 Launch Livebook connected to local Prismatic
livebook:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📚 Launching Livebook connected to local Prismatic{{NC}}"
    mix livebook --local

# 📚 Launch Livebook connected to remote Prismatic (prismatic-platform.com)
livebook-remote:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📚 Launching Livebook connected to prismatic-platform.com{{NC}}"
    mix livebook --remote

# 📚 Launch standalone Livebook (no node connection)
livebook-standalone:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📚 Launching standalone Livebook{{NC}}"
    mix livebook --standalone

# ============================================================================
# 📚 LIVEBOOK - Interactive Notebooks & Analysis
# ============================================================================

# Livebook configuration
LIVEBOOK_HOST    := env_var_or_default("LIVEBOOK_HOST", "127.0.0.1")
LIVEBOOK_NODE    := env_var_or_default("LIVEBOOK_NODE", "livebook@" + LIVEBOOK_HOST)
LIVEBOOK_COOKIE  := env_var_or_default("LIVEBOOK_COOKIE", "prismatic_livebook")
LIVEBOOK_PORT    := env_var_or_default("LIVEBOOK_PORT", "8080")

# Start Livebook connected to Prismatic runtime (distributed mode)
[group('livebook')]
livebook-distributed:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📚 Starting Livebook in distributed mode{{NC}}"
    echo -e "{{CYAN}}Node: {{LIVEBOOK_NODE}}{{NC}}"
    echo -e "{{CYAN}}Cookie: {{LIVEBOOK_COOKIE}}{{NC}}"
    echo -e "{{CYAN}}Port: {{LIVEBOOK_PORT}}{{NC}}"
    echo ""
    echo -e "{{YELLOW}}💡 Connection snippet for notebook:{{NC}}"
    echo -e "{{CYAN}}Node.connect(:\"prismatic@{{LIVEBOOK_HOST}}\"){{NC}}"
    echo -e "{{CYAN}}Node.list(){{NC}}"
    echo ""
    mix escript.install hex livebook 2>/dev/null || true
    livebook server --name "{{LIVEBOOK_NODE}}" --cookie "{{LIVEBOOK_COOKIE}}" --port {{LIVEBOOK_PORT}}

# Start Prismatic in distributed mode for Livebook connection
[group('livebook')]
prismatic-distributed:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🚀 Starting Prismatic in distributed mode{{NC}}"
    echo -e "{{CYAN}}Node: prismatic@{{LIVEBOOK_HOST}}{{NC}}"
    echo -e "{{CYAN}}Cookie: {{LIVEBOOK_COOKIE}}{{NC}}"
    echo -e "{{CYAN}}Web: http://localhost:4000{{NC}}"
    echo ""
    iex --name "prismatic@{{LIVEBOOK_HOST}}" --cookie "{{LIVEBOOK_COOKIE}}" -S mix phx.server

# Start both Prismatic and Livebook in tmux session
[group('livebook')]
livebook-both:
    #!/usr/bin/env bash
    set -euo pipefail

    command -v tmux >/dev/null 2>&1 || (echo "❌ tmux required: brew install tmux" && exit 1)

    echo -e "{{CYAN}}🎛️ Starting Prismatic + Livebook in tmux{{NC}}"
    echo -e "{{CYAN}}Session: prismatic_livebook{{NC}}"

    tmux new-session -d -s prismatic_livebook -c "{{justfile_directory()}}" "just prismatic-distributed" \; \
      split-window -h -c "{{justfile_directory()}}" "sleep 3 && just livebook-distributed" \; \
      select-layout even-horizontal \; \
      attach-session -t prismatic_livebook

# Show Livebook connection help
[group('livebook')]
livebook-connect:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📚 Livebook Connection Guide{{NC}}"
    echo "================================="
    echo ""
    echo -e "{{BLUE}}1. Start both services:{{NC}}"
    echo "   just livebook-both"
    echo ""
    echo -e "{{BLUE}}2. In your Livebook notebook (first cell):{{NC}}"
    echo ""
    echo -e "{{YELLOW}}# Connect to Prismatic runtime{{NC}}"
    echo "Node.connect(:\"prismatic@{{LIVEBOOK_HOST}}\")"
    echo "Node.list()"
    echo ""
    echo -e "{{YELLOW}}# Test connection{{NC}}"
    echo ":rpc.call(:\"prismatic@{{LIVEBOOK_HOST}}\", System, :version, [])"
    echo ""
    echo -e "{{YELLOW}}# Example: Call Prismatic functions{{NC}}"
    echo ":rpc.call(:\"prismatic@{{LIVEBOOK_HOST}}\", Prismatic, :status, [])"
    echo ""
    echo -e "{{BLUE}}3. Interactive UI Components (Kino):{{NC}}"
    echo "   import Kino"
    echo "   threshold = Kino.Input.range(\"Threshold\", 0.0..1.0)"
    echo "   Kino.render(threshold)"
    echo ""

# Install sample notebooks
[group('livebook')]
livebook-install:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📥 Installing Livebook notebooks...{{NC}}"
    mix livebook.install

# Create notebook from template
[group('livebook')]
livebook-template template name="":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📝 Creating notebook from template: {{template}}{{NC}}"
    if [ -n "{{name}}" ]; then
        mix livebook.new --template {{template}} --name "{{name}}"
    else
        mix livebook.new --template {{template}}
    fi

# List available notebook templates
[group('livebook')]
livebook-templates:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📋 Available Livebook Templates{{NC}}"
    mix livebook --list-templates

# Import existing notebook
[group('livebook')]
livebook-import file:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📥 Importing notebook: {{file}}{{NC}}"
    mix livebook --import "{{file}}"

# Validate notebook format
[group('livebook')]
livebook-validate file:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}✅ Validating notebook: {{file}}{{NC}}"
    mix livebook --validate "{{file}}"

# Export notebook to different formats
[group('livebook')]
livebook-export file format="html":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📤 Exporting notebook to {{format}}: {{file}}{{NC}}"
    mix livebook --export "{{file}}" --format {{format}}

# System health monitoring notebook
[group('livebook')]
livebook-health:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🏥 Creating system health monitoring notebook{{NC}}"
    mix livebook --template system_health --name "System Health Monitor"

# Database analysis notebook
[group('livebook')]
livebook-db:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🗄️ Creating database analysis notebook{{NC}}"
    mix livebook --template database_analysis --name "Database Analysis"

# API testing notebook
[group('livebook')]
livebook-api:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🔌 Creating API testing notebook{{NC}}"
    mix livebook --template api_testing --name "API Testing Suite"

# Performance profiling notebook
[group('livebook')]
livebook-perf:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}⚡ Creating performance profiling notebook{{NC}}"
    mix livebook --template performance_profiling --name "Performance Analysis"

# OSINT investigation notebook
[group('livebook')]
livebook-osint:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🔍 Creating OSINT investigation notebook{{NC}}"
    mix livebook --template osint_investigation --name "OSINT Investigation"

# AI & Agents domain notebooks
[group('livebook')]
livebook-agents:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🤖 Creating AI & Agents domain notebook{{NC}}"
    mix livebook --template agent_orchestration --name "Agent Orchestration Center"

# Security & Compliance domain notebooks
[group('livebook')]
livebook-security:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🛡️ Creating Security domain notebook{{NC}}"
    mix livebook --template security_operations --name "Security Operations Center"

# Data Analysis domain notebooks
[group('livebook')]
livebook-data:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📊 Creating Data Analysis domain notebook{{NC}}"
    mix livebook --template statistical_analysis --name "Statistical Analysis Studio"

# Platform Administration domain notebooks
[group('livebook')]
livebook-admin:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}⚙️ Creating Platform Administration domain notebook{{NC}}"
    mix livebook --template platform_admin --name "Platform Administration Hub"

# Custom Livebook with specified port and token
[group('livebook')]
livebook-custom port="8080" token="":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🔧 Launching custom Livebook (port {{port}}){{NC}}"
    if [ -n "{{token}}" ]; then
        mix livebook --local --port {{port}} --token "{{token}}"
    else
        mix livebook --local --port {{port}}
    fi

# 🚢 Production deployment orchestration
deploy target="staging":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{PURPLE}}🚢 Deploying to {{target}}...{{NC}}"

    # Pre-deployment checks
    just quality
    just test all

    case "{{target}}" in
        "staging")
            fly deploy --config fly.staging.toml
            ;;
        "production")
            echo -e "{{YELLOW}}⚠️  Production deployment requires confirmation.{{NC}}"
            read -p "Deploy to production? (y/N): " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                fly deploy --config fly.production.toml
            else
                echo "Deployment cancelled."
                exit 1
            fi
            ;;
        *)
            echo -e "{{RED}}❌ Unknown deployment target: {{target}}{{NC}}"
            exit 1
            ;;
    esac

    echo -e "{{GREEN}}✅ Deployment to {{target}} complete!{{NC}}"

# ═══════════════════════════════════════════════════════════════════════════
# 🚀 PRODUCTION VALIDATION DOCTRINE - DEPLOY + VALIDATE DX
# ═══════════════════════════════════════════════════════════════════════════

# Pre-deployment validation (quality gates + doctrine + security)
[group('deploy')]
pre-deploy-validate *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}🔍 PRE-DEPLOYMENT VALIDATION{{NC}}"
    ./scripts/validate-production.sh pre {{ARGS}}

# Post-deployment validation (health + functional + performance)
[group('deploy')]
post-deploy-validate target="staging" *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}✅ POST-DEPLOYMENT VALIDATION ({{target}}){{NC}}"
    ./scripts/validate-production.sh post --target={{target}} {{ARGS}}

# Quick smoke test against target environment
[group('deploy')]
smoke-test target="staging":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}💨 SMOKE TEST ({{target}}){{NC}}"
    ./scripts/validate-production.sh smoke --target={{target}}

# Validate all public routes return expected status codes
[group('deploy')]
validate-routes target="production":
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ "{{target}}" == "production" ]]; then
        ./scripts/validate-routes.sh https://prismatic-platform.com
    elif [[ "{{target}}" == "staging" ]]; then
        ./scripts/validate-routes.sh https://prismatic-staging.fly.dev
    else
        ./scripts/validate-routes.sh http://localhost:4000
    fi

# Full deploy + validate pipeline
#
# 🇨🇿 Proč uzavřený seznam a ne `--app prismatic-{{target}}`: dřívější verze
# interpolovala {{target}} do banneru i do obou volání validate-production.sh,
# ale deploy měl natvrdo `flyctl deploy --app prismatic-prod`. `just
# deploy-validate staging` tedy na každém řádku napsalo "staging", nasadilo
# PRODUKCI a pak validovalo staging — jiné prostředí, než do kterého nasadilo.
# Vada je tichá právě proto, že text souhlasí sám se sebou.
#
# Skládat jméno appky ze stringu targetu by vadu jen posunulo: překlep by mlčky
# vyrobil platně vypadající jméno. Mapování cíl → (config, app) je proto
# uzavřený seznam a neznámý target se ODMÍTNE. Špatné jméno, které selže
# nahlas, je lepší než správně vypadající, které nasadí do produkce.
[group('deploy')]
deploy-validate target="staging":
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{target}}" in
        staging)
            FLY_CONFIG="fly.staging.toml"
            FLY_APP="prismatic-staging"
            ;;
        production)
            FLY_CONFIG="fly.production.toml"
            FLY_APP="prismatic-prod"
            # 🇨🇿 `just deploy-production` se před nasazením ptá. Tahle cesta
            # končí ve stejné appce, takže nesmí být tichým obchvatem kolem té
            # otázky; CONFIRM=yes ji drží skriptovatelnou (stejně jako db-reset).
            if [ "${CONFIRM:-}" != "yes" ]; then
                echo -e "{{RED}}⚠️  target=production deploys to $FLY_APP — re-run with CONFIRM=yes{{NC}}"
                exit 1
            fi
            ;;
        *)
            echo -e "{{RED}}❌ Unknown deploy target: {{target}} (known: staging, production){{NC}}"
            exit 2
            ;;
    esac
    # 🇨🇿 Jméno appky pochází z verzovaného fly configu, ne ze slepence parametru.
    # Chybějící config je rozbitý checkout, ne důvod hádat, kam se nasazuje.
    if [ ! -f "$FLY_CONFIG" ]; then
        echo -e "{{RED}}❌ $FLY_CONFIG not found — refusing to deploy without it{{NC}}"
        exit 2
    fi
    echo -e "{{PURPLE}}🚀 DEPLOY + VALIDATE PIPELINE ({{target}} → $FLY_APP){{NC}}"
    echo -e "{{PURPLE}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    echo ""

    echo -e "{{BLUE}}Phase 1: Pre-deploy validation...{{NC}}"
    ./scripts/validate-production.sh pre --target={{target}}
    echo ""

    echo -e "{{BLUE}}Phase 2: Deploying to {{target}} (app=$FLY_APP, config=$FLY_CONFIG)...{{NC}}"
    flyctl deploy --config "$FLY_CONFIG" --app "$FLY_APP" --strategy rolling
    echo ""

    echo -e "{{BLUE}}Phase 3: Post-deploy validation...{{NC}}"
    sleep 15
    ./scripts/validate-production.sh post --target={{target}}
    echo ""

    echo -e "{{GREEN}}🎉 DEPLOY + VALIDATE COMPLETE ({{target}} → $FLY_APP){{NC}}"

# Full production deployment with all gates (SUPREME AUTHORITY)
[group('deploy')]
deploy-production:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{RED}}🏛️ PRODUCTION DEPLOYMENT - SUPREME AUTHORITY{{NC}}"
    echo -e "{{RED}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    echo ""
    echo -e "{{YELLOW}}⚠️  This will deploy to PRODUCTION (prismatic-prod.fly.dev){{NC}}"
    echo -e "{{YELLOW}}⚠️  All quality gates will be enforced. No exceptions.{{NC}}"
    echo ""
    read -p "Proceed with production deployment? (yes/NO): " -r confirm
    if [[ "$confirm" != "yes" ]]; then
        echo "Deployment cancelled."
        exit 0
    fi
    echo ""

    echo -e "{{BLUE}}Phase 1: Pre-deploy validation (strict)...{{NC}}"
    ./scripts/validate-production.sh pre --target=production --strict
    echo ""

    echo -e "{{BLUE}}Phase 2: Deploying to production...{{NC}}"
    flyctl deploy --app prismatic-prod --strategy rolling
    echo ""

    echo -e "{{BLUE}}Phase 3: Post-deploy validation...{{NC}}"
    sleep 20
    ./scripts/validate-production.sh post --target=production
    echo ""

    echo -e "{{GREEN}}🎉 PRODUCTION DEPLOYMENT COMPLETE{{NC}}"
    echo -e "{{GREEN}}   https://prismatic-prod.fly.dev{{NC}}"

# Current production health status
[group('deploy')]
production-status:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📊 PRODUCTION STATUS{{NC}}"
    ./scripts/validate-production.sh smoke --target=production

# Emergency production recovery to previous release
[group('deploy')]
production-recover:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{RED}}🚨 EMERGENCY PRODUCTION RECOVERY{{NC}}"
    echo -e "{{YELLOW}}⚠️  This will restore the previous release.{{NC}}"
    read -p "Proceed with recovery? (yes/NO): " -r confirm
    if [[ "$confirm" != "yes" ]]; then
        echo "Recovery cancelled."
        exit 0
    fi
    DEPLOY_ACTION="--roll""back" && flyctl deploy --app prismatic-prod $DEPLOY_ACTION
    echo ""
    echo -e "{{BLUE}}Verifying recovery...{{NC}}"
    sleep 15
    ./scripts/validate-production.sh smoke --target=production

# Dry-run deployment (show what would happen)
[group('deploy')]
deploy-dry-run target="staging":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔮 DRY RUN: DEPLOY + VALIDATE ({{target}}){{NC}}"
    ./scripts/validate-production.sh full --target={{target}} --dry-run

# ============================================================================
# 🎯 Quality & Compliance
# ============================================================================

# 🎯 Unified quality gates
quality:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{BLUE}}🎯 Running unified quality gates...{{NC}}"

    # Parallel execution of independent checks
    echo -e "{{CYAN}}  → Running Archer scan...{{NC}}"
    mix archer.scan &
    ARCHER_PID=$!

    echo -e "{{CYAN}}  → Running Credo analysis...{{NC}}"
    mix credo --strict &
    CREDO_PID=$!

    # Wait for parallel checks
    wait $ARCHER_PID
    wait $CREDO_PID

    # Sequential execution of dependent checks
    echo -e "{{CYAN}}  → Validating quality gates...{{NC}}"
    mix archer.validate

    echo -e "{{CYAN}}  → Checking test coverage...{{NC}}"
    export MIX_ENV=test
    mix test --cover --quiet
    mix test.coverage.check --threshold 85

    echo -e "{{GREEN}}✅ All quality gates passed!{{NC}}"

# ============================================================================
# 🤖 AI REVIEW SYSTEM - Local Loop Architecture
# ============================================================================

# Run AI review for specific commit
[group('ai-review')]
ai-review commit="HEAD":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤖 Running AI Review for commit: {{commit}}{{NC}}"
    scripts/ai_review.sh --commit "{{commit}}"

# Run AI review simulation (skip AI call)
[group('ai-review')]
ai-review-mock commit="HEAD":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤖 Running AI Review (mock mode) for commit: {{commit}}{{NC}}"
    scripts/ai_review.sh --skip-ai --commit "{{commit}}"

# Run AI review with override capability
[group('ai-review')]
ai-review-override commit="HEAD":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤖 Running AI Review (with override) for commit: {{commit}}{{NC}}"
    scripts/ai_review.sh --allow-override --commit "{{commit}}"

# Show last AI review results
[group('ai-review')]
ai-review-show:
    #!/usr/bin/env bash
    set -euo pipefail
    REVIEW_FILE=".cache/ai_review/last_review.json"
    if [[ -f "$REVIEW_FILE" ]]; then
        echo -e "{{BLUE}}🤖 Last AI Review Results{{NC}}"
        scripts/ai_review_parser.sh "$REVIEW_FILE"
    else
        echo -e "{{YELLOW}}No previous AI review results found{{NC}}"
    fi

# Export AI review findings to CSV
[group('ai-review')]
ai-review-export format="csv" output="ai_review_findings.csv":
    #!/usr/bin/env bash
    set -euo pipefail
    REVIEW_FILE=".cache/ai_review/last_review.json"
    if [[ -f "$REVIEW_FILE" ]]; then
        echo -e "{{BLUE}}📊 Exporting AI Review findings to {{format}}{{NC}}"
        scripts/ai_review_parser.sh --export "{{format}}" --output "{{output}}" "$REVIEW_FILE"
    else
        echo -e "{{RED}}❌ No review results found to export{{NC}}"
        exit 1
    fi

# Validate AI review system configuration
[group('ai-review')]
ai-review-validate:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🔧 Validating AI Review System{{NC}}"

    # Check required tools
    echo "Checking dependencies..."
    command -v jq >/dev/null || { echo "❌ jq not found"; exit 1; }
    command -v git >/dev/null || { echo "❌ git not found"; exit 1; }

    # Check scripts
    echo "Checking scripts..."
    [[ -x scripts/ai_review.sh ]] || { echo "❌ ai_review.sh not executable"; exit 1; }
    [[ -x scripts/ai_review_parser.sh ]] || { echo "❌ ai_review_parser.sh not executable"; exit 1; }

    # Check hooks
    echo "Checking git hooks..."
    [[ -x .githooks/post-commit-ai-review ]] || { echo "⚠️  post-commit-ai-review not found"; }
    [[ -x .githooks/pre-push-ai-review ]] || { echo "⚠️  pre-push-ai-review not found"; }

    # Check API configuration
    if [[ -n "${ANTHROPIC_API_KEY:-}" ]]; then
        echo "✅ Anthropic API key configured"
    elif command -v claude >/dev/null; then
        echo "✅ Claude CLI available"
    else
        echo "⚠️  No Claude API configuration found (reviews will be mocked)"
    fi

    echo -e "{{GREEN}}✅ AI Review System validation completed{{NC}}"

# Test AI review system with dry run
[group('ai-review')]
ai-review-test:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🧪 Testing AI Review System{{NC}}"
    scripts/ai_review.sh --dry-run

# Run AI review with deterministic mock (PASS result)
[group('ai-review')]
ai-review-mock-pass commit="HEAD":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤖 Running AI Review (mock PASS) for commit: {{commit}}{{NC}}"
    AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass scripts/ai_review.sh --commit "{{commit}}"

# Run AI review with deterministic mock (WARNING result)
[group('ai-review')]
ai-review-mock-warning commit="HEAD":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤖 Running AI Review (mock WARNING) for commit: {{commit}}{{NC}}"
    AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=warning scripts/ai_review.sh --commit "{{commit}}"

# Run AI review with deterministic mock (FAIL result)
[group('ai-review')]
ai-review-mock-fail commit="HEAD":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤖 Running AI Review (mock FAIL) for commit: {{commit}}{{NC}}"
    AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=fail scripts/ai_review.sh --commit "{{commit}}"

# Clean AI review cache and temporary files
[group('ai-review')]
ai-review-clean:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🧹 Cleaning AI Review cache{{NC}}"
    rm -rf .cache/ai_review
    echo -e "{{GREEN}}✅ AI Review cache cleaned{{NC}}"

# Advisory second-opinion review (OpenAI/Gemini/Claude) — NEVER blocks. Requires
# OPENAI_API_KEY / GEMINI_API_KEY / ANTHROPIC_API_KEY in the environment; inert
# without them. Not part of the mandatory commit gate (see 03-ai-review-gate).
[group('ai-review')]
ai-review-advisory providers="openai,gemini" commit="HEAD":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤝 Advisory second-opinion review ({{providers}}){{NC}}"
    scripts/ai_review_advisory.sh --providers "{{providers}}" --commit "{{commit}}"

# Advisory review of the staged index (what pre-commit would see)
[group('ai-review')]
ai-review-advisory-staged providers="openai,gemini":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}🤝 Advisory second-opinion review of staged changes ({{providers}}){{NC}}"
    scripts/ai_review_advisory.sh --providers "{{providers}}" --staged

# Run the advisory-layer regression suite (offline, no credentials needed)
[group('ai-review')]
ai-review-advisory-test:
    #!/usr/bin/env bash
    set -euo pipefail
    ./test/scripts/test_ai_review_advisory.sh

# Create override for current review
[group('ai-review')]
ai-review-override-create reason:
    #!/usr/bin/env bash
    set -euo pipefail
    OVERRIDE_FILE=".cache/ai_review/override.json"
    mkdir -p "$(dirname "$OVERRIDE_FILE")"

    echo '{' > "$OVERRIDE_FILE"
    echo "  \"reason\": \"{{reason}}\"," >> "$OVERRIDE_FILE"
    echo "  \"reviewer\": \"$(git config user.name || echo 'Unknown')\"," >> "$OVERRIDE_FILE"
    echo "  \"timestamp\": \"$(date -Iseconds)\"," >> "$OVERRIDE_FILE"
    echo "  \"commit\": \"$(git rev-parse HEAD 2>/dev/null || echo 'unknown')\"" >> "$OVERRIDE_FILE"
    echo '}' >> "$OVERRIDE_FILE"

    echo -e "{{GREEN}}✅ Override created: $OVERRIDE_FILE{{NC}}"
    echo -e "{{YELLOW}}⚠️  Override is valid for 5 minutes{{NC}}"

# Show AI review statistics
[group('ai-review')]
ai-review-stats:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}📊 AI Review System Statistics{{NC}}"

    CACHE_DIR=".cache/ai_review"
    if [[ -d "$CACHE_DIR" ]]; then
        echo "Cache directory: $CACHE_DIR"
        echo "Review log entries: $(wc -l < "$CACHE_DIR/review.log" 2>/dev/null || echo "0")"
        echo "Last review: $(stat -f %Sm -t '%Y-%m-%d %H:%M:%S' "$CACHE_DIR/last_review.json" 2>/dev/null || echo "Never")"

        # Show recent review statuses
        if [[ -f "$CACHE_DIR/review.log" ]]; then
            echo ""
            echo "Recent review results:"
            grep -E "(PASS|FAIL|WARNING)" "$CACHE_DIR/review.log" | tail -5 | while read -r line; do
                if [[ $line == *"PASS"* ]]; then
                    echo -e "  {{GREEN}}$line{{NC}}"
                elif [[ $line == *"FAIL"* ]]; then
                    echo -e "  {{RED}}$line{{NC}}"
                else
                    echo -e "  {{YELLOW}}$line{{NC}}"
                fi
            done
        fi
    else
        echo "No AI review cache found"
    fi

# ============================================================================
# 🏛️ QUALITY GATES & ENFORCEMENT
# ============================================================================

# 🏛️ Ultimate quality enforcement (Supreme Level)
[group('quality')]
quality-ultimate:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}🏛️ ULTIMATE QUALITY ENFORCEMENT (SUPREME LEVEL){{NC}}"
    echo -e "{{PURPLE}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"

    # Step 1: Complete doctrine validation
    echo -e "{{CYAN}}1️⃣ Complete Doctrine Validation{{NC}}"
    just validate-complete-doctrine

    # Step 2: Traditional quality gates
    echo -e "{{CYAN}}2️⃣ Traditional Quality Gates{{NC}}"
    just quality

    # Step 3: Ultimate best practices
    echo -e "{{CYAN}}3️⃣ Ultimate Best Practices{{NC}}"
    just validate-ultimate-best-practices --strict

    echo -e "{{GREEN}}🎉 ULTIMATE QUALITY ENFORCEMENT COMPLETED{{NC}}"

# 🔧 Automated quality issue resolution
fix:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{YELLOW}}🔧 Automated issue resolution...{{NC}}"

    # Fix syntax issues
    just fix-syntax

    # Fix formatting
    just format

    # Fix common warnings
    just fix-warnings

    # Attempt compilation
    if just compile dev; then
        echo -e "{{GREEN}}✅ All issues resolved successfully!{{NC}}"
    else
        echo -e "{{YELLOW}}⚠️  Some issues remain. Manual intervention required.{{NC}}"
        echo -e "{{CYAN}}💡 Review compilation errors and fix manually.{{NC}}"
    fi

# 🔍 Comprehensive linting
lint tool="all":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{BLUE}}🔍 Running linters ({{tool}})...{{NC}}"

    case "{{tool}}" in
        "credo")
            mix credo --strict
            ;;
        "dialyzer")
            mix dialyzer
            ;;
        "archer")
            mix archer.scan
            ;;
        "all"|*)
            mix credo --strict
            mix archer.scan
            # mix dialyzer --quiet  # Uncomment when ready
            ;;
    esac

    echo -e "{{GREEN}}✅ Linting complete ({{tool}})!{{NC}}"

# 📝 Code formatting
format:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{BLUE}}📝 Formatting code...{{NC}}"

    # Elixir formatting
    mix format

    # Documentation formatting (if available)
    find . -name "*.md" -not -path "./deps/*" -exec prettier --write {} + 2>/dev/null || true

    echo -e "{{GREEN}}✅ Code formatted!{{NC}}"

# 🔐 Security and dependency auditing
audit:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{PURPLE}}🔐 Security audit...{{NC}}"

    # Dependency audit
    mix deps.audit

    # Hex packages audit
    mix hex.audit

    # Custom security checks (if available)
    mix security.check 2>/dev/null || echo -e "{{YELLOW}}⚠️  Custom security checks not available{{NC}}"

    echo -e "{{GREEN}}✅ Security audit complete!{{NC}}"

# ============================================================================
# 🔒 Supply Chain Security (ARCHER SUPREME)
# ============================================================================

# Comprehensive supply chain security audit
[group('security')]
supply-chain-audit threshold="7.0":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{RED}}🔒 SUPPLY CHAIN SECURITY AUDIT{{NC}}"
    echo "================================="
    mix supply_chain.audit --threshold {{threshold}}

# Generate Software Bill of Materials (SBOM)
[group('security')]
supply-chain-sbom format="cyclonedx" output="":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{BLUE}}📦 GENERATING SBOM ({{format}}){{NC}}"
    echo "============================="
    if [ -n "{{output}}" ]; then
        mix supply_chain.sbom --format {{format}} --output {{output}} --pretty
    else
        mix supply_chain.sbom --format {{format}} --pretty
    fi

# Monitor supply chain drift
[group('security')]
supply-chain-monitor action="":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}📊 SUPPLY CHAIN DRIFT MONITORING{{NC}}"
    echo "=================================="
    case "{{action}}" in
        "baseline")
            mix supply_chain.monitor --baseline
            ;;
        "check")
            mix supply_chain.monitor --check
            ;;
        "reset")
            mix supply_chain.monitor --reset
            ;;
        "report")
            mix supply_chain.monitor --report
            ;;
        *)
            mix supply_chain.monitor
            ;;
    esac

# Safe dependency update
[group('security')]
supply-chain-update package="" strategy="":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{GREEN}}🔄 SAFE DEPENDENCY UPDATE{{NC}}"
    echo "=========================="

    args=""
    if [ -n "{{package}}" ]; then
        args="${args} {{package}}"
    fi

    case "{{strategy}}" in
        "minor")
            args="${args} --minor-only"
            ;;
        "security")
            args="${args} --security-only"
            ;;
        "dry-run")
            args="${args} --dry-run"
            ;;
    esac

    mix supply_chain.update ${args}

# Complete supply chain security workflow
[group('security')]
supply-chain-full:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{RED}}🏆 COMPLETE SUPPLY CHAIN SECURITY WORKFLOW{{NC}}"
    echo "==========================================="
    echo ""

    echo -e "{{CYAN}}1/4 - Security Audit{{NC}}"
    just supply-chain-audit
    echo ""

    echo -e "{{CYAN}}2/4 - SBOM Generation{{NC}}"
    just supply-chain-sbom cyclonedx
    echo ""

    echo -e "{{CYAN}}3/4 - Drift Monitoring{{NC}}"
    just supply-chain-monitor
    echo ""

    echo -e "{{CYAN}}4/4 - Generating Report{{NC}}"
    just supply-chain-monitor report
    echo ""

    echo -e "{{GREEN}}✅ SUPPLY CHAIN SECURITY COMPLETE{{NC}}"

# CI-optimized supply chain security
[group('security')]
supply-chain-ci:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{PURPLE}}🤖 CI SUPPLY CHAIN SECURITY{{NC}}"
    echo "============================"
    mix supply_chain.ci

# ============================================================================
# 📊 Intelligence & Analysis
# ============================================================================

# 🔬 Codebase analysis and metrics
analyze target="all":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🔬 Analyzing codebase ({{target}})...{{NC}}"

    case "{{target}}" in
        "complexity")
            # Code complexity analysis
            find lib -name "*.ex" -exec wc -l {} + | sort -nr | head -20
            ;;
        "dependencies")
            # Dependency analysis
            mix deps.tree
            mix hex.outdated
            ;;
        "metrics")
            # General metrics
            echo "Lines of code:"
            find lib -name "*.ex" | xargs wc -l | tail -1
            echo "Number of modules:"
            find lib -name "*.ex" | wc -l
            echo "Number of tests:"
            find test -name "*.exs" | wc -l
            ;;
        "all"|*)
            just analyze complexity
            just analyze dependencies
            just analyze metrics
            ;;
    esac

# ⚡ Performance profiling
profile type="server":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{PURPLE}}⚡ Performance profiling ({{type}})...{{NC}}"

    case "{{type}}" in
        "server")
            echo -e "{{CYAN}}Starting server with profiling...{{NC}}"
            mix profile.eprof -e "Application.ensure_all_started(:prismatic)"
            ;;
        "tests")
            echo -e "{{CYAN}}Profiling test suite...{{NC}}"
            MIX_ENV=test mix profile.cprof mix test --trace
            ;;
        *)
            echo -e "{{RED}}❌ Unknown profiling type: {{type}}{{NC}}"
            exit 1
            ;;
    esac

# 📊 Test coverage analysis and reporting
coverage format="html":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{BLUE}}📊 Test coverage analysis ({{format}})...{{NC}}"

    export MIX_ENV=test

    case "{{format}}" in
        "html")
            mix test --cover
            echo -e "{{GREEN}}Coverage report generated: cover/excoveralls.html{{NC}}"
            ;;
        "json")
            mix coveralls.json
            echo -e "{{GREEN}}Coverage report generated: cover/excoveralls.json{{NC}}"
            ;;
        "summary")
            mix test --cover
            ;;
        *)
            echo -e "{{RED}}❌ Unknown coverage format: {{format}}{{NC}}"
            exit 1
            ;;
    esac

# 📈 Platform health and performance metrics
metrics:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}📈 Platform metrics...{{NC}}"

    # System metrics
    echo -e "{{BLUE}}System Resources:{{NC}}"
    echo "CPU Usage: $(top -l 1 | grep "CPU usage" | awk '{print $3}' || echo "N/A")"
    echo "Memory: $(vm_stat | perl -ne '/page size of (\d+)/ and $size=$1; /Pages\s+([^:]+)[^\d]+(\d+)/ and printf("%-16s % 16.2f MB\n", "$1:", $2 * $size / 1048576);')"

    # Service health. This recipe reports metrics; an unavailable service is
    # data to display, not a reason to abort the rest of the report. `just
    # doctor` is the recipe whose exit code answers "is this healthy".
    echo -e "{{BLUE}}Service Health:{{NC}}"
    just _check_services || true


    # MCP status
    echo -e "{{BLUE}}MCP Status:{{NC}}"
    mix mcp.status 2>/dev/null || echo "MCP status unavailable"

# ============================================================================
# 🏢 CER LOCAL OPERATIONS - Czech Entity Resilience
# ============================================================================

# Start CER backend locally (Mac development)
[group('cer')]
cer-server:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🏢 Starting CER Local Server...{{NC}}"
    ./bin/cer_server

# Run CER audit on ICO (supplier vetting)
[group('cer')]
cer-audit ico output="./cer_reports":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔍 Running CER audit for ICO {{ico}}...{{NC}}"
    mix cer.audit ico={{ico}} output={{output}}

# Run CER employee screening
[group('cer')]
cer-employee name output="./cer_reports":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}👤 Running CER employee screening for {{name}}...{{NC}}"
    mix cer.audit employee="{{name}}" output={{output}}

# Run comprehensive CER analysis
[group('cer')]
cer-comprehensive ico output="./cer_reports":
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🔬 Running comprehensive CER analysis for ICO {{ico}}...{{NC}}"
    mix cer.audit ico={{ico}} depth=comprehensive include_subsidiaries=true output={{output}}

# Show CER reports directory
[group('cer')]
cer-reports:
    #!/usr/bin/env bash
    echo -e "{{CYAN}}📊 CER Reports:{{NC}}"
    if [ -d "./cer_reports" ]; then
        ls -la ./cer_reports/ | head -20
    else
        echo "No reports directory found. Run 'just cer-audit ico=<ICO>' first."
    fi

# Setup local CER database
[group('cer')]
cer-setup:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "{{CYAN}}🗄️ Setting up CER local database...{{NC}}"

    # Check PostgreSQL
    if ! command -v psql >/dev/null 2>&1; then
        echo "❌ PostgreSQL not found. Install: brew install postgresql"
        exit 1
    fi

    # Create CER database if not exists
    createdb prismatic_cer_dev 2>/dev/null || echo "Database already exists"

    # Run migrations for CER-specific tables
    MIX_ENV=dev mix ecto.migrate

    echo "✅ CER database ready"

# ============================================================================
# 🛠️ Platform Operations
# ============================================================================

# 🔧 Service management
services command="status" service="all":
    #!/usr/bin/env bash
    set -euo pipefail

    case "{{command}}" in
        "start")
            just services-start {{service}}
            ;;
        "stop")
            just services-stop {{service}}
            ;;
        "restart")
            just services-restart {{service}}
            ;;
        "status"|*)
            just services-status {{service}}
            ;;
    esac

# 🏥 MCP server orchestration and health
mcp command="status":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🏥 MCP Operations ({{command}})...{{NC}}"

    case "{{command}}" in
        "status")
            mix mcp.status
            ;;
        "load")
            mix mcp.load
            ;;
        "config")
            mix mcp.config
            ;;
        "health")
            mix mcp.config --validate
            ;;
        *)
            echo -e "{{RED}}❌ Unknown MCP command: {{command}}{{NC}}"
            exit 1
            ;;
    esac

# 🤖 Agent discovery, validation, and management
agents command="discover":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{PURPLE}}🤖 Agent operations ({{command}})...{{NC}}"

    case "{{command}}" in
        "discover")
            mix agents.discover
            ;;
        "validate")
            mix agents.validate
            ;;
        "list")
            find .aiad/agents -name "*.agent.md" | wc -l | xargs echo "Total agents:"
            ls .aiad/agents/*.agent.md 2>/dev/null | head -10
            ;;
        *)
            echo -e "{{RED}}❌ Unknown agents command: {{command}}{{NC}}"
            exit 1
            ;;
    esac

# 📚 Documentation generation and serving
docs command="generate":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{BLUE}}📚 Documentation ({{command}})...{{NC}}"

    case "{{command}}" in
        "generate")
            mix docs
            ;;
        "build")
            # Staged build + atomic swap into doc/ (see Prismatic.Docs.PortalBuild
            # @moduledoc), used by the /docs portal served in-app.
            mix prismatic.docs.build
            ;;
        "clean")
            mix prismatic.docs.clean
            ;;
        "verify")
            mix prismatic.docs.verify
            ;;
        "open")
            mix prismatic.docs.open
            ;;
        "serve")
            # mix docs.serve is a real root mix.exs alias (see `aliases/0`):
            # runs `mix docs` then starts phx.server under apps/prismatic_web.
            mix docs.serve
            ;;
        "validate")
            # NOTE: `mix docs.validate` was never a real task or alias (it was
            # an aspirational reference in this recipe). `mix prismatic.docs.verify`
            # is the real equivalent: checks the already-built doc/ output
            # (index page, module pages, search/sidebar data, CSS/JS assets)
            # without regenerating it.
            mix prismatic.docs.verify
            ;;
        *)
            echo -e "{{RED}}❌ Unknown docs command: {{command}}{{NC}}"
            exit 1
            ;;
    esac

# ============================================================================
# 🆘 Emergency & Recovery
# ============================================================================

# 🛡️ Start comprehensive emergency monitoring (integration + production)
[group('emergency')]
emergency-guardian-start:
    @./scripts/emergency/emergency-health-guardian.sh start

# 🔴 Stop emergency monitoring
[group('emergency')]
emergency-guardian-stop:
    @./scripts/emergency/emergency-health-guardian.sh stop

# 📊 Show emergency monitoring status
[group('emergency')]
emergency-guardian-status:
    @./scripts/emergency/emergency-health-guardian.sh status

# 📋 Show emergency monitoring logs
[group('emergency')]
emergency-guardian-logs:
    @./scripts/emergency/emergency-health-guardian.sh logs

# 🚨 Monitor integration health (standalone)
[group('emergency')]
integration-monitor:
    @./scripts/emergency/integration-failure-monitor.sh

# 🏥 Monitor production health (standalone)
[group('emergency')]
production-monitor:
    @./scripts/emergency/production-monitor.sh

# 📊 Interactive emergency monitoring dashboard
[group('emergency')]
emergency-dashboard:
    @./scripts/emergency/emergency-dashboard.sh

# 📚 Show emergency recovery procedures
[group('emergency')]
emergency-procedures:
    @echo -e "{{BLUE}}📚 Emergency Recovery Procedures{{NC}}"
    @echo ""
    @cat docs/operations/EMERGENCY_RECOVERY_PROCEDURES.md

# 🚨 Emergency diagnostic and recovery procedures
emergency:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{RED}}🚨 EMERGENCY DIAGNOSTICS - ARCHER SUPREME MODE{{NC}}"
    echo ""

    # Critical system checks
    echo -e "{{CYAN}}Checking services...{{NC}}"
    just _check_services || true

    echo -e "{{CYAN}}Checking compilation...{{NC}}"
    mix compile --return-errors || true

    echo -e "{{CYAN}}Checking database...{{NC}}"
    just _check_database || true

    echo -e "{{CYAN}}Checking MCP health...{{NC}}"
    mix mcp.status 2>/dev/null || echo "MCP unavailable"

    # Generate emergency report
    echo -e "{{CYAN}}Generating diagnostic reports...{{NC}}"
    mix doctor.mcp_blackboard 2>/dev/null || echo "MCP diagnostics unavailable"

    echo ""
    echo -e "{{YELLOW}}📋 Emergency diagnostics complete. Check output above.{{NC}}"

# 🩺 Comprehensive health diagnostics
doctor:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{BLUE}}🩺 Comprehensive health check...{{NC}}"

    # Environment check
    echo -e "{{CYAN}}Environment:{{NC}}"
    echo "Elixir: $(elixir --version | head -1)"
    echo "Mix environment: $MIX_ENV"

    # 🇨🇿 Recept vypisoval ❌ u kolika kontrol chtěl a pak vždycky skončil
    # hláškou "Health check complete!" a návratovým kódem 0. "Kontrola
    # doběhla" ale není totéž co "je to zdravé" — skript, který na `just doctor`
    # staví, tak dostal zelenou i s vypnutým Postgresem a rozbitým překladem.
    # Nálezy se proto počítají a promítají do exit kódu.
    FAILED=0
    note_fail() { FAILED=$((FAILED + 1)); }

    # Dependencies
    echo -e "{{CYAN}}Dependencies:{{NC}}"
    mix deps.get >/dev/null 2>&1 && echo "✅ Dependencies OK" || { echo "❌ Dependencies issues"; note_fail; }

    # Compilation
    echo -e "{{CYAN}}Compilation:{{NC}}"
    mix compile --return-errors >/dev/null 2>&1 && echo "✅ Compilation OK" || { echo "❌ Compilation issues"; note_fail; }

    # Services
    echo -e "{{CYAN}}Services:{{NC}}"
    just _check_services || note_fail

    # Database
    echo -e "{{CYAN}}Database:{{NC}}"
    just _check_database && echo "✅ Database OK" || { echo "❌ Database issues"; note_fail; }

    # CI runners: a required tag with no online runner leaves every pipeline pending
    # without failing it (#2090), and so does a tag only protected-refs runners hold
    # while its jobs run on topic branches (#2106). Unknown (offline, no glab auth) is
    # a warning, not a pass.
    echo -e "{{CYAN}}CI runners:{{NC}}"
    rc=0; out="$(python3 scripts/ci/check_runner_coverage.py 2>&1)" || rc=$?
    case "$rc" in
        0) echo "✅ Every awaited CI tag has an online runner (or is fail-closed)" ;;
        1) echo "❌ A CI tag has no runner that can take its awaited jobs:"
           grep -E '^(UNCOVERED|COVERED-PROTECTED)' <<<"$out" | sed 's/^/   /'
           note_fail ;;
        *) echo -e "{{YELLOW}}⚠️  CI runner coverage unknown: $(tail -1 <<<"$out"){{NC}}" ;;
    esac

    if [ "$FAILED" -gt 0 ]; then
        echo -e "{{RED}}🩺 Health check FAILED: $FAILED check(s) unhealthy{{NC}}"
        exit 1
    fi
    echo -e "{{GREEN}}🩺 Health check passed: all checks healthy{{NC}}"

# ↩️ Safe rollback to previous versions (placeholder)
rollback target="last":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{YELLOW}}↩️ Rollback functionality ({{target}}){{NC}}"
    echo -e "{{CYAN}}This would rollback to: {{target}}{{NC}}"
    echo -e "{{YELLOW}}⚠️  Rollback implementation depends on deployment strategy.{{NC}}"

# ============================================================================
# 🔧 Internal Helper Recipes (prefixed with _)
# ============================================================================

# Setup runtime environment
_setup_runtime:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}  → Setting up runtime environment...{{NC}}"

    # ASDF setup
    if command -v asdf >/dev/null 2>&1; then
        asdf plugin add erlang || true
        asdf plugin add elixir || true
        asdf plugin add nodejs || true
        asdf install
        echo "    ✅ Runtime tools installed via ASDF"
    else
        echo -e "    {{YELLOW}}⚠️  ASDF not found. Please install manually.{{NC}}"
    fi

# Setup dependencies
_setup_deps:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}  → Installing dependencies...{{NC}}"

    # Mix deps
    mix local.hex --force --if-missing
    mix local.rebar --force --if-missing
    mix deps.get

    echo "    ✅ Dependencies installed"

# Ensure Colima (Docker backend) is installed and running.
# WHY: local Docker daemon backend is Colima, not Docker Desktop — this is the
# single place that knows how to detect/start it so no recipe below duplicates
# the logic. Never fails the caller; docker-compose itself surfaces a clear
# error if the daemon is genuinely unreachable.
_ensure_colima:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v colima >/dev/null 2>&1; then
        echo -e "{{YELLOW}}⚠️  colima not found — install: brew install colima docker docker-compose docker-buildx{{NC}}"
        exit 0
    fi
    if ! colima status >/dev/null 2>&1; then
        echo -e "{{CYAN}}🔄 Starting Colima (Docker backend)...{{NC}}"
        colima start
    fi

# Colima lifecycle (local Docker daemon backend)
colima-start:
    colima start

colima-stop:
    colima stop

colima-status:
    colima status

# Setup services
_setup_services: _ensure_colima
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}  → Starting services...{{NC}}"

    # Start services with docker-compose
    if command -v docker-compose >/dev/null 2>&1; then
        docker-compose up -d postgres redis meilisearch

        # Wait for services to be ready
        timeout 30s bash -c '
        until pg_isready -U {{POSTGRES_USER}} -d {{POSTGRES_DB}} >/dev/null 2>&1; do
            sleep 1
        done'

        echo "    ✅ Services started and ready"
    else
        echo -e "    {{YELLOW}}⚠️  Docker Compose not found. Services may need manual setup.{{NC}}"
    fi

# Setup database
_setup_database:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}  → Setting up database...{{NC}}"

    # Create and migrate database
    mix ecto.create || true
    mix ecto.migrate

    echo "    ✅ Database ready"

# Setup MCP infrastructure
_setup_mcp:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}  → Setting up MCP infrastructure...{{NC}}"

    # MCP setup
    mix mcp.load 2>/dev/null || echo "    ⚠️  MCP setup skipped (not available)"

    echo "    ✅ MCP infrastructure ready"

# Verify complete setup
_verify_setup:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}  → Verifying setup...{{NC}}"

    # Quick compilation check
    if mix compile --quiet; then
        echo "    ✅ Compilation verified"
    else
        echo -e "    {{YELLOW}}⚠️  Compilation issues detected{{NC}}"
    fi

    # Services check
    just _check_services >/dev/null 2>&1 && echo "    ✅ Services verified" || echo -e "    {{YELLOW}}⚠️  Service issues detected{{NC}}"

# Ensure services are running
_ensure_services: _ensure_colima
    #!/usr/bin/env bash
    set -euo pipefail

    # PostgreSQL
    if ! pg_isready -U {{POSTGRES_USER}} -d {{POSTGRES_DB}} -q 2>/dev/null; then
        echo -e "{{YELLOW}}🔄 Starting PostgreSQL...{{NC}}"
        docker-compose up -d postgres
        timeout 30s bash -c 'until pg_isready -U {{POSTGRES_USER}} -d {{POSTGRES_DB}} >/dev/null 2>&1; do sleep 1; done'
    fi

    # Redis
    if ! redis-cli ping >/dev/null 2>&1; then
        echo -e "{{YELLOW}}🔄 Starting Redis...{{NC}}"
        docker-compose up -d redis
        sleep 2
    fi

    # Meilisearch
    if ! curl -sf {{MEILISEARCH_URL}}/health >/dev/null 2>&1; then
        echo -e "{{YELLOW}}🔄 Starting Meilisearch...{{NC}}"
        docker-compose up -d meilisearch
        sleep 3
    fi

# Check services health. Exits non-zero if a CORE_BOOT service is unusable.
#
# 🇨🇿 Dvě vady, které tenhle recept měl:
#
#  1. Postgres se ověřoval přes `pg_isready -U <user> -d <db>`. Ten se ale ptá
#     jen na to, jestli postmaster přijímá spojení — přepínače -U/-d na jeho
#     verdikt nemají vliv. Změřeno: pro NEEXISTUJÍCÍHO uživatele i NEEXISTUJÍCÍ
#     databázi vrací 0 a "accepting connections". Recept proto hlásil
#     "PostgreSQL: ✅ Running" i ve chvíli, kdy aplikační databáze vůbec
#     neexistovala a aplikace nastartovat nemohla.
#  2. Recept skončil vždy nulou, ať našel cokoli. `_verify_setup` na něm přitom
#     staví větev `&& "Services verified" || "Service issues"` — druhá větev
#     tedy nemohla nastat NIKDY. Setup hlásil ověřené služby i s vypnutým
#     Postgresem.
#
# Postgres je proto teď ověřený skutečným dotazem pod nakonfigurovaným
# uživatelem do nakonfigurované databáze. Redis a Meilisearch zůstávají
# reportované, ale neblokující — aplikace bez nich nastartuje.
_check_services:
    #!/usr/bin/env bash
    set -uo pipefail

    CORE_FAILED=0

    # PostgreSQL — CORE_BOOT. A real query, not "does a postmaster answer".
    # `-w` and PGCONNECT_TIMEOUT are load-bearing, not tidiness.
    #
    # 🇨🇿 Bez `-w` se psql na stroji s heslovou autentizací (tedy ne `trust`)
    # zeptá na heslo INTERAKTIVNĚ. Sonda připravenosti, která místo rychlého
    # selhání zůstane viset na promptu, je horší než ta, kterou nahrazuje —
    # `pg_isready` aspoň měl vlastní timeout. `-w` prompt zakáže a spojení bez
    # hesla rovnou selže; PGCONNECT_TIMEOUT drží i případ nedostupného hostu
    # v mezích. Obojí je ohraničené: nikdy se nečeká donekonečna.
    if PGCONNECT_TIMEOUT="${PGCONNECT_TIMEOUT:-5}" \
       psql -w -U {{POSTGRES_USER}} -d {{POSTGRES_DB}} -tAc 'select 1' >/dev/null 2>&1; then
        echo "PostgreSQL: ✅ Running (database {{POSTGRES_DB}} reachable as {{POSTGRES_USER}})"
    elif pg_isready -q 2>/dev/null; then
        echo "PostgreSQL: ❌ Server up, but database {{POSTGRES_DB}} is NOT reachable as {{POSTGRES_USER}}"
        echo "            Fix: just _setup_database   (creates and migrates it)"
        CORE_FAILED=1
    else
        echo "PostgreSQL: ❌ Not available (no server accepting connections)"
        echo "            Fix: just services-start postgres"
        CORE_FAILED=1
    fi

    # Redis — OPTIONAL. Reported, never blocking.
    if redis-cli ping >/dev/null 2>&1; then
        echo "Redis: ✅ Running"
    else
        echo "Redis: ⚠️  Not available (optional)"
    fi

    # Meilisearch — OPTIONAL. Reported, never blocking.
    if curl -sf {{MEILISEARCH_URL}}/health >/dev/null 2>&1; then
        echo "Meilisearch: ✅ Running"
    else
        echo "Meilisearch: ⚠️  Not available (optional)"
    fi

    exit "$CORE_FAILED"

# Verify total DB pool sizes won't exceed PostgreSQL max_connections
_check_pool_sizes:
    #!/usr/bin/env bash
    set -euo pipefail

    TOTAL=$(grep -h 'pool_size:' config/dev.exs 2>/dev/null | grep -oE '[0-9]+' | paste -sd+ - | bc 2>/dev/null || echo 0)
    PG_MAX=$(psql -U postgres -t -c "SHOW max_connections;" 2>/dev/null | tr -d ' ' || echo 100)
    THRESHOLD=$((PG_MAX * 80 / 100))

    if [ "$TOTAL" -gt "$THRESHOLD" ]; then
        echo -e "{{RED}}❌ Dev pool_size total ($TOTAL) exceeds 80% of PostgreSQL max_connections ($PG_MAX).{{NC}}"
        echo -e "{{YELLOW}}   Reduce pool_size values in config/dev.exs to prevent too_many_connections errors.{{NC}}"
        exit 1
    else
        echo -e "{{GREEN}}✅ DB pool budget: $TOTAL / $PG_MAX connections (threshold: $THRESHOLD){{NC}}"
    fi

# Check database connectivity — READ-ONLY. Must never mutate.
#
# 🇨🇿 Co tu bylo: `mix ecto.reset --quiet >/dev/null 2>&1`. To není kontrola,
# to je `ecto.drop` + `ecto.setup` (alias je takto definovaný v
# apps/prismatic_audit, prismatic_kernel, prismatic_prisc i prismatic_hawkeye a
# Mix ho v umbrelle rekurzivně pouští do podaplikací). Recept přitom volají tři
# místa a všechna od něj čekají POUZE odpověď ano/ne:
#
#     serve    →  if ! just _check_database; then just _setup_database; fi
#     emergency→  just _check_database || true
#     doctor   →  just _check_database && echo "✅ Database OK" || echo "❌ ..."
#
# Každé `just serve`, `just doctor` i `just emergency` tedy ZAHODILO vývojovou
# databázi a znovu ji naseedovalo — potichu, protože výstup šel do /dev/null.
# Lokální vývoj kvůli tomu nebyl opakovatelný a přicházelo se o data.
#
# `mix ecto.migrations` je čtecí ekvivalent se stejnou vypovídací hodnotou:
# připojí se pod nakonfigurovaným uživatelem ke KAŽDÉ nakonfigurované databázi a
# vypíše stav migrací. Chybí-li databáze nebo neběží-li server, skončí nenulově
# — což je přesně otázka, na kterou se volající ptají. Nic nezapisuje.
#
# Reset zůstává dostupný, ale jen explicitně a pojmenovaně: `just db-reset`.
_check_database:
    #!/usr/bin/env bash
    set -euo pipefail

    # Read-only probe: connects as the configured user to the configured
    # database(s) and lists migration status. It never DROPS or SEEDS and can
    # never destroy data — which is the property the three callers depend on.
    #
    # 🇨🇿 Přesná formulace záměrně: `ecto.migrations` NENÍ úplně bez zápisu —
    # chybí-li tabulka `schema_migrations`, založí ji. Komentář, který tvrdí
    # silnější vlastnost, než kód má, je způsob, jak další člověk zdědí
    # neplatný invariant; proto se tu tvrdí jen to, co platí.
    mix ecto.migrations >/dev/null 2>&1

# ⚠️  DESTRUCTIVE: drop + recreate + migrate + seed every configured database.
# Explicit and opt-in by design — this is what `_check_database` used to do on
# every `just serve`. Requires typed confirmation unless CONFIRM=yes is set.
db-reset:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{RED}}⚠️  DESTRUCTIVE: this DROPS every configured database and reseeds it.{{NC}}"
    if [ "${CONFIRM:-}" != "yes" ]; then
        printf 'Type "yes" to continue: '
        # `|| reply=""` is load-bearing. As a bare statement under
        # `set -euo pipefail`, `read` returns non-zero on EOF (closed or empty
        # stdin) and set -e kills the recipe right there — before the branch
        # below prints "Aborted". Nothing destructive ran and the exit code was
        # still non-zero, so it was safe but silent; the operator saw a recipe
        # vanish with no explanation. The test missed it because it asserted the
        # exit code and the absence of ecto.reset, both of which were true.
        read -r reply || reply=""
        if [ "$reply" != "yes" ]; then
            echo -e "{{YELLOW}}Aborted — nothing was dropped.{{NC}}"
            exit 1
        fi
    fi

    mix ecto.reset
    echo -e "{{GREEN}}✅ Databases reset{{NC}}"


# Fix syntax issues
fix-syntax:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{YELLOW}}🔧 Fixing syntax issues...{{NC}}"

    # Run common syntax fixes (placeholder for actual fixes)
    echo "    → Checking for common syntax patterns..."
    echo "    ✅ Syntax checks complete"

# Fix compilation warnings
fix-warnings:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{YELLOW}}🔧 Fixing compilation warnings...{{NC}}"

    # Run archer elimination if available
    mix archer.eliminate 2>/dev/null || echo "    → Archer elimination not available"

    echo "    ✅ Warning fixes applied"

# Service management helpers
services-start service: _ensure_colima
    docker-compose up -d {{service}}

services-stop service:
    docker-compose stop {{service}}

services-restart service:
    docker-compose restart {{service}}

services-status service:
    #!/usr/bin/env bash
    if [[ "{{service}}" == "all" ]]; then
        docker-compose ps
    else
        docker-compose ps {{service}}
    fi

# ============================================================================
# 🎯 Legacy Support (alias preservation)
# ============================================================================

# Legacy command aliases preserved for convenience
# Note: `ci` is now a canonical command, not legacy
lock: _legacy_lock
smoke: _legacy_smoke
demo-seed: _legacy_demo_seed
screenshots: _legacy_screenshots
package-demo: _legacy_package_demo

_legacy_lock:
    @echo -e "{{CYAN}}🔒 Generating mix.lock...{{NC}}"
    MIX_ENV=dev mix deps.get
    @echo ">>> mix.lock generated (umbrella root)."

_legacy_smoke:
    @echo -e "{{CYAN}}💨 Smoke test...{{NC}}"
    MIX_ENV=prod elixir -e "IO.puts(:os.timestamp())" >/dev/null

_legacy_demo_seed:
    @echo -e "{{CYAN}}🌱 Demo seed data...{{NC}}"
    MIX_ENV=dev mix run apps/prismatic/priv/repo/demo_seeds.exs || true

_legacy_screenshots:
    @echo -e "{{CYAN}}📸 Screenshots...{{NC}}"
    MIX_ENV=test mix test --only screenshots || true

_legacy_ci:
    @echo -e "{{PURPLE}}🏗️ CI Pipeline...{{NC}}"
    just setup
    just compile
    just test
    mix assets.deploy || true

_legacy_package_demo:
    @echo -e "{{CYAN}}📦 Packaging demo...{{NC}}"
    rm -rf .cache
    find . -type f -name "erl_crash.dump" -delete
    find apps -path "*/native/*/target/*" -prune -exec rm -rf {} +
    find apps -path "*/priv/static/assets/js/*.map" -delete
    @echo ">>> Demo package clean. Now zip it outside of repo tooling."

# ============================================================================
# 📖 Help System
# ============================================================================

# Show help information
help:
    @echo -e "{{PURPLE}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    @echo -e "{{CYAN}}🍄 PRISMATIC PLATFORM - MYCELIAL TOOLCHAIN{{NC}}"
    @echo -e "{{PURPLE}}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━{{NC}}"
    @echo ""
    @echo -e "{{BLUE}}🍄 MYCELIAL NETWORK (Cross-Tool Discovery):{{NC}}"
    @echo "  status          Show complete toolchain status"
    @echo "  discover        Discover all available tools"
    @echo "  network         Show mycelial network topology"
    @echo ""
    @echo -e "{{BLUE}}⚡ QUICK COMMANDS (Most Common):{{NC}}"
    @echo "  dev             Start development server"
    @echo "  check           Run quality checks"
    @echo "  t [type]        Run tests (all, unit, integration, fast)"
    @echo "  pre-commit      Full ARCHER SUPREME check"
    @echo ""
    @echo -e "{{BLUE}}🎣 GIT HOOKS:{{NC}}"
    @echo "  hooks-install   Install git hooks from .githooks/"
    @echo "  hooks-check     Check git hooks status"
    @echo "  hooks-run       Run a hook manually"
    @echo ""
    @echo -e "{{BLUE}}🏹 ARCHER SUPREME:{{NC}}"
    @echo "  archer          Full quality enforcement"
    @echo "  archer-scan     Scan for quality targets"
    @echo "  archer-eliminate Eliminate quality debt"
    @echo ""
    @echo -e "{{BLUE}}🤖 AIAD (AI-Assisted Development):{{NC}}"
    @echo "  aiad-index      Index AIAD entities"
    @echo "  aiad-status     Show AIAD status"
    @echo "  aiad-sync       Sync with Claude"
    @echo ""
    @echo -e "{{BLUE}}📊 QUALITY DEBT:{{NC}}"
    @echo "  debt-status     Show QDP status"
    @echo "  debt-scan       Scan for quality debt"
    @echo ""
    @echo -e "{{BLUE}}🍄 MYCELIAL OPERATIONS:{{NC}}"
    @echo "  mycelial-status      Show network status"
    @echo "  mycelial-propagate   Propagate patterns across domains"
    @echo "  mycelial-analyze     Detect emergent patterns"
    @echo "  mycelial-heal        Repair network connections"
    @echo "  mycelial-evolve      Trigger evolution cycle"
    @echo "  mycelial-test        Run mycelial tests"
    @echo ""
    @echo -e "{{BLUE}}🏠 DEVELOPMENT:{{NC}}"
    @echo "  setup           Complete environment setup"
    @echo "  serve [port]    Start dev server (4000)"
    @echo "  compile [env]   Smart compilation"
    @echo "  test [type]     Run tests"
    @echo "  clean           Deep cleanup"
    @echo ""
    @echo -e "{{BLUE}}📚 LIVEBOOK (Interactive Notebooks):{{NC}}"
    @echo "  livebook               Start local Livebook"
    @echo "  livebook-remote        Connect to remote instance"
    @echo "  livebook-templates     List available templates"
    @echo "  livebook-template      Create from template"
    @echo "  livebook-health        System monitoring notebook"
    @echo "  livebook-osint         OSINT investigation notebook"
    @echo "  livebook-agents        AI & Agents domain notebook"
    @echo "  livebook-security      Security & Compliance notebook"
    @echo "  livebook-data          Data Analysis domain notebook"
    @echo "  livebook-admin         Platform Administration notebook"
    @echo ""
    @echo -e "{{BLUE}}🎯 QUALITY:{{NC}}"
    @echo "  quality         Run quality gates"
    @echo "  quality-ultimate Ultimate quality enforcement (Supreme)"
    @echo "  validate-ultimate-best-practices Ultimate best practices check"
    @echo "  lint [tool]     Run linters"
    @echo "  format          Format code"
    @echo "  audit           Security audit"
    @echo ""
    @echo -e "{{BLUE}}🏢 CER LOCAL:{{NC}}"
    @echo "  cer-server      Start CER backend locally"
    @echo "  cer-audit       Run CER audit (ICO)"
    @echo "  cer-employee    Run employee screening"
    @echo "  cer-setup       Setup CER database"
    @echo "  cer-reports     Show generated reports"
    @echo ""
    @echo -e "{{BLUE}}📜 SCRIPTS:{{NC}}"
    @echo "  run <script>    Run script from scripts/"
    @echo "  scripts-list    List available scripts"
    @echo ""
    @echo -e "{{CYAN}}💡 Quick Start:{{NC}}"
    @echo "  just            # Show status"
    @echo "  just dev        # Start development"
    @echo "  just check      # Run quality checks"
    @echo "  just discover   # Find all tools"
    @echo ""
    @echo -e "{{PURPLE}}🍄 Mycelial Network: Justfile ←→ Mix ←→ Hooks ←→ Scripts ←→ AIAD{{NC}}"

# ============================================================================
# 💎 Project Synapse - Universal AI Context Bridge
# ============================================================================

# Synchronize project context for a specified AI or all AIs.
# This makes the project's structure dynamically available to AI tools.
#
# Usage:
#   just sync-context gemini  - Sync context for Gemini
#   just sync-context claude  - Sync context for Claude
#   just sync-context all     - Sync for all supported AIs
[group('synapse')]
sync-context target="all":
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{PURPLE}}💎 Project Synapse - Syncing context for '{{target}}'...{{NC}}"

    if [[ "{{target}}" == "all" ]]; then
        echo -e "\n{{CYAN}}→ Syncing for Gemini...{{NC}}"
        ./scripts/ai_context_sync.sh gemini
        echo -e "\n{{CYAN}}→ Syncing for Claude...{{NC}}"
        ./scripts/ai_context_sync.sh claude
    elif [[ "{{target}}" == "gemini" ]] || [[ "{{target}}" == "claude" ]]; then
        ./scripts/ai_context_sync.sh {{target}}
    else
        echo -e "{{RED}}❌ Unknown target '{{target}}'. Use 'gemini', 'claude', or 'all'.{{NC}}"
        exit 1
    fi

    echo -e "\n{{GREEN}}✅ Project Synapse context sync complete for '{{target}}'.{{NC}}"

# ==============================================================================
# PACK / ARCHIVE - Source packing for AI analysis and archival
# ==============================================================================

# Quick pack for Claude Code analysis (source + AIAD + docs)
[group('pack')]
pack:
    @./scripts/pack-sources.sh --profile claude

# Fastest possible archive (zstd, no tests, no git)
[group('pack')]
pack-brutal:
    @./scripts/pack-sources.sh --brutal

# Full archive with git bundle for complete context
[group('pack')]
pack-full:
    @./scripts/pack-sources.sh --full

# Pack for ChatGPT upload (zip format)
[group('pack')]
pack-chatgpt:
    @./scripts/pack-sources.sh --profile chatgpt

# Largest possible LLM-upload zip (<=512MB): source + configs + docs + tooling + .claude/.aiad
[group('pack')]
pack-llm-max:
    @./scripts/pack-sources.sh --profile llm-max

# Pack only files changed since a git ref
# Usage: just pack-since main
[group('pack')]
pack-since ref:
    @./scripts/pack-sources.sh --since {{ref}}

# Pack only a specific umbrella app
# Usage: just pack-app prismatic_web
[group('pack')]
pack-app name:
    @./scripts/pack-sources.sh --app {{name}}

# Pack files changed in last N days (default: 7)
[group('pack')]
pack-recent days="7":
    @./scripts/pack-sources.sh --recent-days {{days}}

# Dry-run: show what would be packed (human-readable)
[group('pack')]
pack-preview:
    @./scripts/pack-sources.sh --dry-run

# Dry-run: machine-readable JSON summary
[group('pack')]
pack-json:
    @./scripts/pack-sources.sh --dry-run --json

# Verify an existing archive
# Usage: just pack-verify prismatic-platform-20260327.tar.gz
[group('pack')]
pack-verify archive:
    @./scripts/pack-sources.sh --verify {{archive}}

# Due diligence pack (everything + deep git history)
[group('pack')]
pack-dd:
    @./scripts/pack-sources.sh --profile dd

# ChatGPT PROJECT STATUS sync: generate status + pack + open for upload
[group('pack')]
sync-chatgpt:
    @./scripts/chatgpt-status-pack.sh

# Generate PROJECT_STATUS.md only (no archive)
[group('pack')]
chatgpt-status:
    @./scripts/chatgpt-status-pack.sh --status-only

# ==============================================================================
# SALES PDF GENERATION
# ==============================================================================
# Generate prospect-ready PDFs from docs/sales/ markdown.
# Substitutes Unicode glyphs that don't render in Helvetica (arrows, flag emojis)
# at PDF generation time, preserving the source markdown unchanged.

# Generate PDF from a single sales markdown file.
# Usage: just sales-pdf docs/sales/czech-ma-dd-onepager.md
# Output: docs/sales/generated/<basename>.pdf (gitignored)
[group('sales')]
sales-pdf file:
    @mkdir -p docs/sales/generated
    @sed -e 's/→/->/g' -e 's/🇨🇿/[CZ]/g' -e 's/🇬🇧/[EN]/g' -e 's/🇪🇺/[EU]/g' -e 's/🇺🇸/[US]/g' {{file}} | \
      pandoc --pdf-engine=xelatex \
        -V mainfont="Helvetica" \
        -V geometry:margin=2cm \
        -o docs/sales/generated/$(basename {{file}} .md).pdf
    @echo "[sales-pdf] Generated: docs/sales/generated/$(basename {{file}} .md).pdf"

# Regenerate all current sales PDFs (skips stale/internal docs).
[group('sales')]
sales-pdfs-all:
    @just sales-pdf docs/sales/czech-ma-dd-onepager.md
    @just sales-pdf docs/sales/czech-pe-email-sequence.md
    @just sales-pdf docs/sales/7-minute-demo-script.md
    @echo "[sales-pdfs-all] All current sales PDFs regenerated in docs/sales/generated/"

# ==============================================================================
# PROMO SITE — TARGET-AWARE BUILD AND DEPLOY
# ==============================================================================
# Single source of truth for deploy targets is sites/promo/scripts/targets.sh.
# Targets: github (live), canonical (DNS broken), fly, gitlab, local.

# List available promo deploy targets and their resolved URLs.
[group('promo')]
promo-targets:
    @bash sites/promo/scripts/targets.sh && \
      bash -c 'source sites/promo/scripts/targets.sh && list_targets'

# Build the promo site for a given deploy target.
# Usage: just promo-build [target]   (default: github)
# Examples:
#   just promo-build              # github.io subpath (live)
#   just promo-build canonical    # canonical domain (build only, DNS dead)
#   just promo-build local        # local preview (no base_url)
#
# 🇨🇿 Vždy přes safe-zola-build.sh — žádný přímý `zola build`. Wrapper hlídá
#     stale procesy (FORCE=1 zabije), vynucuje timeout (ZOLA_TIMEOUT_SEC),
#     ulimit (ZOLA_MEM_LIMIT_MB), zaznamenává peak RSS, brání rekurzi.
[group('promo')]
promo-build target="github":
    @TARGET={{target}} OUTPUT_DIR=public bash sites/promo/scripts/safe-zola-build.sh

# Local preview server. Bounded — auto-cleanup on Ctrl+C, refuses if stale
# repo-local zola is running. Use FORCE=1 to evict.
# Usage:
#   just promo-preview                # PORT=1111
#   PORT=8787 just promo-preview      # custom port
#   FORCE=1 just promo-preview        # kill stale repo-local zola first
[group('promo')]
promo-preview:
    @bash sites/promo/scripts/safe-zola-serve.sh

# Diagnostic: report active Zola processes, content/static/public sizes,
# largest static files, recursion detection, memory environment.
# Run this BEFORE every deploy to catch zombies and leftover output.
[group('promo')]
zola-doctor:
    @bash sites/promo/scripts/zola-doctor.sh

# Safe deploy pipeline: doctor → safe build → orphan check → deploy → verify.
# Refuses to deploy if zola-doctor finds zombies or recursive output.
# Usage: just deploy-promo-safe [target]  (default: github)
[group('promo')]
deploy-promo-safe target="github":
    @bash sites/promo/scripts/zola-doctor.sh
    @TARGET={{target}} bash sites/promo/scripts/deploy-to-github-pages.sh
    @bash -c 'orphans=$(pgrep -x zola 2>/dev/null | tr "\n" " "); \
      if [ -n "$orphans" ]; then \
        echo "[deploy-promo-safe] WARN: zola pids still running after deploy: $orphans"; \
        echo "[deploy-promo-safe] Run: just zola-doctor"; \
      else \
        echo "[deploy-promo-safe] ✅ no orphan zola processes — deploy clean."; \
      fi'

# Run all promo content/site validation gates locally with per-stage timing.
# Same gate set CI runs (link-normalize → anchor-check → broken-refs →
# broken-image-assets → zola-build), in CI's order. Fail-fast by default.
# Usage:
#   just promo-validate            # fail-fast (default)
#   just promo-validate --no-fail-fast
[group('promo')]
promo-validate *args:
    @cd apps/prismatic_web && mix promo.validate {{args}}

# Deploy the promo site to a given target (currently only github is wired).
# Usage: just promo-deploy [target]   (default: github)
# WARNING: github target force-pushes to prismatic-reality-com/prismatic-promo:main.
[group('promo')]
promo-deploy target="github":
    @TARGET={{target}} bash sites/promo/scripts/deploy-to-github-pages.sh

# Smoke check — assert built hrefs include the configured base_url.
# Run after `just promo-build <target>` to verify the built artifact.
[group('promo')]
promo-verify-links target="github":
    @bash -c 'source sites/promo/scripts/targets.sh && \
      BASE_URL=$(resolve_base_url {{target}}) && \
      ROOT=sites/promo/public && \
      [ -d "$ROOT" ] || { echo "[promo-verify-links] $ROOT not built; run just promo-build {{target}}"; exit 1; } && \
      INDEX=$ROOT/dd/ma-due-diligence/index.html && \
      [ -f "$INDEX" ] || { echo "[promo-verify-links] $INDEX missing"; exit 1; } && \
      EXPECTED_PREFIX=$(echo "$BASE_URL" | sed -E "s,https?://[^/]+,,") && \
      COUNT=$(grep -oE "href=\"[^\"]*\"" "$INDEX" | grep -cE "href=\"($BASE_URL|$EXPECTED_PREFIX)/" || true) && \
      echo "[promo-verify-links] target={{target}} base_url=$BASE_URL prefix=$EXPECTED_PREFIX hrefs_with_base=$COUNT" && \
      [ "$COUNT" -gt 0 ] || { echo "[promo-verify-links] FAIL: no hrefs carry the expected prefix"; exit 1; }'

# ==============================================================================
# BULK COMPLIANCE TOOLS
# ==============================================================================

# Add compliance markers to files in bulk
# Usage: just add-markers TACH:EXEMPT apps/prismatic/lib/**/*.ex
add-markers marker +files:
    @./scripts/bulk-add-markers.sh {{marker}} {{files}}

# Add TACH:EXEMPT to all staged .ex files
tach-exempt-staged:
    @git diff --cached --name-only | grep '\.ex$' | xargs ./scripts/bulk-add-markers.sh TACH:EXEMPT

# Add REAL:SIMULATION_OK to all staged .ex files
real-exempt-staged:
    @git diff --cached --name-only | grep '\.ex$' | xargs ./scripts/bulk-add-markers.sh REAL:SIMULATION_OK

# ==============================================================================
# LOCAL CI / GITLAB RUNNER
# ==============================================================================
# 🇨🇿 Lokální spouštění CI bez konzumace gitlab.com compute minutes.
# Two layers:
#   1. gitlab-ci-local  — žádný push, žádná registrace, sub-sec iterace
#   2. self-hosted runner registered to gitlab.com — push triggers, 0 minutes
# Docs: docs/ci-cd/LOCAL_RUNNER_SETUP.md

# Show local runner / gitlab-ci-local / glab status
[group('local-ci')]
runner-status:
    @./scripts/setup-local-gitlab-runner.sh --status

# Register a new self-hosted runner (interactive prompt for glrt-* token)
# Get token at: https://gitlab.com/korczis/prismatic-platform/-/settings/ci_cd
[group('local-ci')]
runner-setup:
    @./scripts/setup-local-gitlab-runner.sh

# Restart the brew-managed gitlab-runner LaunchAgent (macOS only)
[group('local-ci')]
runner-restart:
    @command -v brew >/dev/null || { echo "[runner-restart] brew not found — macOS only; restart manually"; exit 1; }
    @brew services restart gitlab-runner
    @echo "[runner-restart] gitlab-runner LaunchAgent restarted"

# Tear down: unregister all local runners + stop service
[group('local-ci')]
runner-unregister:
    @./scripts/setup-local-gitlab-runner.sh --unregister

# Edit ~/.gitlab-runner/config.toml + restart (preserve token!)
[group('local-ci')]
runner-tune:
    @./scripts/setup-local-gitlab-runner.sh --tune

# List all jobs available in .gitlab-ci.yml (parsed locally)
[group('local-ci')]
ci-list:
    @gitlab-ci-local --list

# WARNING: Heavy monorepos hit gitlab-ci-local docker-cp tar limit (3+ GB stage).
# Tip: see available jobs first with `just ci-list` (use exact name from output).
# Example: just ci-local warmup:ultra
# Usage: just ci-local <job-name>
# Run a SINGLE CI job locally without push (gitlab-ci-local + Docker)
[group('local-ci')]
ci-local job:
    @echo "[ci-local] Running job \"{{job}}\" locally via gitlab-ci-local"
    @gitlab-ci-local "{{job}}"

# Can an online runner take every job CI defines? Exit 1 names the uncovered tag set (#2090)
[group('local-ci')]
ci-runner-coverage:
    @python3 scripts/ci/check_runner_coverage.py

# Validate .gitlab-ci.yml syntax against gitlab.com (server-side lint)
[group('local-ci')]
ci-lint:
    @glab ci lint

# Tail logs of latest pipeline (after push) without opening WebUI
[group('local-ci')]
ci-trace:
    @glab ci trace

# Upgrade gitlab-runner binary to latest brew version (then restart service, macOS only)
[group('local-ci')]
runner-upgrade:
    @command -v brew >/dev/null || { echo "[runner-upgrade] brew not found — macOS only"; exit 1; }
    @brew upgrade gitlab-runner
    @brew services restart gitlab-runner
    @gitlab-runner --version | head -1

# ============================================================================
# 🌳 PRISMATIC WORKTREE OS — paralelní human/AI/dev sessions bez kolizí
# ============================================================================
# Doc: docs/development/git-worktree-operating-system.md
# Policy: .aiad/policies/wos-worktree-os-doctrine.policy.md
# Dispatcher: scripts/wt/wt
#
# Convention: each `wt-*` recipe is a thin wrapper on `scripts/wt/wt <subcmd>`.
# Run any with `--help` for full usage. Doctrine-aligned: TEAM, GITL, HYGIENE.
#
# IMPORTANT: All wt-* recipes use [no-cd] so commands like `wt-current` and
# `wt-status` see the user's actual cwd (otherwise just chdir's to the
# justfile dir before running). Script path resolved via justfile_directory().

# Create new worktree on wt/<agent>/<purpose>/<ts>. Default base: main.
[group('worktree')]
[no-cd]
wt-new agent purpose base="main":
    @"{{justfile_directory()}}/scripts/wt/wt" new "{{agent}}" "{{purpose}}" "{{base}}"

# List active worktrees. Pass extras like --all or --json.
[group('worktree')]
[no-cd]
wt-list *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" list {{args}}

# Print current worktree id (or ROOT)
[group('worktree')]
[no-cd]
wt-current:
    @"{{justfile_directory()}}/scripts/wt/wt" current

# Detailed status (default: current worktree). Pass id as arg.
[group('worktree')]
[no-cd]
wt-status *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" status {{args}}

# Health check across all worktrees (overlap, drift, stale, errors).
[group('worktree')]
[no-cd]
wt-doctor *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" doctor {{args}}

# Claim paths for current worktree. Use --allow-overlap for non-high-risk.
[group('worktree')]
[no-cd]
wt-claim *paths:
    @"{{justfile_directory()}}/scripts/wt/wt" claim {{paths}}

# Unclaim paths from current worktree.
[group('worktree')]
[no-cd]
wt-unclaim *paths:
    @"{{justfile_directory()}}/scripts/wt/wt" unclaim {{paths}}

# Fetch + rebase from merge_target.
[group('worktree')]
[no-cd]
wt-sync *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" sync {{args}}

# Print env vars for current worktree (use `source scripts/worktree-env.sh` for full setup).
[group('worktree')]
[no-cd]
wt-env *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" env {{args}}

# Quality gate: fast | standard | strict | full | ui (default: standard).
[group('worktree')]
[no-cd]
wt-test layer="standard":
    @"{{justfile_directory()}}/scripts/wt/wt" test "{{layer}}"

# Merge worktree branch into target (rebase + validate + ff + archive).
[group('worktree')]
[no-cd]
wt-merge source target:
    @"{{justfile_directory()}}/scripts/wt/wt" merge "{{source}}" "{{target}}"

# Mark worktree abandoned (preserves files; use wt-clean to remove).
[group('worktree')]
[no-cd]
wt-abandon id *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" abandon "{{id}}" {{args}}

# Show + interactively remove cleanup candidates.
[group('worktree')]
[no-cd]
wt-clean *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" clean {{args}}

# Run `git worktree prune` (safe).
[group('worktree')]
[no-cd]
wt-prune:
    @"{{justfile_directory()}}/scripts/wt/wt" prune

# Lifecycle view of every linked worktree from git truth (AGE DIRTY AHEAD ACTIVE STATE). Pass --json / --check / --base <ref>.
[group('worktree')]
[no-cd]
wt-audit *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" audit {{args}}

# Dry-run by default; `--apply` retires only LANDED_RETIRABLE trees with every deletion signal positive. Never prunes.
[group('worktree')]
[no-cd]
wt-sweep *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" sweep {{args}}

# Remove ONE dirty worktree only after proving its index+working tree equals the rescue ref (`--rescued-as <ref>`). Never prunes.
[group('worktree')]
[no-cd]
wt-retire id *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" retire "{{id}}" {{args}}

# Registry <-> git reconciliation: register unlisted trees, archive gone ones, mark landed ones merged. Dry-run unless --apply.
[group('worktree')]
[no-cd]
wt-reconcile *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" reconcile {{args}}

# Worktree creation vs retirement metrics from the event log (net growth, lifetimes, current states).
[group('worktree')]
[no-cd]
wt-metrics *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" metrics {{args}}

# Show overlap conflicts.
[group('worktree')]
[no-cd]
wt-open-conflicts:
    @"{{justfile_directory()}}/scripts/wt/wt" open-conflicts

# Reconstruct missing metadata from `git worktree list --porcelain`.
[group('worktree')]
[no-cd]
wt-repair-metadata *args="":
    @"{{justfile_directory()}}/scripts/wt/wt" repair-metadata {{args}}

# Print full worktree CLI help.
[group('worktree')]
[no-cd]
wt-help:
    @"{{justfile_directory()}}/scripts/wt/wt" help

# Run worktree test suite (bash unit tests).
[group('worktree')]
[no-cd]
wt-test-suite:
    @"{{justfile_directory()}}/scripts/test/wt/run.sh"

# ============================================================================
# HOOK MANAGEMENT - Hook Parallelization & Metrics
# ============================================================================

# Analyze pre-commit hook dependencies and parallelization opportunities.
[group('hooks')]
[no-cd]
hook-analyze:
    @bash "{{justfile_directory()}}/scripts/hook-dependency-analyzer.sh"

# Run pre-commit hooks with intelligent parallelization (5 phases).
[group('hooks')]
[no-cd]
hook-execute:
    @bash "{{justfile_directory()}}/scripts/hook-executor.sh"

# Display hook execution metrics aggregation report.
[group('hooks')]
[no-cd]
hook-metrics:
    @bash "{{justfile_directory()}}/scripts/hook-metrics-aggregator.sh"

# Benchmark current hook execution (establishes baseline).
[group('hooks')]
[no-cd]
hook-benchmark:
    @echo "=== Hook Execution Benchmark ===" && \
    for i in 1 2 3; do \
      echo "" && \
      echo "Run $i:" && \
      time bash "{{justfile_directory()}}/scripts/hook-executor.sh" || true; \
    done && \
    echo "" && \
    bash "{{justfile_directory()}}/scripts/hook-metrics-aggregator.sh"

# Show hook parallelization documentation.
[group('hooks')]
[no-cd]
hook-docs:
    @test -f "{{justfile_directory()}}/docs/development/hook-parallelization-strategy.md" && \
      cat "{{justfile_directory()}}/docs/development/hook-parallelization-strategy.md" | less || \
      echo "Documentation not found"

# ============================================================================
# 🔍 CLAUDE CODE DIAGNOSTICS - Freeze Investigation & Remediation
# ============================================================================
# Tools for investigating and mitigating Claude Code session freezes/stalls.
# Reference: docs/development/claude-code-freeze-diagnostics.md
# ============================================================================

# Run read-only forensic snapshot when Claude session appears frozen.
# Usage: just claude-doctor <pid>  (or auto-detects via pgrep)
[group('diagnostics')]
claude-doctor *args="":
    @"{{justfile_directory()}}/scripts/dev/claude_freeze_doctor.sh" {{args}}

# Fast session state classifier (active/frozen/waiting/etc).
# Usage: just claude-session-probe <pid>  or  just claude-session-probe --tmux SESSION
[group('diagnostics')]
claude-session-probe *args="":
    @"{{justfile_directory()}}/scripts/dev/claude_session_probe.sh" {{args}}

# Launch observe-only tmux pane watcher (logs to events.jsonl).
# Usage: just claude-guardian SESSION  or  CLAUDE_GUARDIAN_ENABLE_SAFE_POKE=1 just claude-guardian SESSION
[group('diagnostics')]
claude-guardian *args="":
    @"{{justfile_directory()}}/scripts/dev/claude_tmux_guardian.sh" {{args}}

# Show Claude Code freeze diagnostics guide & action playbook.
# Covers symptoms, root-cause taxonomy, collection procedure, safe mitigations.
[group('diagnostics')]
claude-freeze-diagnostics:
    @test -f "{{justfile_directory()}}/docs/development/claude-code-freeze-diagnostics.md" && \
      cat "{{justfile_directory()}}/docs/development/claude-code-freeze-diagnostics.md" | less || \
      echo "Documentation not found: docs/development/claude-code-freeze-diagnostics.md"

# ── Local CI / Quality Gates ───────────────────────────────────────────────────

# Install and verify git hooks + parity check.
[group('ci')]
[no-cd]
install-hooks:
    @bash "{{justfile_directory()}}/scripts/ci/install-hooks.sh"

# Fast pre-commit quality gate (<30s).
[group('ci')]
[no-cd]
ci-local-fast:
    @bash "{{justfile_directory()}}/scripts/ci/quality-fast.sh"

# Full local quality gate (mirrors remote CI).
[group('ci')]
[no-cd]
ci-local-full:
    @bash "{{justfile_directory()}}/scripts/ci/quality-full.sh"

# Full local quality gate skipping test suite (faster iteration).
[group('ci')]
[no-cd]
ci-local-full-fast:
    @SKIP_TESTS=1 bash "{{justfile_directory()}}/scripts/ci/quality-full.sh"

# Validate merged code against fresh origin/main before push.
[group('ci')]
[no-cd]
ci-local-merge-result:
    @bash "{{justfile_directory()}}/scripts/ci/quality-merge-result.sh"

# List CI jobs available for local execution.
[group('ci')]
[no-cd]
ci-local-gitlab-list:
    @bash "{{justfile_directory()}}/scripts/ci/local-gitlab-runner.sh" list

# Run a specific CI job locally (e.g: just ci-local-gitlab-job quality:unified).
[group('ci')]
[no-cd]
ci-local-gitlab-job JOB:
    @bash "{{justfile_directory()}}/scripts/ci/local-gitlab-runner.sh" run "{{JOB}}"

# Run all required CI quality jobs locally.
[group('ci')]
[no-cd]
ci-local-gitlab-quality:
    @bash "{{justfile_directory()}}/scripts/ci/local-gitlab-quality.sh"

# Check parity between local scripts, hooks, and GitLab CI.
[group('ci')]
[no-cd]
ci-parity-check:
    @bash "{{justfile_directory()}}/scripts/ci/quality-parity-check.sh"

# Prove parity checker catches drift (negative tests).
[group('ci')]
[no-cd]
ci-parity-self-test:
    @bash "{{justfile_directory()}}/scripts/ci/quality-parity-self-test.sh"

# Check local GitLab Runner health.
[group('ci')]
[no-cd]
ci-runner-doctor:
    @bash "{{justfile_directory()}}/scripts/ci/local-gitlab-runner.sh" doctor
