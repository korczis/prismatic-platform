# 🚀 Prismatic Platform CLI

G
## 📑 Navigation

- **[← Project Root](../README.md)** - Project documentation
- **[Architecture Guide](../CLAUDE.md)** - System architecture
- **[Applications](../apps/README.md)** - All applications
- **[Knowledge Base](../.claude/knowledge/README.md)** - Knowledge repository
- **[Documentation](../docs/README.md)** - Full documentation

lobal command-line interface for the Prismatic Storage and OSINT intelligence platform.

## 🎯 Overview

The Prismatic CLI provides a unified command interface for:
- **Storage Operations**: Adapter management, health checks, migrations
- **OSINT Intelligence**: European and global intelligence coordination
- **Agent Management**: Deploy and coordinate specialized agents
- **Web Interface**: Start dashboards and analytics
- **Development Tools**: Setup, testing, compilation
- **Deployment**: Nomad, Docker, and release management
- **Monitoring**: Health, performance, and alert systems
- **Smart Shell Completion**: Git-cached completion for bash, zsh, and fish

## 🚀 Installation

### Global Installation

From the project root directory:

```bash
# Make the CLI globally available
sudo ln -sf $(pwd)/bin/prismatic /usr/local/bin/prismatic

# Or use absolute path
sudo ln -sf /path/to/prismatic-platform/bin/prismatic /usr/local/bin/prismatic
```

### Verify Installation

```bash
prismatic --version
prismatic --help
```

## 🔧 Smart Shell Completion

The CLI features intelligent shell completion with git-based caching for optimal performance.

### Features
- **Git-based Caching**: Completions are cached and only regenerated when git ref changes
- **Multi-shell Support**: bash, zsh, and fish shells
- **Automatic Installation**: Detects your shell and installs completions
- **Cache Management**: Clear cache when needed

### Setup Completion

```bash
# Auto-detect shell and install
prismatic completion install

# Generate for specific shell
prismatic completion bash   # For bash
prismatic completion zsh    # For zsh
prismatic completion fish   # For fish

# Install manually
prismatic completion bash > ~/.bash_completion_prismatic
echo 'source ~/.bash_completion_prismatic' >> ~/.bashrc

# Clear completion cache
prismatic completion clear-cache
```

### How Smart Caching Works

1. **First Generation**: Creates completion script and stores git ref hash
2. **Subsequent Calls**: Checks current git ref against cached hash
3. **Cache Hit**: Returns cached completion (instant)
4. **Cache Miss**: Regenerates when git ref changes
5. **Fallback**: Uses timestamp if not in git repository

Cache location: `~/.cache/prismatic/completion_<shell>`

## 📋 Command Reference

### Storage Commands
```bash
prismatic storage status     # Show storage system status
prismatic storage adapters   # List all storage adapters
prismatic storage health     # Check adapter health
prismatic storage migrate    # Run storage migrations
prismatic storage query      # Execute storage queries
```

### OSINT Intelligence Commands
```bash
prismatic osint status       # Show OSINT system status
prismatic osint european     # Deploy European OSINT (1,231 sources)
prismatic osint global       # Deploy Global OSINT (1,000+ sources)
prismatic osint search       # Search intelligence platforms
prismatic osint business     # Business intelligence operations
prismatic osint social       # Social media intelligence
```

### Agent Management
```bash
prismatic agent list         # List all available agents
prismatic agent status       # Show agent system status
prismatic agent deploy       # Deploy agent coordination
prismatic agent european     # European OSINT supreme command
prismatic agent global       # Global OSINT coordination
```

### Web Interface
```bash
prismatic web start          # Start Phoenix web server
prismatic web status         # Check web interface status
prismatic web dashboard      # Open main dashboard in browser
prismatic web analytics      # Open analytics dashboard
```

### Development Tools
```bash
prismatic dev setup          # Setup development environment
prismatic dev test           # Run test suite
prismatic dev compile        # Compile the project
prismatic dev deps           # Install dependencies
prismatic dev clean          # Clean build artifacts
```

### Deployment
```bash
prismatic deploy status      # Check deployment status
prismatic deploy nomad       # Deploy using Nomad
prismatic deploy docker      # Build Docker containers
prismatic deploy release     # Create production release
```

### Monitoring
```bash
prismatic monitor health     # System health monitoring
prismatic monitor performance # Performance metrics
prismatic monitor agents     # Agent coordination monitoring
prismatic monitor alerts     # Alert system status
```

## 🎭 Architecture

```
CLI Architecture:
├── bin/prismatic                 # Global bash wrapper
├── bin/prismatic.ex              # Main Elixir CLI implementation
├── Smart Completion System
│   ├── Git-based Caching        # Cache keyed by git ref
│   ├── Multi-shell Support      # bash, zsh, fish
│   └── Auto-installation        # Detect and install
└── Command Handlers
    ├── Storage Operations        # Adapter management
    ├── OSINT Intelligence        # Intelligence coordination
    ├── Agent Management          # Agent deployment
    ├── Web Interface             # Dashboard control
    ├── Development Tools         # Dev environment
    ├── Deployment                # Production deployment
    └── Monitoring                # System monitoring
```

## 🔄 Smart Caching Flow

```mermaid
graph TD
    A[prismatic completion bash] --> B{Check Cache}
    B -->|Cache exists| C{Git ref matches?}
    C -->|Yes| D[Return cached completion]
    C -->|No| E[Generate new completion]
    B -->|No cache| E
    E --> F[Save with git ref]
    F --> G[Return completion]
```

## 🛠️ Implementation Details

### Bash Wrapper (`bin/prismatic`)
```bash
#!/bin/bash
# Simple wrapper that:
# 1. Finds project root directory
# 2. Changes to project directory
# 3. Executes Elixir CLI with arguments
exec "$(dirname "${BASH_SOURCE[0]}")/prismatic.ex" "$@"
```

### Elixir CLI (`bin/prismatic.ex`)
- **Single-file Implementation**: Self-contained Elixir script
- **No Dependencies**: Uses only Elixir standard library
- **Command Routing**: Pattern-matched command dispatch
- **Smart Completion**: Git-cached completion generation
- **Cross-platform**: Works on Linux, macOS, Windows

### Cache Strategy
```elixir
# Cache location
cache_dir = ~/.cache/prismatic/  # or $XDG_CACHE_HOME/prismatic/

# Cache files per shell
completion_bash      # Bash completion script
completion_bash.hash # Git ref hash for bash completion
completion_zsh       # Zsh completion script
completion_zsh.hash  # Git ref hash for zsh completion
completion_fish      # Fish completion script
completion_fish.hash # Git ref hash for fish completion
```

## 🚀 Quick Start

```bash
# 1. Install globally
sudo ln -sf $(pwd)/bin/prismatic /usr/local/bin/prismatic

# 2. Setup shell completion
prismatic completion install

# 3. Setup development environment
prismatic dev setup

# 4. Start web interface
prismatic web start

# 5. Check system status
prismatic storage status
prismatic osint status
prismatic agent status
```

## 🧪 Testing CLI

```bash
# Test CLI functionality
./bin/prismatic --help
./bin/prismatic --version
./bin/prismatic storage status

# Test completion generation
./bin/prismatic completion bash
./bin/prismatic completion zsh
./bin/prismatic completion fish

# Test completion caching
./bin/prismatic completion bash  # First call - generates
./bin/prismatic completion bash  # Second call - cached
```

## 🔍 Troubleshooting

### CLI Not Found
```bash
# Check if symlink exists
ls -la /usr/local/bin/prismatic

# Recreate symlink
sudo ln -sf $(pwd)/bin/prismatic /usr/local/bin/prismatic

# Check PATH
echo $PATH | grep /usr/local/bin
```

### Completion Not Working
```bash
# Clear completion cache
prismatic completion clear-cache

# Reinstall completion
prismatic completion install

# Manual installation
prismatic completion bash > ~/.bash_completion_prismatic
source ~/.bash_completion_prismatic
```

### Permission Issues
```bash
# Fix execute permissions
chmod +x bin/prismatic
chmod +x bin/prismatic.ex

# Fix cache directory permissions
chmod -R 755 ~/.cache/prismatic/
```

## 📚 Advanced Usage

### Custom Cache Directory
```bash
# Set custom cache location
export XDG_CACHE_HOME=/custom/cache/path
prismatic completion install
```

### Completion in Scripts
```bash
# Use completion in automation
COMPLETIONS=$(prismatic completion bash)
echo "$COMPLETIONS" > /etc/bash_completion.d/prismatic
```

### Integration with CI/CD
```bash
# Cache completion in CI
prismatic completion bash > .ci/completion.bash
# Use cached completion in deployment
```

## 🤝 Contributing

### Adding New Commands
1. Add command to `get_all_commands/0`
2. Add handler function `handle_<command>_command/1`
3. Add case clause in `execute_command/2`
4. Update help text in `show_help/0`
5. Add descriptions in completion functions

### Adding New Shells
1. Add shell detection in `detect_shell/0`
2. Add generation function `generate_<shell>_completion/1`
3. Add installation logic in `install_completion_for_shell/1`
4. Update help text and documentation

---

**🌟 Prismatic Platform CLI - Unified Intelligence Command Interface** 🚀