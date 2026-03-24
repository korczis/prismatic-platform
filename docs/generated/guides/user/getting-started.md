# Getting Started with Prismatic Platform

Welcome to the Prismatic Platform! This guide will help you get up and running quickly.

## Prerequisites

Before getting started, ensure you have:

- **Elixir 1.16+** and **Erlang/OTP 27+**
- **PostgreSQL 14+** for data persistence
- **Node.js 18+** for frontend assets
- **Git** for version control
- **Docker** (optional, for containerized deployment)

## Quick Installation

### 1. Clone the Repository

```bash
git clone https://github.com/korczis/prismatic-platform.git
cd prismatic-platform
```

### 2. Install Dependencies

```bash
# Install Elixir dependencies
mix deps.get

# Install Node.js dependencies
cd apps/prismatic_web/assets && npm install && cd ../../..

# Install development tools
mix ecto.setup
```

### 3. Configure Environment

```bash
# Copy environment template
cp .env.example .env

# Edit configuration
export DATABASE_URL="postgresql://user:pass@localhost/prismatic_dev"
export SECRET_KEY_BASE="***REMOVED***-base"
```

### 4. Start the Platform

```bash
# Start Phoenix server
mix phx.server

# Or start with IEx console
iex -S mix phx.server
```

### 5. Access the Platform

Open your browser to:
- **Web Interface**: http://localhost:4000
- **API Gateway**: http://localhost:4004
- **API Documentation**: http://localhost:4004/api/swaggerui

## First Investigation

Let's run your first OSINT investigation:

### 1. Navigate to OSINT Hub

1. Open http://localhost:4000
2. Navigate to "OSINT" → "Investigation Hub"
3. Click "New Investigation"

### 2. Create Investigation Case

```
Target: example.com
Type: Domain Investigation
Priority: Normal
```

### 3. Execute OSINT Tools

1. Select tools: Shodan, VirusTotal, WHOIS
2. Click "Start Investigation"
3. Monitor real-time progress
4. Review results and generated report

### 4. Export Results

- Download PDF report
- Export JSON data
- Share investigation link

## Next Steps

Now that you have the platform running:

1. **[Explore OSINT Tools](osint-investigations.md)** - Learn about 127+ intelligence tools
2. **[Manage AI Agents](agent-management.md)** - Work with 1,090+ specialized agents
3. **[Configure Storage](../../../troubleshooting/installation.md)** - Set up data persistence
4. **[Use the API](../../api/README.md)** - Integrate with external systems

## Common Issues

### Database Connection Error

```
Error: could not connect to database
```

**Solution**: Check PostgreSQL is running and credentials are correct:

```bash
# Check PostgreSQL status
brew services list | grep postgresql

# Start PostgreSQL
brew services start postgresql

# Verify connection
psql -h localhost -U postgres -d prismatic_dev
```

### Port Already in Use

```
Error: Address already in use (port 4000)
```

**Solution**: Find and stop the process using the port:

```bash
# Find process using port 4000
lsof -i :4000

# Kill the process
kill -9 <PID>

# Or use different port
PORT=4001 mix phx.server
```

### Missing Dependencies

```
Error: Could not find dependency
```

**Solution**: Clean and reinstall dependencies:

```bash
# Clean build artifacts
mix clean

# Get fresh dependencies
rm -rf deps _build
mix deps.get
mix compile
```

## Getting Help

- **Documentation**: Complete docs at [Platform Docs](../../README.md)
- **API Reference**: Interactive docs at http://localhost:4004/api/swaggerui
- **Community**: GitHub discussions and issues
- **Support**: Contact support@prismatic-platform.com

---

**Next**: [OSINT Investigations Guide](osint-investigations.md)