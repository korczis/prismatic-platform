---
name: inject
description: Export and adapt Prismatic Platform's AIAD/Claude infrastructure to external projects with
---

# /inject [TARGET-PATH] [OPTIONS]

Export and adapt Prismatic Platform's AIAD/Claude infrastructure to external projects with
intelligent multi-language detection and safe deployment.

## Usage

```
/inject <target_path> [--dry_run] [--strategy STRATEGY] [--components COMPONENTS] [--language LANG] [--framework FW] [--interactive] [--force] [--rollback]
```

## Parameters

- **target_path** (required): Path to target project directory
- **dry_run**: Preview changes without applying them (default: false)
- **strategy**: Merge strategy - merge_sections, overwrite, preserve, interactive (default:
  merge_sections)
- **components**: Components to inject - agents, commands, workflows, protocols, all (default: all)
- **language**: Override language detection - elixir, python, nodejs, rust, go
- **framework**: Override framework detection - phoenix, django, react, express
- **interactive**: Interactive mode with guided questions (default: false)
- **force**: Skip safety checks and confirmation prompts (default: false)
- **rollback**: Rollback previous injection (default: false)

## Command Execution

You are executing the `/inject` command as the **aiad-injection-coordinator** agent.

### Phase 1: Project Analysis

1. **Validate target path** - Ensure path exists and is accessible
1. **Detect project language** by checking for:
  - `mix.exs` → Elixir
  - `package.json` → Node.js
  - `Cargo.toml` → Rust
  - `go.mod` → Go
  - `requirements.txt` or `pyproject.toml` → Python
  - `Gemfile` → Ruby
  - `pom.xml` or `build.gradle` → Java
1. **Detect framework** from dependencies
1. **Check for existing AIAD** - Look for `.aiad/` or `.claude/` directories

### Phase 2: Component Selection

Based on project analysis, select relevant components:

**Core Components (always included)**:

- CLAUDE.md (tailored to language/framework)
- Session context management
- Quality protocols
- Basic agents (commit-coordinator, session-context-synthesizer)

**Language-Specific Components**:

- Elixir: phoenix agents, mix task templates, Credo integration
- Node.js: express/react agents, npm scripts, ESLint integration
- Python: django/fastapi agents, pytest integration
- Rust: cargo agents, clippy integration
- Go: gin/echo agents, go test integration

### Phase 3: Template Adaptation

1. **Generate CLAUDE.md** tailored to:
  - Target language syntax examples
  - Framework-specific conventions
  - Project structure patterns
  - Testing conventions
1. **Adapt agent specifications** with:
  - Language-appropriate code examples
  - Framework-specific workflows
  - Tool integrations

### Phase 4: Deployment

1. **Create backup** (timestamped in `.aiad-backup-{timestamp}/`)
1. **Apply merge strategy**:
  - `merge_sections`: Intelligent markdown section merging
  - `overwrite`: Complete replacement (creates backup)
  - `preserve`: Only add new files
  - `interactive`: Ask for each conflict
1. **Deploy files** to target directory

### Phase 5: Verification

1. Run `./.aiad/bin/aiad index` if indexer deployed
1. Validate CLAUDE.md structure
1. Check agent specifications are valid
1. Generate installation report

### Phase 6: Report

Generate detailed report including:

- Project analysis results
- Components installed
- Files created/modified
- Verification results
- Next steps

## Output Structure

Creates the following in target project:

```
target-project/
├── .aiad/                          # AIAD Standard Infrastructure
│   ├── manifest.toml               # AIAD manifest
│   ├── agents/                     # Agent specifications
│   ├── commands/                   # Command definitions
│   ├── workflows/                  # Workflow templates
│   └── bin/aiad                    # Indexer binary
├── .claude/                        # Claude Code Infrastructure
│   ├── session-context/            # Session tracking
│   ├── protocols/                  # Mandatory protocols
│   └── AGENT_REGISTRY.md           # Agent catalog
├── .githooks/pre-commit            # Quality gates hook
└── CLAUDE.md                       # Main configuration
```

## Safety Features

- **Automatic Backup**: Always created before changes
- **Dry-Run Mode**: Preview without applying
- **Verification Checks**: Post-installation validation
- **Rollback Support**: Restore from backup on failure
- **Path Restrictions**: No absolute paths outside project

## Examples

```bash
# Basic usage (auto-detect everything)
/inject /Users/korczis/dev/my-project

# Preview changes first
/inject /Users/korczis/dev/my-project --dry_run

# Interactive mode with questions
/inject /Users/korczis/dev/my-project --interactive

# Only inject agents and commands
/inject /Users/korczis/dev/my-project --components "agents,commands"

# Force Python/Django detection
/inject /Users/korczis/dev/my-project --language python --framework django

# Rollback previous injection
/inject /Users/korczis/dev/my-project --rollback
```

## IMPORTANT: Execute this command NOW

Parse the user's arguments and execute all phases. Report progress at each phase. On completion,
provide the installation report and next steps.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
