# Production Database Query System

Easy and safe access to production database for quick queries and debugging.

## Quick Start

### Option 1: Shell Script (Recommended)

```bash
# Show help
./scripts/prod-query.sh help

# Get a VET record
./scripts/prod-query.sh vet VET-20251207-915696

# List recent VETs
./scripts/prod-query.sh list-vets 10

# Get database statistics
./scripts/prod-query.sh stats
```

### Option 2: Mix Tasks

```bash
# Get a VET record
mix prod.vet VET-20251207-915696

# List recent VETs
mix prod.list 10

# Get database statistics
mix prod.stats

# Health check
mix prod.health
```

### Option 3: Shell Aliases (Fastest)

Add to your `~/.zshrc` or `~/.bashrc`:

```bash
source ~/dev/prismatic-platform/scripts/prod-aliases.sh
```

Then use quick commands:

```bash
# Quick VET lookup
pvet VET-20251207-915696

# List VETs
prod-list 20

# Stats
prod-stats
```

## Available Commands

### 1. Get VET Record

```bash
# Shell script
./scripts/prod-query.sh vet VET-20251207-915696

# Mix task
mix prod.vet VET-20251207-915696

# Alias (after sourcing prod-aliases.sh)
pvet VET-20251207-915696
```

**Output:**
```
================================================================================
VET RECORD: VET-20251207-915696
================================================================================

📋 BASIC INFO:
   Company: Futuretics s.r.o.
   ICO: 05207321
   Vetted: 2025-12-07 06:45:30Z

🎯 RISK:
   Level: minimal
   Score: 0.024
   Compliant: true

👥 OWNERS (1):
   - linh nguyen (100.0%)

================================================================================
```

### 2. List Recent VETs

```bash
# Default: 10 recent VETs
./scripts/prod-query.sh list-vets

# Custom limit
./scripts/prod-query.sh list-vets 20

# Mix task
mix prod.list 20

# Alias
prod-list 20
```

**Output:**
```
================================================================================
RECENT VETS (limit: 10)
================================================================================

VET-20251207-915696 | Futuretics s.r.o. (05207321)
  Risk: minimal | ✅ | 2025-12-07 06:45:30Z

VET-20251207-154228 | Another Company s.r.o. (12345678)
  Risk: low | ✅ | 2025-12-07 05:30:15Z

...
```

### 3. Count VETs

```bash
./scripts/prod-query.sh count-vets
mix prod.count
prod-count
```

**Output:**
```
📊 Total VETs in database: 142
```

### 4. Database Statistics

```bash
./scripts/prod-query.sh stats
mix prod.stats
prod-stats
```

**Output:**
```
================================================================================
PRODUCTION DATABASE STATISTICS
================================================================================

📊 Total VETs: 142

🎯 Risk Distribution:
   minimal: 45
   low: 68
   medium: 23
   high: 6

✅ Compliance Rate: 94.4% (134/142)
📅 VETs Today: 8

================================================================================
```

### 5. Health Check

```bash
./scripts/prod-query.sh health
mix prod.health
prod-health
```

**Output:**
```
================================================================================
PRODUCTION HEALTH CHECK
================================================================================

✅ Database: Connected
✅ Application: Running
✅ Node: prismatic@fdaa:31:b55c:a7b:5a6:e1f6:2cac:2

📊 Statistics:
   VETs: 142

================================================================================
```

### 6. Custom Query

⚠️ **DANGEROUS** - Only use if you know what you're doing!

```bash
# Shell script
./scripts/prod-query.sh query "Prismatic.Repo.aggregate(PrismaticCer.Vetting, :count)"

# Mix task
mix prod.query "Prismatic.Repo.aggregate(PrismaticCer.Vetting, :count)"

# Alias
prod-query "Prismatic.Repo.all(PrismaticCer.Vetting) |> Enum.take(5)"
```

### 7. Interactive Console

⚠️ **EXTREMELY DANGEROUS** - Direct access to production!

```bash
./scripts/prod-query.sh console
mix prod.console
prod-console
```

This opens a live IEx console on the production node. **Use with extreme caution!**

## Installation

### 1. Scripts are Ready to Use

The shell script is already executable:

```bash
./scripts/prod-query.sh help
```

### 2. Setup Shell Aliases (Optional)

Add to your `~/.zshrc`:

```bash
# Production query aliases
source ~/dev/prismatic-platform/scripts/prod-aliases.sh
```

Then reload your shell:

```bash
source ~/.zshrc
```

### 3. Mix Tasks are Available

Mix tasks work immediately without installation:

```bash
mix prod.vet VET-20251207-915696
```

## Technical Details

### How It Works

The system uses Fly.io's SSH tunneling combined with Elixir's RPC (Remote Procedure Call) to execute code on the running production node:

```bash
fly ssh console --app prismatic-prod -C '/app/bin/prismatic rpc "code"'
```

**Key advantages:**
- ✅ Executes on the **running node** (Ecto repo already started)
- ✅ No need to start a new BEAM instance
- ✅ Access to all running GenServers and ETS tables
- ✅ Fast execution (no application startup time)
- ✅ Safe (read-only queries by default)

### Security Considerations

1. **Read-Only by Default**: All built-in commands are read-only queries
2. **No Destructive Operations**: The common commands don't modify data
3. **Audit Trail**: All SSH connections are logged by Fly.io
4. **Requires Fly.io Auth**: Must be authenticated with `fly auth login`

⚠️ **Warning**: The `query` and `console` commands allow arbitrary code execution on production!

### Performance

- **VET lookup**: ~2-3 seconds (includes SSH connection overhead)
- **List queries**: ~3-5 seconds
- **Stats queries**: ~5-10 seconds (aggregation queries)
- **Console startup**: ~5-10 seconds

## Examples

### Daily Operations

```bash
# Morning check
prod-stats

# Check specific VET
pvet VET-20251207-915696

# See today's activity
prod-list 20

# Health check before deployment
prod-health
```

### Debugging

```bash
# Find a specific company
prod-query "import Ecto.Query; Prismatic.Repo.one(from v in PrismaticCer.Vetting, where: v.ico == \"05207321\")"

# Count high-risk VETs
prod-query "import Ecto.Query; Prismatic.Repo.aggregate(from(v in PrismaticCer.Vetting, where: v.risk_level == :high), :count)"

# Get recent errors
prod-console
# Then in console:
> PrismaticCer.Vetting.get_vetting_by_id("VET-ID")
```

### Monitoring

```bash
# Create a monitoring script
cat > monitor-prod.sh <<'EOF'
#!/bin/bash
while true; do
  clear
  echo "=== Production Monitor ==="
  date
  ./scripts/prod-query.sh health
  ./scripts/prod-query.sh stats
  sleep 60
done
EOF

chmod +x monitor-prod.sh
./monitor-prod.sh
```

## Troubleshooting

### Command Not Found

```bash
# Make sure script is executable
chmod +x ./scripts/prod-query.sh

# Try full path
/Users/linhnguyen/dev/prismatic-platform/scripts/prod-query.sh help
```

### Fly.io Authentication Error

```bash
# Login to Fly.io
fly auth login

# Verify access
fly apps list
```

### Connection Timeout

```bash
# Check Fly.io status
fly status --app prismatic-prod

# Check if app is running
fly scale show --app prismatic-prod
```

### RPC Error

```bash
# Check if the application is fully started
fly logs --app prismatic-prod

# Try health check first
./scripts/prod-query.sh health
```

## Development

### Adding New Commands

Edit `scripts/prod-query.sh` and add a new function:

```bash
cmd_my_command() {
  rpc_exec "
    # Your Elixir code here
    IO.puts(\"Hello from production!\")
  "
}

# Add to dispatcher
case "${1:-help}" in
  my-command)
    cmd_my_command "$2"
    ;;
  # ... other commands
esac
```

### Adding Mix Tasks

Edit `lib/mix/tasks/prod.ex`:

```elixir
defmodule Mix.Tasks.Prod.MyCommand do
  use Mix.Task

  @shortdoc "Description of my command"

  def run(args) do
    System.cmd("./scripts/prod-query.sh", ["my-command" | args],
               into: IO.stream(:stdio, :line))
  end
end
```

## Related Documentation

- [Fly.io SSH Console](https://fly.io/docs/flyctl/ssh-console/)
- [Elixir Release RPC](https://hexdocs.pm/mix/Mix.Tasks.Release.html#module-rpc)
- [Production Operations Guide](../docs/operations/PRODUCTION.md)

---

**Created**: 2025-12-07
**Author**: Claude (Anthropic)
**Purpose**: Easy production database access for debugging and monitoring

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
