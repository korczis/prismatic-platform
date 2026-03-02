# /inject Command

Export and adapt Prismatic Platform's AIAD/Claude infrastructure to external projects with
intelligent multi-language detection and safe deployment.

## Machine-Readable Specification

`command-spec yaml id: "inject" version: "1.0.0" name: "/inject" description: "Inject AIAD knowledge transfer system into external projects" usage: "/inject <target_path> [options]" parameters: - name: "target_path" type: "string" required: true description: "Path to target project directory" - name: "dry_run" type: "boolean" required: false description: "Preview changes without applying them" default: false - name: "strategy" type: "string" required: false description: "Merge strategy: merge_sections, overwrite, preserve, interactive" default: "merge_sections" - name: "components" type: "string" required: false description: "Components to inject: agents, commands, workflows, protocols, dotfiles, shell, all" default: "all" - name: "dotfiles" type: "string" required: false description: "Dotfile injection mode: zshrc, gitconfig, vimrc, all" default: null - name: "adapt_paths" type: "boolean" required: false description: "Automatically adapt user paths in dotfiles" default: true - name: "language" type: "string" required: false description: "Override language detection: elixir, python, nodejs, rust, go" default: null - name: "framework" type: "string" required: false description: "Override framework detection: phoenix, django, react, express" default: null - name: "interactive" type: "boolean" required: false description: "Interactive mode with guided questions" default: false - name: "force" type: "boolean" required: false description: "Skip safety checks and confirmation prompts (dangerous!)" default: false - name: "rollback" type: "boolean" required: false description: "Rollback previous injection" default: false agent: "aiad-injection-coordinator.v1" policies: - "policies/quality.md" - "policies/security.md"`

## Purpose

The `/inject` command orchestrates the complete knowledge transfer of Prismatic Platform's
battle-tested AIAD infrastructure to external projects. It intelligently:

1. **Analyzes** target project (language, framework, structure, existing AIAD) 2. **Selects**
relevant components (agents, commands, workflows, protocols) 3. **Adapts** templates for target
language/framework 4. **Deploys** with safe merge strategies and backup 5. **Verifies** installation
success 6. **Enables** rollback on failure

## Key Features

- **Zero Prismatic References**: All exported templates are generic and reusable - **Intelligent
Adaptation**: Tailored to target project's language and framework - **Safe Updates**: Repeatable
injection with automatic backup and rollback - **Framework Agnostic**: Supports Elixir, Python,
Node.js, Rust, Go, Ruby, Java - **Multi-Language Detection**: Automatic detection with manual
override - **Merge Strategies**: Smart conflict resolution with multiple strategies - **Dry-Run
Mode**: Preview changes before applying - **Interactive Mode**: Guided setup with questions

## Examples

### Basic Usage (Auto-Detect Everything)

```bash
/inject /Users/korczis/dev/verzuz-be

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Automatically detects language (Node.js), framework (Express), and injects appropriate components.

### Dry-Run Mode (Preview Changes)

```bash
/inject /Users/korczis/dev/verzuz-be --dry_run true
```

Shows what would be changed without actually modifying files.

### Interactive Mode

```bash
/inject /Users/korczis/dev/verzuz-be --interactive true
```

Asks questions about project structure, preferences, and component selection.

### Selective Component Injection

```bash
/inject /Users/korczis/dev/verzuz-be --components "agents,commands"
```

Only injects agents and commands, skipping workflows and protocols.

### Override Language Detection

```bash
/inject /Users/korczis/dev/my-python-project --language python --framework django
```

Manually specify language and framework instead of auto-detection.

### Custom Merge Strategy

```bash
/inject /Users/korczis/dev/verzuz-be --strategy overwrite
```

Use overwrite strategy instead of default merge_sections.

### Update Existing Installation

```bash
/inject /Users/korczis/dev/verzuz-be --strategy merge_sections
```

Update existing AIAD installation with latest components.

### Rollback Previous Injection

```bash
/inject /Users/korczis/dev/verzuz-be --rollback true
```

Restore from backup if injection caused issues.

### Force Mode (Skip Confirmations)

```bash
/inject /Users/korczis/dev/verzuz-be --force true
```

Skip safety checks and confirmation prompts (use with caution!).

## Command Flow

```
1. Validate target path exists and is accessible
2. Analyze project structure (language, framework, capabilities)
3. Check for existing AIAD installation
4. Select relevant components based on analysis
5. Generate tailored templates (CLAUDE.md, agents, commands)
6. Preview changes (if --dry_run)
7. Ask for confirmation (unless --force)
8. Create timestamped backup
9. Deploy files with selected merge strategy
10. Run AIAD indexer to build registries
11. Verify installation success
12. Generate installation report
13. Provide next steps
```

## Output

Creates the following structure in target project:

```
target-project/
├── .aiad/                          # AIAD Standard Infrastructure
│   ├── manifest.toml               # AIAD manifest (adapted)
│   ├── agents/                     # Selected agents
│   │   ├── commit-coordinator.agent.md
│   │   ├── session-context-synthesizer.agent.md
│   │   └── [language-specific].agent.md
│   ├── commands/                   # Selected commands
│   │   ├── inject.cmd.md
│   │   ├── code.cmd.md
│   │   └── fix.cmd.md
│   ├── workflows/                  # Selected workflows
│   │   └── self-development.workflow.md
│   ├── bin/                        # AIAD tooling
│   │   └── aiad                    # Indexer binary
│   └── docs/                       # AIAD documentation
│       └── QUICKSTART.md
├── .claude/                        # Claude Code Infrastructure
│   ├── session-context/            # Session tracking
│   │   └── LATEST_SESSION.md
│   ├── protocols/                  # Mandatory protocols
│   │   ├── CONTEXT-MANAGEMENT.md
│   │   └── QUALITY-GATES.md
│   ├── workflows/                  # SOPs
│   │   └── DEVELOPMENT-WORKFLOW.md
│   ├── reports/                    # Session reports
│   ├── todos/                      # TODO tracking
│   └── AGENT_REGISTRY.md           # Agent catalog
├── .githooks/                      # Git hooks (quality gates)
│   └── pre-commit
└── CLAUDE.md                       # Main configuration (tailored)
```

## Installation Report

After successful injection, generates detailed report:

```markdown
# AIAD Injection Report

**Target Project**: verzuz-be
**Date**: 2025-11-19 14:30:22 UTC
**Status**: SUCCESS

## Project Analysis

- **Language**: Node.js (detected from package.json)
- **Framework**: Express.js (detected from dependencies)
- **Structure**: REST API with PostgreSQL
- **Existing AIAD**: None detected

## Components Installed

- **Agents**: 12 (core + nodejs + api specialists)
- **Commands**: 8 (code, fix, test, review, refactor, doc, security-audit, inject)
- **Workflows**: 4 (development, review, testing, deployment)
- **Protocols**: 3 (context-management, quality-gates, test-coverage)
- **Total Files**: 36

## Installation Details

- **Backup Location**: /Users/korczis/dev/verzuz-be/.aiad-backup-2025-11-19-143022/
- **AIAD Version**: 1.0.0
- **Duration**: 2.3 seconds

## Verification Results

✅ AIAD manifest valid
✅ Indexer executable
✅ CLAUDE.md valid
✅ Session context structure OK
✅ All agents valid (12/12)
✅ All commands valid (8/8)
✅ All workflows valid (4/4)

## Next Steps

1. Review CLAUDE.md for project-specific customization
2. Run: ./.aiad/bin/aiad index
3. Start using Claude Code with /code, /fix, /test commands
4. Enable git hooks: chmod +x .githooks/pre-commit && git config core.hooksPath .githooks

## Support

- Documentation: .aiad/docs/QUICKSTART.md
- AIAD Spec: .aiad/SPEC.md
- Agent Registry: .claude/AGENT_REGISTRY.md
```

## Merge Strategies

### merge_sections (Default)

Intelligently merges sections in CLAUDE.md and other markdown files: - Preserves existing custom
content - Adds new sections from injection - Updates changed sections with conflict markers - Best
for updating existing installations

### overwrite

Replaces existing files completely: - **Dangerous**: Loses custom modifications - Use only for fresh
installations - Creates backup before overwriting

### preserve

Keeps existing files, only adds new ones: - Safest strategy - No modifications to existing content -
Only adds missing files - Best for partial installations

### interactive

Asks user for each conflict: - Displays diff for each conflicting file - User chooses: keep,
replace, merge, skip - Most control, but slowest - Best for critical customizations

## Supported Languages & Frameworks

### Languages

- **Elixir**: Phoenix, Nerves, CLI - **Python**: Django, FastAPI, Flask, CLI - **Node.js**: Express,
Next.js, React, Vue, CLI - **Rust**: Rocket, Actix, CLI - **Go**: Gin, Echo, CLI - **Ruby**: Rails,
Sinatra - **Java**: Spring Boot

### Detection Heuristics

- `mix.exs` → Elixir - `package.json` → Node.js - `Cargo.toml` → Rust - `go.mod` → Go -
`requirements.txt` or `pyproject.toml` → Python - `Gemfile` → Ruby - `pom.xml` or `build.gradle` →
Java

## Safety Features

1. **Automatic Backup**: Timestamped backup before any changes 2. **Dry-Run Mode**: Preview without
applying 3. **Verification Checks**: Post-installation validation 4. **Rollback Support**: Restore
from backup on failure 5. **Confirmation Prompts**: Ask before destructive operations 6. **Path
Restrictions**: No absolute paths, no symlinks outside project 7. **Read-Only Analysis**: Project
analysis is non-destructive

## Exit Codes

- `0` - Success - `1` - Invalid target path - `2` - Target path not accessible - `3` - Analysis
failed - `4` - Component selection failed - `5` - Template generation failed - `6` - Deployment
failed - `7` - Verification failed - `8` - Rollback failed

## Error Handling

If injection fails: 1. Automatic rollback to backup (unless --no-rollback) 2. Detailed error report
with root cause 3. Backup preserved for manual recovery 4. Logs saved to `.aiad-injection.log`

## Performance

- **Analysis**: <1 second (file system scan) - **Template Generation**: 1-2 seconds -
**Deployment**: 2-5 seconds (depends on component count) - **Verification**: 1-2 seconds -
**Total**: 5-10 seconds typical

## Limitations

- Requires write access to target directory - Cannot inject into read-only filesystems - May
conflict with existing .aiad/ or .claude/ directories - Requires Git for rollback (optional but
recommended) - Language detection may fail for mixed-language projects

## Dotfile Injection (NEW - v1.1.0)

### Purpose

Inject and adapt dotfile configurations (.zshrc, .gitconfig, .vimrc) with intelligent path
adaptation and dependency installation.

### Dotfile Examples

```bash
# Inject shell configuration with automatic tool installation
/inject ~ --dotfiles zshrc --source /path/to/.zshrc

# Inject git configuration
/inject ~ --dotfiles gitconfig --source /path/to/.gitconfig

# Inject all dotfiles from a dotfiles repository
/inject ~ --dotfiles all --source ~/dotfiles-repo
```

### Dotfile Features

1. **Path Adaptation**: Automatically replaces source user paths with target user 2. **Dependency
Detection**: Identifies required tools from configuration 3. **Tool Installation**: Installs missing
dependencies via Homebrew/apt 4. **Plugin Installation**: Installs Oh-My-Zsh plugins, vim plugins,
etc. 5. **Backup & Rollback**: Full backup before any changes 6. **Non-Developer Mode**: Simplified
flow for non-technical users

### Supported Dotfiles

| Dotfile | Description | Dependencies | |---------|-------------|--------------| | `.zshrc` | Zsh
configuration | Oh-My-Zsh, plugins, CLI tools | | `.bashrc` | Bash configuration | Bash-it,
completions | | `.gitconfig` | Git configuration | Git, GPG (optional) | | `.vimrc` | Vim
configuration | Vim plugins, themes | | `.tmux.conf` | Tmux configuration | Tmux, plugins |

### Non-Developer Support

For users who are not developers, the dotfile injection provides: - Clear explanations in plain
language - Automatic decision-making with safe defaults - Progress indicators and status updates -
Simple rollback instructions

## Future Enhancements

- Multi-project injection (inject to multiple targets) - Template marketplace (community templates)
- Continuous sync (watch for Prismatic updates) - Bidirectional learning (learn from target
improvements) - **Dotfile Templates**: Pre-built configurations for common use cases -
**Cross-Platform Dotfiles**: Windows/Linux/macOS adaptation

---

**Status**: Production Ready (Phase 2 - Dotfile Support) **Agent**: aiad-injection-coordinator.v1
**Last Updated**: 2025-12-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
