---
"name": "setup-shell"
"description": "The /setup-shell command provides intelligent shell environment configuration:"
---

# /setup-shell Command

Intelligent shell environment setup and configuration injection for developer productivity.

## Machine-Readable Specification

`command-spec yaml id: "setup-shell" version: "1.0.0" name: "/setup-shell" description: "Setup and configure shell environment with modern developer tools" usage: "/setup-shell [source_config] [options]" parameters: - name: "source_config" type: "string" required: false description: "Path to source .zshrc/.bashrc configuration file to adapt" - name: "preset" type: "string" required: false description: "Use preset configuration: minimal, developer, power-user, ai-developer" default: "developer" - name: "shell" type: "string" required: false description: "Target shell: zsh, bash, fish" default: "zsh" - name: "dry_run" type: "boolean" required: false description: "Preview changes without applying them" default: false - name: "backup" type: "boolean" required: false description: "Create timestamped backup of existing config" default: true - name: "install_tools" type: "boolean" required: false description: "Install recommended CLI tools via Homebrew/apt" default: true - name: "install_plugins" type: "boolean" required: false description: "Install shell plugins (Oh-My-Zsh, etc.)" default: true agent: "shell-setup-specialist.v1" policies: - "policies/security.md"`

## Purpose

The `/setup-shell` command provides intelligent shell environment configuration:

1. **Analyzes** existing shell configuration 2. **Adapts** source configuration for target
user/system 3. **Installs** required tools and dependencies 4. **Configures** plugins, themes, and
integrations 5. **Verifies** successful installation 6. **Documents** changes for future reference

## Key Features

- **Smart Adaptation**: Automatically adjusts paths and usernames - **Dependency Resolution**:
Installs required tools via package managers - **Plugin Management**: Oh-My-Zsh, zsh plugins, shell
integrations - **Preset Configurations**: Pre-built configurations for different use cases -
**Non-Developer Friendly**: Guided setup for non-technical users - **Rollback Support**: Full backup
and restore capability

## Presets

### minimal Basic shell improvements without heavy dependencies: - Better history - Basic aliases -
Improved completion

### developer (default) Standard developer environment: - Oh-My-Zsh with essential plugins - Git
integration - Basic modern CLI tools (bat, eza, fzf) - Syntax highlighting

### power-user Full-featured power user setup: - Starship prompt - Complete modern CLI toolkit -
Fuzzy finding everywhere - Advanced completions - AI tool integration

### ai-developer Optimized for AI/ML development: - All power-user features - Python/Conda
integration - Ollama/LM Studio paths - AI development aliases

## Examples

### Basic Usage (Preset)

```bash
/setup-shell --preset developer
```

### From Source Configuration

```bash
/setup-shell /path/to/.zshrc
```

### Dry Run (Preview)

```bash
/setup-shell /path/to/.zshrc --dry_run true
```

### Minimal Install (No Tools)

```bash
/setup-shell --preset minimal --install_tools false
```

## Workflow

```
1. Analyze current shell environment
2. Parse source configuration (if provided) or use preset
3. Detect required tools and dependencies
4. Create backup of existing configuration
5. Install package manager dependencies (Homebrew/apt)
6. Install shell framework (Oh-My-Zsh)
7. Install shell plugins
8. Adapt and install configuration
9. Verify installation
10. Display summary and next steps
```

## Tool Categories Installed

### Core Tools - `starship` - Modern prompt - `fzf` - Fuzzy finder - `bat` - Better cat - `eza` -
Better ls

### Search Tools - `fd` - Better find - `ripgrep` - Better grep

### System Tools - `dust` - Better du - `procs` - Better ps - `bottom` - Better top

### Developer Tools - `jq` - JSON processor - `yq` - YAML processor - `glow` - Markdown viewer -
`tldr` - Simplified man pages - `direnv` - Directory environments

### Navigation - `autojump` - Smart cd - `mcfly` - Intelligent history

### Quality of Life - `thefuck` - Command correction

## Safety Features

1. **Automatic Backup**: Timestamped backup before any changes 2. **Dry Run Mode**: Preview all
changes before applying 3. **Rollback Command**: Easy restoration from backup 4. **Verification
Step**: Validates installation before completion 5. **Non-Destructive**: Preserves user
customizations where possible

## Output

After successful setup:

```
Setup Complete!

Installed Tools: 18
Installed Plugins: 4
Configuration: ~/.zshrc

Backup Location: ~/.zshrc.backup.20251202-171540

Next Steps:
1. Close and reopen terminal (or run: source ~/.zshrc)
2. Type 'tools' to see available modern CLI tools
3. Type 'ai' for AI development tools (if ai-developer preset)

Quick Commands:
- fe     : Fuzzy edit files
- fcd    : Fuzzy change directory
- brewup : Update Homebrew packages
```

---

**Status**: Production Ready **Agent**: shell-setup-specialist.v1 **Created**: 2025-12-02 (Session
Evolution)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
