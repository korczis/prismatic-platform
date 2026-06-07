# Installation Issues

## Common Installation Problems

### Elixir Version Issues

**Problem**: Incompatible Elixir version

```
Error: You're using Elixir 1.14.x but this app requires Elixir 1.16+
```

**Solution**: Upgrade Elixir using asdf or your package manager:

```bash
# Using asdf
asdf install elixir 1.17.2-otp-27
asdf global elixir 1.17.2-otp-27

# Using Homebrew (macOS)
brew update
brew upgrade elixir

# Verify version
elixir --version
```

### Database Connection Issues

**Problem**: PostgreSQL connection failures

```
Error: could not connect to server: Connection refused
```

**Solution**: Ensure PostgreSQL is running and configured:

```bash
# macOS with Homebrew
brew services start postgresql@14

# Linux with systemd
sudo systemctl start postgresql

# Create database user
createuser -s postgres

# Create development database
mix ecto.create
```

### Dependency Compilation Errors

**Problem**: Native dependencies failing to compile

```
Error: Failed to compile native dependency
```

**Solution**: Install build tools and retry:

```bash
# macOS
xcode-select --install

# Ubuntu/Debian
sudo apt-get install build-essential

# CentOS/RHEL
sudo yum groupinstall "Development Tools"

# Clean and recompile
mix deps.clean --all
mix deps.get
mix compile
```

### Node.js Asset Issues

**Problem**: Frontend assets not building

```
Error: Node.js version not supported
```

**Solution**: Install compatible Node.js version:

```bash
# Using nvm
nvm install 18
nvm use 18

# Verify version
node --version

# Install frontend dependencies
cd apps/prismatic_web/assets
npm install
npm run build
```

### Port Conflicts

**Problem**: Default ports already in use

```
Error: Address already in use (port 4000)
```

**Solution**: Use different ports or kill conflicting processes:

```bash
# Find process using port
lsof -i :4000

# Kill process
kill -9 <PID>

# Or use different port
PORT=4001 mix phx.server
```

### Permission Issues

**Problem**: File permission errors

```
Error: Permission denied (publickey)
```

**Solution**: Fix file permissions:

```bash
# Fix directory permissions
chmod -R 755 .

# Fix SSH key permissions
chmod 600 ~/.ssh/id_rsa

# Fix Git configuration
git config --global user.name "Your Name"
git config --global user.email "your@email.com"
```

## Environment Setup Issues

### Missing Environment Variables

**Problem**: Required environment variables not set

**Solution**: Create and configure .env file:

```bash
# Copy template
cp .env.example .env

# Required variables
export DATABASE_URL="postgresql://user:pass@localhost/prismatic_dev"
export SECRET_KEY_BASE="$(mix phx.gen.secret)"
export PHX_HOST="localhost"
export PORT="4000"
```

### SSL/TLS Certificate Issues

**Problem**: SSL certificate validation failures

**Solution**: Configure SSL settings:

```bash
# Skip SSL verification (development only)
export SSL_VERIFY="false"

# Or install certificates
brew install ca-certificates  # macOS
sudo apt-get install ca-certificates  # Ubuntu
```

## Development Environment

### Mix Dependencies

**Problem**: Mix dependencies not resolving

```
Error: Failed to use dependency from Hex
```

**Solution**: Clean and update dependencies:

```bash
# Clean everything
mix deps.unlock --all
mix deps.clean --all
rm -rf _build deps

# Fresh installation
mix local.hex --force
mix local.rebar --force
mix deps.get
mix deps.compile
```

### IEx Console Issues

**Problem**: IEx not starting or crashing

**Solution**: Debug IEx startup:

```bash
# Start with verbose output
iex --erl "-kernel shell_history enabled" -S mix

# Check for compilation errors
mix compile --warnings-as-errors

# Clear compiled code
mix clean
mix compile
```

## Docker Issues

### Container Build Failures

**Problem**: Docker build failing

**Solution**: Optimize Docker build:

```dockerfile
# Use proper base image
FROM hexpm/elixir:1.17.2-erlang-27.0.1-alpine-3.18.4

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    git \
    nodejs \
    npm

# Copy source and build
COPY . .
RUN mix deps.get --only prod
RUN mix compile
```

### Container Runtime Issues

**Problem**: Container exits immediately

**Solution**: Check container logs and fix startup:

```bash
# Check container logs
docker logs <container-id>

# Debug container
docker run -it <image> /bin/sh

# Fix port binding
docker run -p 4000:4000 <image>
```

## Getting Help

If these solutions don't resolve your issue:

1. **Check logs**: Review application logs for specific error messages
2. **Search documentation**: Look through [complete documentation](../README.md)
3. **GitHub Issues**: Search existing issues or create a new one
4. **Community Support**: Join our Discord or discussion forums
5. **Professional Support**: Contact support@prismatic-platform.com

---

**Related**: [Performance Issues](../../../sites/promo/content/glossary/performance.md) | [Database Problems](../../../sites/promo/content/glossary/database.md)