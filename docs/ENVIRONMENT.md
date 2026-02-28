# Environment Configuration Documentation

This document provides comprehensive guidance for environment configuration in the Sig project using `.envrc` and direnv for automated environment management.

## Overview

The Sig project uses [direnv](https://direnv.net/) for automatic environment variable management. This approach ensures consistent development environments across team members and provides secure handling of sensitive configuration data.

### Key Features

- **Automatic Loading**: Environment variables are loaded/unloaded when entering/leaving the project directory
- **Security First**: Sensitive data is kept in gitignored local files
- **Template-Based**: Easy onboarding for new developers with comprehensive examples
- **Tool Integration**: Seamless integration with development tools and CI/CD
- **Validation**: Built-in checks for required variables and security warnings

## Quick Setup

### 1. Install direnv

**macOS (Homebrew)**:

```bash
brew install direnv
echo 'eval "$(direnv hook bash)"' >> ~/.bashrc  # or ~/.zshrc for zsh
```

**Ubuntu/Debian**:

```bash
sudo apt update
sudo apt install direnv
echo 'eval "$(direnv hook bash)"' >> ~/.bashrc
```

**Manual Installation**:

```bash
curl -sfL https://direnv.net/install.sh | bash
```

### 2. Configure Your Shell

Add the appropriate hook to your shell configuration:

**Bash** (`~/.bashrc`):

```bash
eval "$(direnv hook bash)"
```

**Zsh** (`~/.zshrc`):

```bash
eval "$(direnv hook zsh)"
```

**Fish** (`~/.config/fish/config.fish`):

```fish
direnv hook fish | source
```

### 3. Set Up Your Local Environment

```bash
# Clone and enter the project
git clone git@gitlab.com:korczis/sig.git
cd sig

# Copy the example configuration
cp .envrc.example .envrc.local

# Edit your local configuration
$EDITOR .envrc.local

# Allow direnv to load the configuration
direnv allow
```

## File Structure

```
sig/
├── .envrc              # Main environment configuration (tracked)
├── .envrc.example      # Template for new developers (tracked)
├── .envrc.local        # Personal secrets and overrides (gitignored)
├── .envrc.dev          # Development environment specific (gitignored)
├── .envrc.test         # Test environment specific (gitignored)
└── .envrc.prod         # Production environment specific (gitignored)
```

### File Descriptions

- **`.envrc`**: Main configuration file with project defaults and common settings
- **`.envrc.example`**: Template file with examples and documentation for new developers
- **`.envrc.local`**: Personal configuration file containing secrets and local overrides
- **`.envrc.*`**: Environment-specific configuration files for different deployment stages

## Configuration Categories

### Project Metadata

```bash
export PROJECT_NAME="sig"
export PROJECT_DESCRIPTION="Prismatic Phoenix - Multi-Agent LLM System"
export PROJECT_VERSION="0.1.1"
```

### Elixir & Phoenix

```bash
export ELIXIR_VERSION="1.18.4"
export ERLANG_VERSION="28"
export MIX_ENV="dev"
export PHX_HOST="localhost"
export PHX_PORT="4000"
export PHX_SERVER="true"
```

### Database Configuration

```bash
export DATABASE_URL="postgres://postgres:postgres@localhost:5432/sig_dev"
export DATABASE_HOST="localhost"
export DATABASE_PORT="5432"
export DATABASE_NAME="sig_dev"
export DATABASE_USER="postgres"
export DATABASE_PASSWORD="postgres"
export DATABASE_POOL_SIZE="10"
```

### Security Settings

```bash
export SECRET_KEY_BASE="your_secret_key_here"
export GUARDIAN_SECRET_KEY="your_guardian_secret"
export CORS_ORIGINS="http://localhost:4000,http://localhost:3000"
```

### GitLab Integration

```bash
export GITLAB_BASE_URL="https://gitlab.com"
export GITLAB_PROJECT_ID="73713761"
export GITLAB_TOKEN="glpat-your_token_here"
export GITLAB_WEBHOOK_SECRET="your_webhook_secret"
```

### External Services

```bash
export SMTP_HOST="localhost"
export SMTP_PORT="1025"
export SMTP_USER=""
export SMTP_PASSWORD=""
export FROM_EMAIL="noreply@localhost"
```

### Monitoring & Observability

```bash
export TELEMETRY_ENABLED="true"
export METRICS_ENABLED="true"
export LOG_LEVEL="info"
export LOG_FORMAT="console"
export HEALTH_CHECK_ENABLED="true"
```

## Security Best Practices

### 1. Secret Management

**❌ Never do this**:

```bash
# DON'T put secrets in .envrc (tracked in git)
export GITLAB_TOKEN="glpat-real-secret-token"
```

**✅ Do this instead**:

```bash
# In .envrc.local (gitignored)
export GITLAB_TOKEN="glpat-real-secret-token"
```

### 2. Default Values

The main `.envrc` file provides safe defaults for development:

```bash
# Safe default that must be overridden in production
export SECRET_KEY_BASE="${SECRET_KEY_BASE:-dev_secret_key_base_change_me_in_production_and_local_config}"
```

### 3. Environment Detection

Production environments should never use development defaults:

```bash
if [ "$MIX_ENV" = "prod" ] && [ "$SECRET_KEY_BASE" = "dev_secret_key_base_change_me_in_production_and_local_config" ]; then
  echo "🚨 SECURITY WARNING: Using development SECRET_KEY_BASE in production!"
  exit 1
fi
```

### 4. Validation Functions

Built-in validation ensures critical variables are set:

```bash
validate_env() {
  local missing_vars=()

  if [ "$MIX_ENV" = "prod" ]; then
    [ -z "$SECRET_KEY_BASE" ] && missing_vars+=("SECRET_KEY_BASE")
    [ -z "$DATABASE_URL" ] && missing_vars+=("DATABASE_URL")
  fi

  if [ ${#missing_vars[@]} -ne 0 ]; then
    echo "⚠️  Missing required environment variables:"
    printf '   - %s\n' "${missing_vars[@]}"
    return 1
  fi
}
```

## Development Workflows

### New Developer Onboarding

1. **Install Prerequisites**:

   ```bash
   # Install direnv and required tools
   brew install direnv elixir postgresql
   ```

2. **Configure Environment**:

   ```bash
   # Copy template and customize
   cp .envrc.example .envrc.local

   # Generate secure secrets
   SECRET_KEY_BASE=$(mix phx.gen.secret)
   echo "export SECRET_KEY_BASE=\"$SECRET_KEY_BASE\"" >> .envrc.local
   ```

3. **Set up Services**:

   ```bash
   # Start PostgreSQL (macOS with Homebrew)
   brew services start postgresql

   # Create databases
   mix ecto.create
   MIX_ENV=test mix ecto.create
   ```

4. **Allow direnv**:
   ```bash
   direnv allow
   ```

### Daily Development

When you `cd` into the project directory, direnv automatically:

1. Loads environment variables from `.envrc`
2. Sources `.envrc.local` if it exists
3. Validates required variables
4. Shows security warnings if needed
5. Provides helpful information

```bash
$ cd sig
✅ Sig development environment loaded
💡 Run 'env_info' for environment details
🚀 Run 'mix setup' to initialize the project
```

### Environment Information

Use the built-in helper to view your current configuration:

```bash
$ env_info
📋 Sig Development Environment
===============================
Project: sig v0.1.1
Environment: dev
Phoenix: http://localhost:4000
Database: sig_dev@localhost:5432
GitLab Project ID: 73713761
===============================
```

## CI/CD Integration

### GitLab CI Variables

The environment configuration automatically detects CI environments:

```bash
if [ -n "$CI" ]; then
  export CI_MODE="true"
  export PHX_SERVER="false"
  export MIX_ENV="test"

  # Use CI-provided values
  export GITLAB_PROJECT_ID="${CI_PROJECT_ID:-$GITLAB_PROJECT_ID}"
  export GITLAB_TOKEN="${CI_JOB_TOKEN:-$GITLAB_TOKEN}"
fi
```

### Required CI Variables

Set these in GitLab Project Settings → CI/CD → Variables:

| Variable          | Type             | Description                         |
| ----------------- | ---------------- | ----------------------------------- |
| `DATABASE_URL`    | Variable         | PostgreSQL connection string for CI |
| `SECRET_KEY_BASE` | Variable, Masked | Secret key for Phoenix              |
| `GITLAB_TOKEN`    | Variable, Masked | GitLab API token for tooling        |

### Optional CI Variables

| Variable             | Default | Description                   |
| -------------------- | ------- | ----------------------------- |
| `MIX_ENV`            | `test`  | Elixir environment            |
| `LOG_LEVEL`          | `warn`  | Logging level for tests       |
| `DATABASE_POOL_SIZE` | `1`     | Database connection pool size |

## Tool Integration

### Mix Tasks

Environment variables are automatically available in Mix tasks:

```bash
# These use the loaded environment
mix version.bump patch
mix changelog.generate
mix gitlab.status
```

### ASDF Version Management

If using ASDF, the `.tool-versions` file is automatically respected:

```bash
# .tool-versions content is used automatically
elixir 1.18.4-otp-28
erlang 28.0
nodejs 20.11.0
```

### Editor Integration

Most editors can be configured to use direnv:

**VS Code** (with direnv extension):

```json
{
  "direnv.enable": true
}
```

**Vim/Neovim** (with vim-direnv):

```vim
Plugin 'direnv/direnv.vim'
```

## Environment-Specific Configuration

### Development (.envrc.local)

```bash
# Personal development preferences
export LOG_LEVEL="debug"
export CREDO_STRICT="false"
export PHX_PORT="4001"  # Use different port

# Local services
export DATABASE_PASSWORD="mypassword"
export GITLAB_TOKEN="***REMOVED***"
```

### Testing (.envrc.test)

```bash
# Test-specific settings
export MIX_ENV="test"
export LOG_LEVEL="warn"
export DATABASE_NAME="sig_test"
export PHX_SERVER="false"
```

### Production (.envrc.prod)

```bash
# Production overrides (use with extreme caution)
export MIX_ENV="prod"
export PHX_SERVER="true"
export PHX_HOST="0.0.0.0"
export LOG_LEVEL="info"

# These should come from secure secret management
export SECRET_KEY_BASE="${SECRET_KEY_BASE}"
export DATABASE_URL="${DATABASE_URL}"
```

## Troubleshooting

### Common Issues

**direnv: error .envrc is blocked**

```bash
# Solution: Allow the configuration
direnv allow
```

**Environment variables not loading**

```bash
# Check direnv is hooked in your shell
echo $DIRENV_DIR

# Reload configuration
direnv reload
```

**Database connection refused**

```bash
# Check PostgreSQL is running
pg_ctl status

# Verify connection settings
echo $DATABASE_URL
```

**Mix tasks failing**

```bash
# Ensure environment is loaded
env | grep MIX_ENV

# Verify dependencies
mix deps.get
```

### Debug Commands

```bash
# Show all environment variables
direnv show_dump

# Check direnv status
direnv status

# View loaded configuration
env | grep -E "^(MIX_|PHX_|DATABASE_|GITLAB_)"

# Test database connection
mix run -e "Ecto.Adapters.SQL.query!(Sig.Repo, \"SELECT 1\")"
```

## Migration from Other Systems

### From Docker Compose

If migrating from a `docker-compose.yml` setup:

```bash
# Old: docker-compose.yml
services:
  db:
    image: postgres:15
    environment:
      POSTGRES_PASSWORD: postgres

# New: .envrc.local
export DATABASE_PASSWORD="postgres"
export DATABASE_HOST="localhost"  # Instead of "db"
```

### From .env Files

If migrating from traditional `.env` files:

```bash
# Old: .env
SECRET_KEY_BASE=abc123
GITLAB_TOKEN=glpat-xyz

# New: .envrc.local
export SECRET_KEY_BASE="abc123"
export GITLAB_TOKEN="glpat-xyz"
```

### From Shell Scripts

If migrating from shell scripts:

```bash
# Old: setup.sh
export MIX_ENV=dev
mix deps.get

# New: Automatic with direnv
# Variables are loaded automatically when entering directory
```

## Security Considerations

### Secrets Management

1. **Never commit secrets**: Use `.envrc.local` for sensitive data
2. **Use strong secrets**: Generate with `mix phx.gen.secret`
3. **Rotate regularly**: Update tokens and secrets periodically
4. **Principle of least privilege**: Use minimal required permissions

### Production Security

1. **Separate configurations**: Never use development settings in production
2. **Environment validation**: Validate all required variables are set
3. **Secure transmission**: Use encrypted channels for secret distribution
4. **Audit access**: Monitor who has access to production secrets

### Development Security

1. **Local isolation**: Keep development secrets separate from production
2. **Team sharing**: Use shared development resources when appropriate
3. **Regular cleanup**: Remove unused tokens and access keys

## Best Practices

### Configuration Organization

1. **Logical grouping**: Group related variables together
2. **Clear documentation**: Comment complex or non-obvious settings
3. **Consistent naming**: Use clear, descriptive variable names
4. **Default values**: Provide sensible defaults for development

### Team Collaboration

1. **Keep .envrc.example updated**: Reflect current requirements
2. **Document changes**: Note when new variables are added
3. **Version compatibility**: Ensure backwards compatibility when possible
4. **Communication**: Notify team of breaking configuration changes

### Maintenance

1. **Regular review**: Audit configuration regularly
2. **Remove unused variables**: Clean up obsolete settings
3. **Update documentation**: Keep this guide current
4. **Test configurations**: Verify setup works for new team members

## Advanced Usage

### Custom Validation

Add project-specific validation:

```bash
# In .envrc.local
validate_project_specific() {
  if [ "$MIX_ENV" = "dev" ] && ! command -v mix >/dev/null 2>&1; then
    echo "❌ Elixir/Mix not found. Install with: brew install elixir"
    return 1
  fi

  if [ -n "$GITLAB_TOKEN" ] && ! echo "$GITLAB_TOKEN" | grep -q "^glpat-"; then
    echo "⚠️  GITLAB_TOKEN should start with 'glpat-'"
  fi
}

# Add to validation chain
validate_project_specific
```

### Dynamic Configuration

Load configuration based on current git branch:

```bash
# In .envrc
CURRENT_BRANCH=$(git branch --show-current 2>/dev/null || echo "main")
if [ "$CURRENT_BRANCH" = "staging" ]; then
  source_env .envrc.staging
fi
```

### Integration Testing

Test environment setup:

```bash
#!/usr/bin/env bash
# test-env.sh
set -e

echo "🧪 Testing environment configuration..."

# Test required variables
test -n "$SECRET_KEY_BASE" || (echo "❌ SECRET_KEY_BASE not set" && exit 1)
test -n "$DATABASE_URL" || (echo "❌ DATABASE_URL not set" && exit 1)

# Test database connection
mix run -e "Ecto.Adapters.SQL.query!(Sig.Repo, \"SELECT 1\")" || (echo "❌ Database connection failed" && exit 1)

# Test Mix tasks
mix compile || (echo "❌ Compilation failed" && exit 1)

echo "✅ Environment configuration test passed"
```

## Support and Resources

### Getting Help

1. **Project Documentation**: Check `lib/mix/TOOLING.md` for tool-specific help
2. **direnv Documentation**: Visit [direnv.net](https://direnv.net/)
3. **Team Support**: Ask in project channels or create an issue

### External Resources

- [direnv Installation Guide](https://direnv.net/docs/installation.html)
- [Phoenix Environment Configuration](https://hexdocs.pm/phoenix/deployment.html)
- [Elixir Environment Variables](https://elixir-lang.org/getting-started/mix-otp/config-and-releases.html)
- [GitLab CI Variables](https://docs.gitlab.com/ee/ci/variables/)

### Related Documentation

- [`README.md`](../README.md) - Project overview and setup
- [`lib/mix/TOOLING.md`](../lib/mix/TOOLING.md) - Development tooling guide
- [`SYSTEM_INSTRUCTIONS.md`](../SYSTEM_INSTRUCTIONS.md) - Core system instructions
- [`PROJECT_INSTRUCTIONS.md`](../PROJECT_INSTRUCTIONS.md) - Project workflow guidelines

---

_This environment configuration follows ADR-0001 (Core System Instructions) and ADR-0002 (Project Instructions & Workflow) for consistency and security._

**Last Updated**: December 19, 2024
**Version**: 0.1.1
**Maintainer**: Sig Development Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
