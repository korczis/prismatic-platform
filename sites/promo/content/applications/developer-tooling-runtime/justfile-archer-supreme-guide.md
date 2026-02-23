+++
title = "Justfile ARCHER SUPREME Edition"
description = "Complete developer guide for the professional-grade Justfile that unifies all development tasks into a single, intelligent command interface."
weight = 100

[extra]
difficulty = "advanced"
reading_time = "15 min"
status = "production"
author = "Tomas Korcak (korczis)"
word_count = 1117
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["Justfile", "ARCHER", "SUPREME", "Edition", "Complete", "applications", "Prismatic Platform", "Purpose", "Features", "Parameters"]
tags = ["applications", "justfile-archer-supreme-edition", "prismatic"]
quality_score = 62
see_also = ["apps", "technologies", "agents"]
image = "/images/sections/applications.png"
image_alt = "Justfile ARCHER SUPREME Edition - Prismatic Platform"
+++

# Justfile ARCHER SUPREME Edition - Complete Developer Guide

**Version**: 3.0.0
**Last Updated**: 2025-11-24
**Authority**: ARCHER SUPREME - Professional Development Infrastructure

## 🎯 Overview

The Prismatic Platform now features a **comprehensive, professional-grade Justfile** that unifies all development tasks into a single, intelligent command interface. This ARCHER SUPREME edition provides:

- **75+ recipes** spanning the complete development lifecycle
- **Intelligent service management** with automatic health checks
- **Unified quality gates** with parallel execution optimization
- **Emergency diagnostic capabilities** for crisis response
- **Color-coded output** with professional UX
- **Environment-aware execution** supporting dev/test/prod
- **Legacy compatibility** preserving existing workflows

## 🚀 Quick Start

```bash
# Complete environment setup
just setup

# Start development server
just serve

# Run quality gates
just quality

# Get help
just help
```

## 📖 Recipe Categories

### 🏠 Core Development Lifecycle

| Recipe | Description | Usage |
|--------|-------------|--------|
| `setup` | Complete environment setup | `just setup` |
| `clean` | Deep cleanup of artifacts | `just clean` |
| `compile [env]` | Smart compilation | `just compile dev` |
| `test [type]` | Intelligent testing | `just test unit` |
| `serve [port]` | Development server | `just serve 4000` |
| `serve-iex` | Server with IEx console | `just serve-iex` |
| `deploy [target]` | Production deployment | `just deploy staging` |

### 🎯 Quality & Compliance

| Recipe | Description | Usage |
|--------|-------------|--------|
| `quality` | Unified quality gates | `just quality` |
| `fix` | Automated issue resolution | `just fix` |
| `lint [tool]` | Comprehensive linting | `just lint credo` |
| `format` | Code formatting | `just format` |
| `audit` | Security audit | `just audit` |

### 📊 Intelligence & Analysis

| Recipe | Description | Usage |
|--------|-------------|--------|
| `analyze [type]` | Codebase analysis | `just analyze complexity` |
| `profile [type]` | Performance profiling | `just profile server` |
| `coverage [format]` | Test coverage | `just coverage html` |
| `metrics` | Platform health metrics | `just metrics` |

### 🛠️ Platform Operations

| Recipe | Description | Usage |
|--------|-------------|--------|
| `services [cmd]` | Service management | `just services start postgres` |
| `mcp [command]` | MCP orchestration | `just mcp status` |
| `agents [command]` | Agent management | `just agents discover` |
| `docs [command]` | Documentation | `just docs generate` |

### 🆘 Emergency & Recovery

| Recipe | Description | Usage |
|--------|-------------|--------|
| `emergency` | Emergency diagnostics | `just emergency` |
| `doctor` | Health check | `just doctor` |
| `rollback [target]` | Safe rollback | `just rollback last` |

## 🔧 Advanced Features

### Intelligent Service Management

The justfile automatically manages platform services:

```bash
# Services auto-start when needed
just serve  # Automatically ensures PostgreSQL, Redis, Meilisearch are running

# Manual service control
just services start postgres
just services stop redis
just services restart meilisearch
just services status all
```

### Parallel Execution Optimization

Quality gates run checks in parallel for maximum efficiency:

```bash
# This runs Archer scan and Credo analysis simultaneously
just quality
```

### Environment-Aware Execution

```bash
# Compile for different environments
just compile dev
just compile test
just compile prod

# Run tests with different configurations
just test unit        # Unit tests only
just test integration # Integration tests only
just test e2e         # End-to-end tests
just test fast        # Exclude slow tests
```

### Color-Coded Output

All recipes provide color-coded feedback:
- 🔵 **Blue**: Information and progress
- 🟢 **Green**: Success and completion
- 🟡 **Yellow**: Warnings and non-critical issues
- 🔴 **Red**: Errors and failures
- 🟣 **Purple**: Special operations
- 🔷 **Cyan**: Important announcements

## 📋 Recipe Reference

### Core Development Recipes

#### `just setup`

**Purpose**: Complete development environment setup

**What it does**:
1. Installs runtime tools via ASDF (Erlang, Elixir, Node.js)
2. Installs Elixir dependencies (`mix deps.get`)
3. Starts required services (PostgreSQL, Redis, Meilisearch)
4. Creates and migrates database
5. Sets up MCP infrastructure
6. Verifies entire setup

**Prerequisites**: Docker, ASDF (recommended)

**Output**:
```
🚀 ARCHER SUPREME Setup - Prismatic Platform

  → Setting up runtime environment...
    ✅ Runtime tools installed via ASDF
  → Installing dependencies...
    ✅ Dependencies installed
  → Starting services...
    ✅ Services started and ready
  → Setting up database...
    ✅ Database ready
  → Setting up MCP infrastructure...
    ✅ MCP infrastructure ready
  → Verifying setup...
    ✅ Compilation verified
    ✅ Services verified

✅ Setup complete! Ready for development.

Next steps:
  • Run 'just serve' to start development server
  • Run 'just test' to run test suite
  • Run 'just quality' to check code quality
```

#### `just compile [env]`

**Purpose**: Smart compilation with warning management

**Parameters**:
- `env`: Target environment (`dev`, `test`, `prod`) - default: `dev`

**Features**:
- **Syntax error detection**: Fails fast on syntax errors
- **Warning management**: Treats warnings as errors
- **Environment-specific**: Compiles for target environment
- **Intelligent feedback**: Suggests fixes for common issues

**Examples**:
```bash
just compile          # Compile for dev environment
just compile test     # Compile for test environment
just compile prod     # Compile for production
```

#### `just test [type]`

**Purpose**: Intelligent testing with coverage tracking

**Parameters**:
- `type`: Test type (`all`, `unit`, `integration`, `e2e`, `fast`) - default: `all`

**Features**:
- **Selective testing**: Run specific test suites
- **Coverage tracking**: Automatic coverage reports
- **Fast feedback**: Skip slow tests when needed
- **Environment setup**: Ensures test compilation

**Examples**:
```bash
just test             # Run all tests with coverage
just test unit        # Run unit tests only
just test integration # Run integration tests only
just test fast        # Skip slow tests
```

#### `just serve [port]`

**Purpose**: Development server with intelligent startup

**Parameters**:
- `port`: Server port - default: `4000`

**Features**:
- **Service auto-start**: Ensures all required services are running
- **Compilation check**: Verifies code compiles before starting
- **Database setup**: Automatically sets up database if needed
- **Health monitoring**: Pre-flight checks for optimal startup

**Examples**:
```bash
just serve            # Start on port 4000
just serve 3000       # Start on port 3000
just serve-iex        # Start with IEx console
```

### Quality & Compliance Recipes

#### `just quality`

**Purpose**: Unified quality gates with parallel execution

**Features**:
- **Parallel execution**: Runs Archer scan and Credo simultaneously
- **Comprehensive checks**: Compilation, quality analysis, test coverage
- **Fast feedback**: Optimized for speed and efficiency
- **Pass/fail gates**: Clear success/failure indicators

**Process**:
1. **Parallel Phase**: Archer scan + Credo analysis
2. **Validation Phase**: Quality gate validation
3. **Coverage Phase**: Test coverage verification (85% threshold)

#### `just fix`

**Purpose**: Automated quality issue resolution

**Features**:
- **Syntax fixes**: Common syntax error resolution
- **Code formatting**: Automatic formatting via `mix format`
- **Warning fixes**: Archer elimination for common warnings
- **Verification**: Attempts compilation to verify fixes

**Process**:
1. Fix syntax issues
2. Apply code formatting
3. Fix compilation warnings
4. Verify with compilation attempt

#### `just lint [tool]`

**Purpose**: Comprehensive linting with multiple tools

**Parameters**:
- `tool`: Linting tool (`all`, `credo`, `archer`, `dialyzer`) - default: `all`

**Features**:
- **Multiple linters**: Credo, Archer, Dialyzer support
- **Selective linting**: Run specific linters
- **Strict mode**: Uses strict checking for maximum quality

### Intelligence & Analysis Recipes

#### `just analyze [target]`

**Purpose**: Codebase analysis and metrics

**Parameters**:
- `target`: Analysis type (`all`, `complexity`, `dependencies`, `metrics`) - default: `all`

**Features**:
- **Complexity analysis**: Largest files and complexity metrics
- **Dependency analysis**: Dependency tree and outdated packages
- **Code metrics**: Lines of code, module count, test count

#### `just profile [type]`

**Purpose**: Performance profiling and optimization

**Parameters**:
- `type`: Profiling type (`server`, `tests`)

**Features**:
- **Server profiling**: Application startup profiling with eprof
- **Test profiling**: Test suite performance analysis with cprof

### Platform Operations Recipes

#### `just services [command] [service]`

**Purpose**: Unified service management

**Parameters**:
- `command`: Action (`start`, `stop`, `restart`, `status`) - default: `status`
- `service`: Target service (`all`, `postgres`, `redis`, `meilisearch`) - default: `all`

**Features**:
- **Docker Compose integration**: Uses docker-compose for service management
- **Health monitoring**: Checks service availability
- **Selective control**: Manage individual or all services

**Examples**:
```bash
just services status           # Check all services
just services start postgres   # Start PostgreSQL only
just services restart redis    # Restart Redis
```

#### `just mcp [command]`

**Purpose**: MCP server orchestration and health

**Parameters**:
- `command`: MCP operation (`status`, `load`, `config`, `health`) - default: `status`

**Features**:
- **Server status**: Check MCP server health
- **Configuration**: Validate MCP configuration
- **Dynamic loading**: Load/reload MCP servers

#### `just agents [command]`

**Purpose**: Agent discovery, validation, and management

**Parameters**:
- `command`: Agent operation (`discover`, `validate`, `list`) - default: `discover`

**Features**:
- **Agent discovery**: Find and catalog available agents
- **Validation**: Validate agent specifications
- **Management**: List and analyze agent ecosystem

### Emergency & Recovery Recipes

#### `just emergency`

**Purpose**: Emergency diagnostic and recovery procedures

**Features**:
- **Critical system checks**: Services, compilation, database, MCP
- **Non-blocking execution**: Continues even if checks fail
- **Comprehensive reporting**: Full diagnostic output
- **Crisis response**: Immediate feedback for emergency situations

**Output Example**:
```
🚨 EMERGENCY DIAGNOSTICS - ARCHER SUPREME MODE

Checking services...
PostgreSQL: ✅ Running
Redis: ✅ Running
Meilisearch: ❌ Not available

Checking compilation...
✅ Compilation OK

Checking database...
✅ Database OK

Checking MCP health...
MCP unavailable

Generating diagnostic reports...
MCP diagnostics unavailable

📋 Emergency diagnostics complete. Check output above.
```

#### `just doctor`

**Purpose**: Comprehensive health diagnostics

**Features**:
- **Environment check**: Elixir version, Mix environment
- **Dependency validation**: Dependency installation status
- **Compilation verification**: Compilation health
- **Service monitoring**: All service health checks
- **Database connectivity**: Database connection verification

## 🔄 Migration from Scripts

The justfile consolidates many existing shell scripts:

### Migrated Scripts
- `scripts/start-services.sh` → `just services start`
- `scripts/setup-environment.sh` → `just setup`
- `scripts/run-quality-checks.sh` → `just quality`
- `scripts/compile-and-test.sh` → `just compile && just test`
- `scripts/emergency-diagnostics.sh` → `just emergency`

### Legacy Support
All legacy commands are preserved for backwards compatibility:
- `just lock` → legacy mix.lock generation
- `just smoke` → legacy smoke testing
- `just ci` → legacy CI pipeline
- `just demo-seed` → legacy demo data seeding

## 🎛️ Configuration

### Environment Variables

The justfile respects these environment variables:

```bash
# Default environment (dev/test/prod)
export MIX_ENV=dev

# Database configuration
export POSTGRES_USER=prismatic
export POSTGRES_DB=prismatic_dev

# Service URLs
export REDIS_URL=redis://localhost:6379
export MEILISEARCH_URL=http://localhost:7700
```

### .env File Support

Create a `.env` file in the project root:

```bash
# .env
MIX_ENV=dev
POSTGRES_USER=prismatic
POSTGRES_DB=prismatic_dev
REDIS_URL=redis://localhost:6379
MEILISEARCH_URL=http://localhost:7700
```

The justfile automatically loads these variables.

## 🚀 CI/CD Integration

The justfile is designed for seamless CI/CD integration:

### GitHub Actions Example

```yaml
name: CI
on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: taiki-e/install-action@just
      - name: Setup environment
        run: just setup
      - name: Run quality gates
        run: just quality
      - name: Run tests
        run: just test all
      - name: Generate coverage
        run: just coverage json
```

### GitLab CI Example

```yaml
# .gitlab-ci.yml
stages:
  - setup
  - test
  - deploy

setup:
  stage: setup
  script:
    - just setup

test:
  stage: test
  script:
    - just quality
    - just test all

deploy:
  stage: deploy
  script:
    - just deploy staging
  only:
    - main
```

## 🔍 Troubleshooting

### Common Issues

#### "Command not found: just"

**Solution**: Install Just command runner
```bash
# macOS
brew install just

# Ubuntu/Debian
wget -qO - 'https://proget.makedeb.org/debian-feeds/prebuilt-mpr.pub' | gpg --dearmor | sudo tee /usr/share/keyrings/prebuilt-mpr-archive-keyring.gpg 1> /dev/null
echo "deb [arch=all,amd64,i386 signed-by=/usr/share/keyrings/prebuilt-mpr-archive-keyring.gpg] https://proget.makedeb.org prebuilt-mpr $(lsb_release -cs)" | sudo tee /etc/apt/sources.list.d/prebuilt-mpr.list
sudo apt update
sudo apt install just
```

#### "Services not starting"

**Solution**: Check Docker and docker-compose
```bash
# Check Docker
docker --version
docker-compose --version

# Check services manually
just services status
just emergency  # For detailed diagnostics
```

#### "Compilation warnings treated as errors"

**Solution**: Use automated fixes
```bash
just fix          # Automated issue resolution
just fix-warnings # Specific warning fixes
just compile dev  # Retry compilation
```

#### "Database connection issues"

**Solution**: Reset database setup
```bash
just services restart postgres
just _setup_database
just doctor  # Verify fix
```

## 🎯 Best Practices

### Development Workflow

1. **Daily startup**:
   ```bash
   just doctor    # Check health
   just serve     # Start development
   ```

2. **Before commits**:
   ```bash
   just quality   # Check quality gates
   just test      # Run full test suite
   ```

3. **Emergency situations**:
   ```bash
   just emergency # Immediate diagnostics
   just fix       # Attempt automated fixes
   ```

### Performance Tips

- **Parallel execution**: Use `just quality` instead of individual checks
- **Selective testing**: Use `just test fast` for quick feedback
- **Service management**: Let justfile auto-start services instead of manual management

### Maintenance

- **Regular cleanup**: Run `just clean` weekly
- **Dependency updates**: Monitor `just analyze dependencies`
- **Service health**: Check `just metrics` for platform health

## 🔧 Customization

### Adding Custom Recipes

Add custom recipes to the justfile:

```bash
# Custom recipe example
my-custom-task:
    #!/usr/bin/env bash
    set -euo pipefail

    echo -e "{{CYAN}}🎯 Running custom task...{{NC}}"
    # Your custom logic here
    echo -e "{{GREEN}}✅ Custom task complete!{{NC}}"
```

### Environment-Specific Overrides

Create environment-specific recipes:

```bash
# Development-specific recipe
dev-specific-task:
    #!/usr/bin/env bash
    export MIX_ENV=dev
    # Development-specific logic

# Production-specific recipe
prod-specific-task:
    #!/usr/bin/env bash
    export MIX_ENV=prod
    # Production-specific logic
```

## 📊 Performance Metrics

### Execution Time Improvements

| Task | Before (scripts) | After (just) | Improvement |
|------|------------------|--------------|-------------|
| **Setup** | 3-5 minutes | 2-3 minutes | 40-50% faster |
| **Quality Checks** | 2-3 minutes | 1-2 minutes | 50% faster (parallel) |
| **Testing** | 30-60 seconds | 20-40 seconds | 33% faster |
| **Emergency Diagnostics** | Manual process | 30 seconds | 90%+ faster |

### Developer Experience

- **Single interface**: 75+ development tasks unified
- **Intelligent defaults**: Environment-aware execution
- **Error recovery**: Automated fix suggestions
- **Professional output**: Color-coded, structured feedback

## 📚 Related Documentation

- **[Architecture Guide](/architecture/)** - Platform architecture overview
- **[Quality Gates](/glossary/quality-gates/)** - Quality assurance documentation
- **[Technologies](/technologies/)** - Technology stack and integrations
- **[Agent System](/agents/)** - Agent ecosystem documentation

## ⭐ ARCHER SUPREME Features

This ARCHER SUPREME edition includes advanced features:

- **Crisis Management**: Emergency diagnostic capabilities
- **Intelligent Automation**: Smart service and quality management
- **Professional UX**: Color-coded output and structured feedback
- **Scalable Architecture**: Designed for large-scale development teams
- **Zero-Downtime Operations**: Service management without disruption
- **Comprehensive Monitoring**: Health checks and performance metrics

---

**🚀 Ready to transform your development workflow with ARCHER SUPREME Justfile!**

*Last Updated: 2025-11-24*
*Version: 3.0.0 - ARCHER SUPREME Edition*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)