# Prismatic Platform CLI

Unified command-line interface for the Prismatic Storage, OSINT intelligence, and ARCHER tactical operations.

## Features

✅ **Complete Integration**: Single CLI with all functionality:
- 🔍 **OSINT Intelligence**: 2,500+ sources (European + Global networks)
- 🏹 **ARCHER Tactical Operations**: Supreme command and specialized variants
- 🧠 **Smart Completion**: Git hash-based caching for optimal performance
- 💾 **Storage Management**: Multi-adapter operations and health monitoring
- 🌐 **Web Interface**: Dashboard and analytics control
- 🚀 **Development**: Testing, deployment, and monitoring tools

## Installation

### Option 1: Add to PATH (Recommended)

Add the Prismatic directory to your PATH:

```bash
# Add to your shell profile (~/.bashrc, ~/.zshrc, etc.)
export PATH="$PATH:/Users/korczis/dev/prismatic-platform"

# Reload your shell or source the profile
source ~/.zshrc  # or ~/.bashrc
```

### Option 2: Create Global Symlink

```bash
# Create a symlink in /usr/local/bin (requires sudo)
sudo ln -sf /Users/korczis/dev/prismatic-platform/prismatic /usr/local/bin/prismatic
```

### Option 3: Use Relative Path (Development)

From the project directory:
```bash
./prismatic --help
./prismatic osint status
./prismatic archer supreme --osint-fusion
```

### Option 4: Create Shell Alias

```bash
# Add to your shell profile (~/.bashrc, ~/.zshrc, etc.)
alias prismatic="/Users/korczis/dev/prismatic-platform/prismatic"
```

## Usage

Once installed, you can use the `prismatic` command from anywhere:

```bash
# Show help
prismatic --help

# Show version
prismatic --version

# List all available agents
prismatic agent list

# Check OSINT system status
prismatic osint status

# Start the web interface
prismatic web start

# Development commands
prismatic dev setup
prismatic dev test
prismatic dev compile
```

## Available Commands

### Storage Commands
- `prismatic storage status` - Show storage system status
- `prismatic storage adapters` - List all storage adapters
- `prismatic storage health` - Check adapter health
- `prismatic storage migrate` - Run storage migrations

### Intelligence Commands
- `prismatic osint status` - Show OSINT system status
- `prismatic osint european` - Access European OSINT ecosystem (1,231 sources)
- `prismatic osint global` - Access Global OSINT coordination (1,000+ sources)
- `prismatic osint search` - Search intelligence platforms coordination
- `prismatic osint business` - Business corporate intelligence operations

### Agent Commands
- `prismatic agent list` - List all available agents
- `prismatic agent status` - Show agent system status
- `prismatic agent deploy` - Deploy agent coordination
- `prismatic agent european` - European OSINT supreme command

### Web Interface Commands
- `prismatic web start` - Start web interface (Phoenix server)
- `prismatic web status` - Check web interface status
- `prismatic web dashboard` - Open dashboard in browser

### Development Commands
- `prismatic dev setup` - Setup development environment
- `prismatic dev test` - Run test suite
- `prismatic dev compile` - Compile the project
- `prismatic dev deps` - Install dependencies

### Deployment Commands
- `prismatic deploy status` - Check deployment status
- `prismatic deploy nomad` - Deploy using Nomad
- `prismatic deploy docker` - Build and deploy Docker containers

### Completion Commands
- `prismatic completion bash` - Generate bash completion script (cached)
- `prismatic completion zsh` - Generate zsh completion script (cached)
- `prismatic completion fish` - Generate fish completion script (cached)
- `prismatic completion install` - Install completions for current shell
- `prismatic completion clear-cache` - Clear completion cache

### ARCHER Tactical Commands
- `prismatic archer supreme` - Ultimate tactical authority for impossible missions
- `prismatic archer stealth` - Covert operations and zero-trace missions
- `prismatic archer assault` - High-intensity overwhelming force operations
- `prismatic archer precision` - Surgical accuracy zero-margin-error missions
- `prismatic archer coordinator` - Multi-agent orchestration and synchronization

## Shell Completion

The Prismatic CLI includes intelligent shell completion with git hash-based caching for optimal performance.

### Automatic Installation

```bash
# Install completion for your current shell automatically
prismatic completion install
```

### Manual Installation

#### Bash
```bash
# Generate and install manually
prismatic completion bash > ~/.bash_completion_prismatic
echo 'source ~/.bash_completion_prismatic' >> ~/.bashrc
source ~/.bashrc
```

#### Zsh
```bash
# Generate and install manually
prismatic completion zsh > ~/.zsh_completion_prismatic
echo 'source ~/.zsh_completion_prismatic' >> ~/.zshrc
source ~/.zshrc
```

#### Fish
```bash
# Generate and install manually
mkdir -p ~/.config/fish/completions
prismatic completion fish > ~/.config/fish/completions/prismatic.fish
```

### Smart Caching

Completions are automatically cached based on git hash for performance:

- **Fast Generation**: Cached completions load instantly
- **Auto-Update**: Cache invalidates when code changes (git hash changes)
- **Cross-Shell**: Separate cache for bash, zsh, and fish
- **Storage**: Cached in `~/.cache/prismatic/completions/` (XDG_CACHE_HOME compliant)

```bash
# Clear completion cache if needed
prismatic completion clear-cache

# Check cache status (completion shows git ref)
prismatic completion bash | head -5
```

## Examples

### Development and Operations
```bash
# Setup development environment
prismatic dev setup

# Check OSINT system status
prismatic osint status

# Start web interface
prismatic web start

# Deploy with Nomad
prismatic deploy nomad

# List all agents
prismatic agent list
```

### OSINT Intelligence Operations
```bash
# Email intelligence lookup (automatic scope detection)
prismatic osint korczis@gmail.com

# European OSINT coordination (1,231 sources)
prismatic osint european

# Global OSINT network (1,000+ sources)
prismatic osint global

# Business intelligence operations
prismatic osint business
```

### ARCHER Tactical Operations
```bash
# Supreme tactical authority with full OSINT fusion
prismatic archer supreme --osint-fusion --strategic-excellence

# Stealth operations with deep cover protocols
prismatic archer stealth --deep-cover

# High-intensity assault with multi-vector tactics
prismatic archer assault --multi-vector

# Precision operations with micro-targeting
prismatic archer precision --micro-targeting

# Multi-agent coordination with swarm tactics
prismatic archer coordinator --swarm-tactics
```

### Shell Completion System
```bash
# Install completions automatically (git hash cached)
prismatic completion install

# Generate specific shell completions
prismatic completion bash
prismatic completion zsh
prismatic completion fish

# Clear completion cache
prismatic completion clear-cache
```

## Features

- 🌟 **Unified Interface**: Single command for all Prismatic operations
- 🔧 **Development Tools**: Integrated development and testing commands
- 🌐 **Web Interface**: Easy web server management
- 🤖 **Agent Management**: Complete OSINT agent coordination
- 🚀 **Deployment**: Built-in deployment tools
- 📊 **Monitoring**: System health and performance monitoring

## OSINT Intelligence Coverage

The CLI provides access to the most comprehensive OSINT ecosystem ever assembled:

- **European OSINT Ecosystem**: 1,231 sources across 12 meta-coordinators
- **Global OSINT Network**: 1,000+ sources across 5 domain coordinators
- **Total Coverage**: 2,500+ specialized OSINT sources

### European OSINT Meta-Coordinators
- EU Institutions (50 sources)
- National Sources (200 sources)
- Investigative Media (100 sources)
- European Periodicals (347 sources)
- European Security Services (159 sources)
- Fact-Checking (75 sources)
- Business Financial (100 sources)
- Sanctions Compliance (50 sources)
- Geolocation Satellite (75 sources)
- Network Cybersecurity (75 sources)
- Social Media (100 sources)
- Specialized European (100 sources)

### Global OSINT Coordinators
- Search Intelligence Platform (50+ sources)
- Business Corporate Intelligence (50+ sources)
- Geospatial Location Intelligence (50+ sources)
- Social Media People Intelligence (50+ sources)
- Cybersecurity Threat Intelligence (50+ sources)
- Hidden Gems Collection (500+ specialized sources)

## Project Structure

The CLI operates on the comprehensive Prismatic Platform:

```
prismatic-platform/
├── bin/
│   ├── prismatic          # Global CLI wrapper script
│   └── prismatic.ex       # Main Elixir CLI implementation
├── apps/
│   ├── prismatic_storage_core/   # Core storage traits
│   ├── prismatic/               # Main storage API
│   ├── prismatic_web/           # Phoenix web interface
│   └── prismatic_storage_*/     # Storage adapters
├── .claude/
│   ├── agents/                  # OSINT agent definitions
│   ├── prompts/                 # Intelligence prompts
│   ├── workflows/               # Operational workflows
│   └── fragments/               # Operational patterns
└── config/                      # Configuration files
```

## Integration with Prismatic Framework

The CLI integrates seamlessly with:

- **Prismatic Storage**: Multi-backend storage abstraction
- **OSINT Agents**: Comprehensive intelligence coordination
- **Phoenix Web Interface**: Real-time dashboards and analytics
- **European Intelligence**: Specialized European source ecosystem
- **Global Sources**: Worldwide OSINT source coordination

## Troubleshooting

### Command Not Found
If you get "command not found", ensure the PATH is set correctly:
```bash
echo $PATH | grep prismatic-platform
```

### Permission Denied
Make sure the script is executable:
```bash
chmod +x /Users/korczis/dev/prismatic-platform/bin/prismatic
```

### Project Directory Issues
The CLI must be run from within the project or with proper PATH setup. If you encounter project directory issues, try running from the project root:
```bash
cd /Users/korczis/dev/prismatic-platform
./bin/prismatic --help
```

## Contributing

The Prismatic CLI is part of the larger Prismatic Platform. See the main project documentation for contribution guidelines.

## License

Part of the Prismatic Platform project. See the main project LICENSE file for details.