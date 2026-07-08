# Prismatic Platform - Livebook Integration

This directory contains interactive Livebooks for exploring and working with the Prismatic Platform.

## 🚀 Quick Start

### Launch Livebook

**Using Just (Recommended)**:
```bash
just livebook              # Connect to local Prismatic
just livebook-remote       # Connect to prismatic-platform.com
just livebook-standalone   # No node connection
```

**Using Mix Tasks**:
```bash
mix livebook                # Connect to local Prismatic (default)
mix livebook --local       # Explicit local connection
mix livebook --remote      # Connect to prismatic-platform.com
mix livebook --standalone  # No node connection
```

### Custom Connections

```bash
# Custom node and cookie
mix livebook --node myapp@server.com --cookie secret123

# Remote connection with environment variable
export PRISMATIC_REMOTE_COOKIE="your_production_cookie"
mix livebook --remote
```

## 📁 Notebook Organization

### Core Notebooks

- **[getting_started_with_tooling.livemd](./getting_started_with_tooling.livemd)** - New tooling overview (start here!)
- **[getting_started.livemd](./getting_started.livemd)** - Storage adapter introduction
- **[multi_adapter_usage.livemd](./multi_adapter_usage.livemd)** - Multi-backend storage usage

### Development Tools

- **[development/prismatic-connect.livemd](./development/prismatic-connect.livemd)** - Live system connection guide
- **[development/assisted-crawler-development.livemd](./development/assisted-crawler-development.livemd)** - Development utilities

### Feature-Specific Notebooks

The `features/` directory contains 20+ notebooks for specific platform features:

- **[features/f059_llm_ide.livemd](./features/f059_llm_ide.livemd)** - LLM integration tools
- **[features/f019_top_performers_display.livemd](./features/f019_top_performers_display.livemd)** - Performance analytics
- And many more...

### OSINT Analysis

The `osint/` directory contains notebooks for intelligence gathering and analysis.

## 🔧 Setup for Live Connections

To connect Livebook to a running Prismatic instance, you need to enable distributed mode:

### Option 1: Environment Variables (Recommended)

```bash
export ENABLE_DISTRIBUTION=true
export ERLANG_NODENAME="prismatic@$(hostname)"
export RELEASE_COOKIE="your_development_cookie"
iex -S mix phx.server
```

### Option 2: Direct IEx Launch

```bash
iex --name prismatic@localhost --cookie prismatic_dev -S mix phx.server
```

### Option 3: Remote Production Connection

```bash
export PRISMATIC_REMOTE_COOKIE="your_production_cookie"
mix livebook --remote
```

## 🛡️ Security Notes

1. **Development Only**: Distribution should only be enabled in development/testing
2. **Cookie Security**: Never use predictable cookies in production
3. **Network Security**: Ensure firewalls allow Erlang distribution ports (4369 + dynamic range)
4. **Node Naming**: Node names must match exactly between Livebook and target system

## 🔍 Troubleshooting

### Livebook Not Found

If you get "The task 'livebook' could not be found":

```bash
# Install Livebook globally
mix escript.install hex livebook

# Or use system package manager
brew install livebook
```

### Connection Failures

1. **Check if Prismatic is running** with distribution enabled
2. **Verify node name** matches between Livebook and Prismatic
3. **Ensure cookie** is correct and matches
4. **Check network connectivity** for remote connections

### Compilation Issues

If you see compilation errors:

```bash
# Clean and recompile
mix deps.clean --all
mix deps.get
mix compile
```

## 🎯 Best Practices

### Node Naming Conventions

- **Local Development**: `prismatic@localhost` or `prismatic@$(hostname)`
- **Staging**: `prismatic-staging@internal.domain`
- **Production**: `prismatic-prod@production.domain`

### Cookie Management

- **Development**: Simple memorable cookies like `prismatic_dev`
- **Production**: Strong random cookies stored securely
- **Environment Variables**: Always use env vars, never hardcode

### Notebook Organization

- **Keep examples simple** and well-documented
- **Include error handling** in production code examples
- **Provide context** for each operation
- **Test examples** before committing

## 📚 Related Documentation

- **[Platform CLAUDE.md](../CLAUDE.md)** - Main platform documentation
- **[Development Guide](../docs/development/)** - Development setup and workflows
- **[Architecture Guide](../docs/architecture/)** - System architecture overview

## 🛠️ Advanced Features

### Automatic Node Discovery

The mix task automatically tries to discover running Prismatic nodes using common naming patterns.

### Port Management

Livebook automatically finds available ports starting from 8080 to avoid conflicts.

### Environment Detection

The tooling automatically detects whether you're connecting to local or remote instances based on node names and network configuration.

## 🎉 Getting Started

1. **Start here**: [getting_started_with_tooling.livemd](./getting_started_with_tooling.livemd)
2. **Explore connections**: [development/prismatic-connect.livemd](./development/prismatic-connect.livemd)
3. **Try features**: Browse the `features/` directory
4. **Analyze intelligence**: Explore `osint/` notebooks

Happy exploring! 🚀

---

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Part of the Prismatic Platform