# Prismatic Platform Scripts - Mycelial Network

**Total Scripts**: 244 shell scripts, 217 .exs, 11 .py
**Last Updated**: 2026-01-27 (Mycelial Network Formalization)
**Status**: MYCELIAL NETWORK COMPLETE - 6 clusters, 6 orchestrators
**Evolution Score**: 100% (error handling standardization complete)

---

## Quick Start

```bash
# Full environment setup
./scripts/setup.sh all

# Run quality checks
./scripts/quality.sh quick

# Deploy to staging
./scripts/deploy.sh staging

# Run verifications
./scripts/verify.sh all

# Install enforcement hooks
./scripts/enforce.sh install all

# OSINT operations
./scripts/osint.sh status
```

---

## Mycelial Network Architecture

```
                              +------------------+
                              |   lib/common.sh  |
                              |   (530 LOC)      |
                              |   Central Node   |
                              +--------+---------+
                                       |
              +------------------------+------------------------+
              |                        |                        |
    +---------v--------+     +---------v--------+     +---------v--------+
    |  QUALITY CLUSTER |     | DEPLOYMENT CLSTR |     |  SETUP CLUSTER   |
    |   quality.sh     |     |   deploy.sh      |     |   setup.sh       |
    +--------+---------+     +---------+--------+     +---------+--------+
             |                         |                        |
    +--------v--------+      +---------v--------+     +---------v--------+
    | VERIFICATION    |      | ENFORCEMENT      |     | OSINT CLUSTER    |
    | CLUSTER         |      | CLUSTER          |     |                  |
    | verify.sh       |      | enforce.sh       |     | osint.sh         |
    +-----------------+      +------------------+     +-----------------+

                              +------------------+
                              |  lib/steroid.sh  |
                              |   (952 LOC)      |
                              |  Enhancement     |
                              +------------------+
```

---

## Cluster Orchestrators

| Cluster | Orchestrator | Purpose |
|---------|--------------|---------|
| **QUALITY** | `quality.sh` | Code quality, testing, static analysis |
| **DEPLOYMENT** | `deploy.sh` | Environment deployment, rollback |
| **VERIFICATION** | `verify.sh` | Validation, verification, checks |
| **ENFORCEMENT** | `enforce.sh` | Policy enforcement, git hooks |
| **SETUP** | `setup.sh` | Environment setup, initialization |
| **OSINT** | `osint.sh` | Intelligence operations, Hawkeye |

---

## Shared Libraries

### lib/common.sh (530 LOC)
Central shared library providing:
- Color support and logging functions
- Validation utilities (command_exists, require_commands)
- Git helpers (git_current_branch, git_is_clean)
- Progress indicators
- Error handling (setup_error_handler)
- Timer functions
- Script initialization/completion

### lib/steroid.sh (952 LOC)
Enhanced library providing:
- Parallel execution engine
- Intelligent caching
- Performance benchmarking
- Resource monitoring
- Self-healing mechanisms
- Progress dashboards
- Notifications

---

## Pattern Compliance (MANDATORY)

**1. shared-lib Pattern**: All scripts SHOULD source `lib/common.sh`
**2. error-handling Pattern**: All scripts MUST use `set -Eeuo pipefail`
**3. orchestrator-dispatch Pattern**: Each cluster has a central orchestrator

---

## Quick Reference

### Most Used Scripts

| Script | Purpose | Usage |
|--------|---------|-------|
| `quality-quick.sh` | Quick quality check | `./scripts/quality-quick.sh` |
| `quality-full.sh` | Full quality analysis | `./scripts/quality-full.sh` |
| `dev-workflow.sh` | Start development environment | `./scripts/dev-workflow.sh` |
| `deploy-production.sh` | Deploy to production | `./scripts/deploy-production.sh` |
| `git-trees.sh` | Fast codebase exploration | `./scripts/git-trees.sh find "*.ex"` |
| `setup-mcp-servers.sh` | Setup MCP infrastructure | `./scripts/setup-mcp-servers.sh` |

---

## 📁 Directory Structure

```
scripts/
├── archived-*/     # Archived historical scripts
├── ci/             # CI/CD specific scripts
├── dev/            # Development workflow scripts
├── deploy/         # Deployment scripts
├── enforcement/    # Quality enforcement hooks
├── monte_carlo/    # Monte Carlo analysis scripts
├── test/           # Test and debugging scripts
├── utils/          # Utility and maintenance scripts
├── verify/         # Verification and validation scripts
├── *.sh            # Root-level shell scripts (128 total)
└── README.md       # This file
```

## 🧪 Test Scripts

**Location**: `scripts/test/`
**Purpose**: Test execution, debugging, and validation

| Script | Purpose | Usage |
|--------|---------|-------|
| `test_agent_coordination_orchestrator_mycelial.exs` | Test agent coordination with mycelial integration | `mix run scripts/test/test_agent_coordination_orchestrator_mycelial.exs` |
| `test_bug_fixes.exs` | Validate bug fixes | `mix run scripts/test/test_bug_fixes.exs` |
| `test_heartbeat.exs` | Test heartbeat functionality | `mix run scripts/test/test_heartbeat.exs` |
| `test_investigations.exs` | Test investigation workflows | `mix run scripts/test/test_investigations.exs` |
| `test_orchestrator_mycelial.exs` | Test orchestrator mycelial integration | `mix run scripts/test/test_orchestrator_mycelial.exs` |
| `test_process_visibility.exs` | Test process monitoring visibility | `mix run scripts/test/test_process_visibility.exs` |
| `test_prompt_ide_dod.exs` | Test prompt IDE definition of done | `mix run scripts/test/test_prompt_ide_dod.exs` |

## ✅ Verification Scripts

**Location**: `scripts/verify/`
**Purpose**: System verification, health checks, and validation

| Script | Purpose | Usage |
|--------|---------|-------|
| `verify_mcp_coordination.exs` | Verify MCP coordination system | `mix run scripts/verify/verify_mcp_coordination.exs` |
| `verify_mcp_coordination_simple.exs` | Simplified MCP coordination check | `mix run scripts/verify/verify_mcp_coordination_simple.exs` |
| `verify_storage_telemetry.exs` | Verify storage telemetry functionality | `mix run scripts/verify/verify_storage_telemetry.exs` |

## 🛠️ Utility Scripts

**Location**: `scripts/utils/`
**Purpose**: Maintenance, cleanup, and utility functions

| Script | Purpose | Usage |
|--------|---------|-------|
| `check_ets_tables.exs` | Inspect ETS table status and contents | `mix run scripts/utils/check_ets_tables.exs` |
| `fix_unused_vars.exs` | Fix unused variable warnings | `mix run scripts/utils/fix_unused_vars.exs` |
| `mix_helpers.exs` | Mix helper functions and utilities | `import_file "scripts/utils/mix_helpers.exs"` |

## 📋 Essential Configuration Files (Root)

**Location**: `/` (project root)
**Purpose**: Core project configuration - MUST remain in root

| File | Purpose | Modified |
|------|---------|----------|
| `.credo.exs` | Credo static analysis configuration | ❌ Never move |
| `.dialyzer_ignore.exs` | Dialyzer type checker ignore rules | ❌ Never move |
| `.formatter.exs` | Elixir code formatter configuration | ❌ Never move |
| `.test_exclusions.exs` | Test exclusion patterns | ❌ Never move |
| `mix.exs` | Mix project definition and dependencies | ❌ Never move |

## 🚀 Usage Examples

### Running Test Scripts

```bash
# Test agent coordination
mix run scripts/test/test_agent_coordination_orchestrator_mycelial.exs

# Test all bug fixes
mix run scripts/test/test_bug_fixes.exs

# Quick heartbeat check
mix run scripts/test/test_heartbeat.exs
```

### Running Verification Scripts

```bash
# Verify MCP coordination (full)
mix run scripts/verify/verify_mcp_coordination.exs

# Verify MCP coordination (simple)
mix run scripts/verify/verify_mcp_coordination_simple.exs

# Check storage telemetry
mix run scripts/verify/verify_storage_telemetry.exs
```

### Running Utility Scripts

```bash
# Check all ETS tables
mix run scripts/utils/check_ets_tables.exs

# Fix unused variable warnings
mix run scripts/utils/fix_unused_vars.exs
```

## 🔧 Development Workflow Scripts (Existing)

**Location**: `scripts/dev/`
**Purpose**: Multi-instance development and coordination

See `scripts/dev/README.md` for details on:
- `launch-multi-claude.sh` - Multi-instance tmux setup
- `mcp-coordinator-helper.sh` - MCP coordination helper
- Other development workflow tools

## 🚀 Deployment Scripts (Existing)

**Location**: `scripts/deploy/`
**Purpose**: Production deployment and monitoring

Includes:
- Elixir 1.18/1.19 deployment scripts
- Performance baseline tools
- Post-deploy monitoring
- Pre-deploy checks
- Rollback procedures

## 📊 Script Organization Statistics

| Category | Script Count | Location |
|----------|--------------|----------|
| **Test Scripts** | 7 | `scripts/test/` |
| **Verification Scripts** | 3 | `scripts/verify/` |
| **Utility Scripts** | 3 | `scripts/utils/` |
| **Essential Config** | 5 | `/` (root) |
| **Total Organized** | 18 | All organized |

## 🎯 Organization Benefits

### Before Consolidation
- ❌ 13 `.exs` scripts scattered in root directory
- ❌ Difficult to discover and navigate
- ❌ No clear categorization
- ❌ Mixed with essential config files

### After Consolidation
- ✅ Scripts organized by purpose (test/verify/utils)
- ✅ Clear separation from config files
- ✅ Easy discovery and navigation
- ✅ Documented usage and purpose
- ✅ Maintainable structure

## 🔍 Finding Scripts

### By Purpose

```bash
# Find all test scripts
ls scripts/test/

# Find all verification scripts
ls scripts/verify/

# Find all utility scripts
ls scripts/utils/
```

### By Name Pattern

```bash
# Find all mycelial test scripts
find scripts/test/ -name "*mycelial*"

# Find all MCP verification scripts
find scripts/verify/ -name "*mcp*"

# Find all fix/cleanup utilities
find scripts/utils/ -name "*fix*"
```

## 📝 Adding New Scripts

### Guidelines

1. **Categorize properly**: Choose appropriate directory (test/verify/utils)
2. **Name descriptively**: Use clear, descriptive names with prefixes
3. **Add to README**: Document in this README with purpose and usage
4. **Follow patterns**: Match existing naming conventions

### Example: Adding New Test Script

```bash
# Create script
touch scripts/test/test_new_feature.exs

# Add shebang and module structure
cat > scripts/test/test_new_feature.exs << 'EOF'
#!/usr/bin/env elixir

Mix.install([])

# Test new feature functionality
defmodule TestNewFeature do
  def run do
    IO.puts("Testing new feature...")
    # Test implementation
  end
end

TestNewFeature.run()
EOF

# Make executable
chmod +x scripts/test/test_new_feature.exs

# Document in README.md
# Add entry to "Test Scripts" table
```

## 🚫 Anti-Patterns to Avoid

❌ **Don't** create scripts in project root
❌ **Don't** mix config files with executable scripts
❌ **Don't** use vague names (e.g., `test.exs`, `check.exs`)
❌ **Don't** skip documentation in this README
❌ **Don't** duplicate existing script functionality

✅ **Do** categorize by purpose (test/verify/utils)
✅ **Do** use descriptive names with prefixes
✅ **Do** document usage and purpose
✅ **Do** maintain this README
✅ **Do** follow existing patterns

## 🔗 Related Documentation

- **Development Workflow**: `scripts/dev/README.md`
- **Deployment Scripts**: `scripts/deploy/`
- **Mix Tasks**: `lib/mix/tasks/`
- **Documentation Index**: `docs/DOCUMENTATION_INDEX.md`

---

**Consolidated**: ARCHER SUPREME Documentation Consolidation Extension
**Date**: 2025-11-05
**Status**: ✅ Complete - All scripts organized and documented

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
