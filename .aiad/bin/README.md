# AIAD Binary Tools

**Version**: 2.0.0
**Last Updated**: 2025-01-18
**Status**: Production Ready | NO MERCY, NO DOUBTS Enforced
**Total Tools**: 7 CLI tools

This directory contains the command-line interface tools for the AIAD (AI-Assisted Development) standard. These tools provide indexing, validation, diagnostics, auto-healing, and quality enforcement capabilities.

---

## Quick Reference

| Tool | Purpose | Authority Level | Usage |
|------|---------|-----------------|-------|
| `aiad` | Core AIAD indexer | Standard | `./.aiad/bin/aiad index` |
| `aiad-doctor` | Health diagnostics | Standard | `./.aiad/bin/aiad-doctor` |
| `aiad-turbo` | Enhanced CLI with auto-healing | Supreme | `./.aiad/bin/aiad-turbo` |
| `aiad-watch` | Real-time ecosystem monitoring | Tactical | `./.aiad/bin/aiad-watch` |
| `automatic-qdp-eliminator` | Automatic quality debt elimination | Absolute | `./.aiad/bin/automatic-qdp-eliminator` |
| `install-absolute-enforcement-v6` | Enforcement installer | Absolute Supreme | `./.aiad/bin/install-absolute-enforcement-v6` |
| `load-ontology.sh` | Ontology loading and validation | Supreme | `./.aiad/bin/load-ontology.sh` |

---

## Tool Documentation

### `aiad` - Core AIAD Indexer

**Purpose**: Main AIAD command-line interface for indexing agents, commands, pipelines, and other AIAD entities.

**Language**: Elixir

**Features**:
- Index all AIAD entities
- Export to `.claude/aiad-index.json`
- Validate entity specifications
- Support for incremental updates

**Usage**:
```bash
# Index all entities
./.aiad/bin/aiad index

# Show help
./.aiad/bin/aiad help

# Verbose output
./.aiad/bin/aiad index --verbose
```

**Output**:
```
✓ Indexed 289 agent(s)
✓ Indexed 144 command(s)
✓ Indexed 37 pipeline(s)
Duration: 32ms
```

**Exit Codes**:
- `0` - Success
- `1` - Error during indexing

---

### `aiad-doctor` - Health Diagnostics

**Purpose**: Comprehensive health check and diagnostics for the AIAD ecosystem.

**Language**: Elixir

**Features**:
- Directory structure validation
- Manifest validation
- Entity validation
- Performance metrics
- JSON output support

**Usage**:
```bash
# Basic health check
./.aiad/bin/aiad-doctor

# Verbose output
./.aiad/bin/aiad-doctor --verbose

# JSON output for automation
./.aiad/bin/aiad-doctor --json

# Check different directory
./.aiad/bin/aiad-doctor --base-path /path/to/.aiad
```

**Options**:
| Option | Short | Description |
|--------|-------|-------------|
| `--help` | `-h` | Show help message |
| `--verbose` | `-v` | Verbose output |
| `--base-path PATH` | `-p` | Base path to AIAD directory |
| `--json` | | Output as JSON |

**Exit Codes**:
- `0` - All checks passed (healthy)
- `1` - Warnings detected
- `2` - Errors detected
- `3` - Unknown status

**Sample Output**:
```
=== AIAD Health Check ===

✅ Overall Status: HEALTHY
Duration: 75ms

Summary:
  Total Checks: 5
  ✓ Healthy: 5

Check Results:
✓ Bridge: Bridge integration working
✓ Manifest: Manifest valid
✓ Entities: All entities valid
✓ Structure: All required directories present
✓ Performance: Performance metrics (excellent)
```

---

### `aiad-turbo` - Enhanced CLI with Intelligence

**Purpose**: Enhanced AIAD CLI with intelligent injection, auto-healing, and project adaptation capabilities.

**Language**: Elixir

**Features**:
- Intelligent project detection and adaptation
- Auto-healing of validation issues
- Smart conflict resolution
- Cross-platform compatibility optimization
- Advanced validation with recommendations
- Real-time monitoring and status dashboard

**Commands**:

#### `inject` - Intelligent AIAD Injection
```bash
# Basic injection
./.aiad/bin/aiad-turbo inject <source> <target>

# With auto-healing
./.aiad/bin/aiad-turbo inject <source> <target> --heal

# Preview mode
./.aiad/bin/aiad-turbo inject <source> <target> --preview

# Full options
./.aiad/bin/aiad-turbo inject <source> <target> --adapt --heal --force
```

#### `heal` - Auto-Healing
```bash
# Auto-heal issues
./.aiad/bin/aiad-turbo heal --auto-fix

# Preview healing plan
./.aiad/bin/aiad-turbo heal --preview
```

#### `validate` - Advanced Validation
```bash
# Strict validation with auto-fix
./.aiad/bin/aiad-turbo validate --strict --auto-fix --report
```

#### `adapt` - Project Type Adaptation
```bash
# Adapt for Phoenix project
./.aiad/bin/aiad-turbo adapt phoenix --preview

# Supported types: elixir, phoenix, node, react, vue, python, rust, go, osint, ai-platform
```

#### `optimize` - Performance Optimization
```bash
# Full optimization
./.aiad/bin/aiad-turbo optimize --performance --compatibility
```

#### `status` - Status Dashboard
```bash
# Detailed status
./.aiad/bin/aiad-turbo status --detailed

# JSON output
./.aiad/bin/aiad-turbo status --json

# Continuous monitoring
./.aiad/bin/aiad-turbo status --monitor
```

---

### `aiad-watch` - Real-Time Monitoring

**Purpose**: Real-time ecosystem monitoring with intelligent analysis and quality enforcement integration.

**Language**: Bash

**Features**:
- Real-time file change detection
- Automatic index updates on changes
- Quality enforcement integration
- Mycelial propagation monitoring
- Configurable watch intervals

**Usage**:
```bash
# Start watch mode
./.aiad/bin/aiad-watch

# With custom interval (5 seconds)
./.aiad/bin/aiad-watch -i 5 --verbose

# With quality enforcement
./.aiad/bin/aiad-watch --enforce-quality

# One-time analysis
./.aiad/bin/aiad-watch analyze

# Health check
./.aiad/bin/aiad-watch health

# Stop all watch processes
./.aiad/bin/aiad-watch stop
```

**Options**:
| Option | Short | Description |
|--------|-------|-------------|
| `-i, --interval` | | Watch interval in seconds (default: 2) |
| `-q, --quiet` | | Minimal output |
| `-v, --verbose` | | Detailed logging |
| `--no-color` | | Disable colored output |
| `--log-level` | | Set log level (DEBUG|INFO|WARN|ERROR) |
| `--enforce-quality` | | Auto-trigger quality checks |
| `--mycelial-sync` | | Enable mycelial propagation monitoring |

**Commands**:
- `start` - Start watch mode (default)
- `status` - Show current ecosystem status
- `analyze` - Deep analysis of current state
- `health` - Health check with metrics
- `stop` - Stop all watch processes

**Exit Codes**:
- `0` - Normal operation
- `1` - Configuration error
- `2` - Critical ecosystem issue
- `3` - Watch interrupted

---

### `automatic-qdp-eliminator` - Quality Debt Elimination

**Purpose**: ARCHER SUPREME Automatic Quality Debt Point Eliminator - revolutionary zero-intervention QDP elimination system.

**Language**: Elixir

**Authority**: ABSOLUTE ENFORCEMENT v6.0

**Features**:
- Comprehensive QDP scanning across all quality dimensions
- Automatic elimination without manual intervention
- TODO violation handling
- Credo violation elimination
- Unsafe map access patterns
- Memory safety enforcement
- Timing pattern optimization

**Usage**:
```bash
# Complete automatic elimination (default)
./.aiad/bin/automatic-qdp-eliminator --eliminate-all

# Scan only (no elimination)
./.aiad/bin/automatic-qdp-eliminator --scan-only

# Verify zero QDP state
./.aiad/bin/automatic-qdp-eliminator --verify

# Strict mode (fail on remaining QDP)
./.aiad/bin/automatic-qdp-eliminator --eliminate-all --strict

# Verbose output
./.aiad/bin/automatic-qdp-eliminator --eliminate-all --verbose

# Dry run (simulate without changes)
./.aiad/bin/automatic-qdp-eliminator --eliminate-all --dry-run
```

**QDP Categories**:
| Category | QDP Weight | Elimination Method |
|----------|------------|-------------------|
| TODO without ticket | 2 | Automatic ticket assignment |
| TODO with ticket | 1 | Intelligent resolution |
| Credo warnings | 2 | Intelligent code improvement |
| Credo refactor | 1.5 | Code restructuring |
| Unsafe map access | 2 | Safe pattern conversion |
| Memory safety | 3 | String.to_existing_atom conversion |
| Timing patterns | 2 | Process.sleep elimination |

**Exit Codes**:
- `0` - All QDP eliminated (or zero detected)
- `1` - QDP remaining (with --strict)

---

### `install-absolute-enforcement-v6` - Enforcement Installer

**Purpose**: Automatic installation and activation of ARCHER SUPREME Absolute Enforcement v6.0.

**Language**: Bash

**Authority**: ABSOLUTE SUPREME

**Features**:
- Prerequisites validation
- Git hooks installation
- Session context enforcement setup
- QDP eliminator integration
- Documentation updates
- AIAD integration

**Usage**:
```bash
# Full installation
./.aiad/bin/install-absolute-enforcement-v6
```

**Installation Phases**:
1. **Prerequisites Validation** - Check mix, git, elixir
2. **Component Installation** - Create directories, install hooks
3. **Git Hooks Configuration** - Configure hooks path
4. **Documentation Updates** - Update CLAUDE.md
5. **Installation Testing** - Verify components
6. **AIAD Integration** - Re-index ecosystem

**Prerequisites**:
- `mix` (Elixir)
- `git`
- `elixir`
- Prismatic Platform repository

**Installed Components**:
- Pre-commit hook with enforcement
- Session context enforcement
- Automatic QDP eliminator
- Git hooks path configuration

---

### `load-ontology.sh` - Ontology Management

**Purpose**: Load and validate ontology files for the Prismatic Platform (3NL + AIAD + GitLab integration).

**Language**: Bash

**Authority**: ARCHER SUPREME

**Features**:
- TTL (Turtle) syntax validation
- Prolog knowledge base validation
- KuzuDB graph ontology loading
- Ontology statistics generation
- Integration testing

**Usage**:
```bash
# Run all validations and loading
./.aiad/bin/load-ontology.sh

# Validate TTL and Prolog files only
./.aiad/bin/load-ontology.sh validate

# Load ontology into KuzuDB
./.aiad/bin/load-ontology.sh load

# Show ontology statistics
./.aiad/bin/load-ontology.sh stats

# Run integration tests
./.aiad/bin/load-ontology.sh test

# Show help
./.aiad/bin/load-ontology.sh help
```

**Commands**:
| Command | Description |
|---------|-------------|
| `validate` | Validate TTL and Prolog files |
| `load` | Load ontology into KuzuDB |
| `stats` | Show ontology statistics |
| `test` | Run integration tests |
| `all` | Run all commands (default) |
| `help` | Show help message |

**Dependencies**:
- `rapper` (Raptor) - TTL validation (optional)
- `swipl` (SWI-Prolog) - Prolog validation (optional)
- `mix` (Elixir) - Required

**Ontology Files**:
- `.aiad/ontology/prismatic-core.ttl`
- `.aiad/ontology/3nl-integration.ttl`
- `.aiad/ontology/garden-ontology.cypher`
- `.aiad/logic/integration-rules.pl`

---

## AIAD Integration

All tools in this directory implement the AIAD standard and enforce the NO MERCY, NO DOUBTS doctrine.

### Enforcement Block

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

### Architecture

```
.aiad/bin/
├── aiad                           # Core indexer (Elixir)
├── aiad-doctor                    # Health diagnostics (Elixir)
├── aiad-turbo                     # Enhanced CLI (Elixir)
├── aiad-watch                     # Real-time monitoring (Bash)
├── automatic-qdp-eliminator       # QDP elimination (Elixir)
├── install-absolute-enforcement-v6 # Enforcement installer (Bash)
├── load-ontology.sh               # Ontology management (Bash)
└── README.md                      # This documentation
```

---

## Usage Workflows

### Daily Development Workflow

```bash
# 1. Start session with context autoload
./.claude/scripts/context-autoload.sh

# 2. Start watch mode in background
./.aiad/bin/aiad-watch &

# 3. Develop...

# 4. Before commit - verify QDP
./.aiad/bin/automatic-qdp-eliminator --scan-only

# 5. Commit (enforcement auto-triggers)
git add . && git commit -m "feat: new feature"
```

### Initial Setup

```bash
# 1. Install absolute enforcement
./.aiad/bin/install-absolute-enforcement-v6

# 2. Run health check
./.aiad/bin/aiad-doctor --verbose

# 3. Index ecosystem
./.aiad/bin/aiad index

# 4. Load ontology
./.aiad/bin/load-ontology.sh
```

### Troubleshooting

```bash
# Health diagnostics
./.aiad/bin/aiad-doctor --verbose

# Watch ecosystem for issues
./.aiad/bin/aiad-watch analyze

# Auto-heal issues
./.aiad/bin/aiad-turbo heal --auto-fix

# Re-index after issues
./.aiad/bin/aiad index
```

---

## Adding New Tools

### Guidelines

1. **Naming**: Use `aiad-` prefix for AIAD tools
2. **Language**: Elixir preferred, Bash for simple scripts
3. **Documentation**: Update this README
4. **Headers**: Include authority and doctrine enforcement
5. **Exit Codes**: Document all exit codes
6. **Help**: Include `--help` option

### Tool Template (Elixir)

```elixir
#!/usr/bin/env elixir

# AIAD Tool Name - Brief Description
# Version: 1.0.0
# Authority: [Standard|Tactical|Supreme|Absolute]
# Doctrine: NO MERCY, NO DOUBTS

defmodule AIAD.ToolName.CLI do
  def main(args) do
    case parse_args(args) do
      {:help} -> show_help()
      {:run, opts} -> execute(opts)
      {:error, msg} -> error(msg)
    end
  end

  defp show_help do
    IO.puts("""
    AIAD Tool Name

    Usage: aiad-toolname [options]

    Options:
      -h, --help    Show this help
      --verbose     Verbose output

    Exit Codes:
      0  Success
      1  Error
    """)
  end
end

AIAD.ToolName.CLI.main(System.argv())
```

### Tool Template (Bash)

```bash
#!/bin/bash
# AIAD Tool Name - Brief Description
# Version: 1.0.0
# Authority: [Standard|Tactical|Supreme|Absolute]
# Doctrine: NO MERCY, NO DOUBTS

set -euo pipefail

show_help() {
    cat << EOF
AIAD Tool Name

Usage: aiad-toolname [options]

Options:
    -h, --help    Show this help
    -v, --verbose Verbose output

Exit Codes:
    0  Success
    1  Error
EOF
}

main() {
    case "${1:-}" in
        -h|--help) show_help ;;
        *) execute "$@" ;;
    esac
}

main "$@"
```

---

## Related Documentation

- **[AIAD README](../README.md)** - AIAD standard documentation
- **[CLAUDE.md](../../CLAUDE.md)** - Main platform documentation
- **[Claude Scripts](../../.claude/scripts/README.md)** - Claude tooling scripts
- **[Platform Scripts](../../scripts/README.md)** - Platform-wide scripts

---

## Quality Metrics

| Metric | Target | Status |
|--------|--------|--------|
| Tool Documentation | 100% | ✅ Complete |
| Usage Examples | All tools | ✅ Complete |
| Exit Codes | Documented | ✅ Complete |
| Help Options | All tools | ✅ Complete |
| AIAD Compliance | 100% | ✅ Complete |

---

**Built with precision. Designed for enforcement. Ready for excellence.**

*Authority: ARCHER SUPREME*
*Doctrine: NO MERCY, NO DOUBTS v2.0.0*
*Version: 2.0.0*
*Last Updated: 2025-01-18*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
