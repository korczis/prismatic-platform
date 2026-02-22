# Production Database Query Tool

Quick and easy access to production database for debugging and verification.

## Quick Start

```bash
# Get a VET record
./scripts/prod-query.sh vet VET-20251207-915696

# Open interactive console (⚠️ DANGEROUS)
./scripts/prod-query.sh console
```

## Installation

### Option 1: Direct Script (Recommended)

```bash
# Make executable (already done)
chmod +x ./scripts/prod-query.sh

# Use directly
./scripts/prod-query.sh vet VET-20251207-915696
```

### Option 2: Shell Aliases (Fastest)

Add to your `~/.zshrc`:

```bash
source ~/dev/prismatic-platform/scripts/prod-aliases.sh
```

Then use:

```bash
pvet VET-20251207-915696       # Quick VET lookup
prod-console                    # Open production console
```

### Option 3: Mix Tasks

```bash
mix prod.vet VET-20251207-915696
mix prod.console
```

## Usage Examples

### Get VET Record

```bash
$ ./scripts/prod-query.sh vet VET-20251207-915696

================================================================================
VET: VET-20251207-915696
================================================================================

Company: Futuretics s.r.o.
ICO: 05207321
Risk: minimal (0.024)
Compliant: true
Vetted: 2025-12-07 06:45:30Z

Owners: 1
  - linh nguyen (100.0%)

================================================================================
```

### Interactive Console

⚠️ **WARNING**: Direct access to production! Use with extreme caution!

```bash
$ ./scripts/prod-query.sh console

Opening production console...
⚠️  PRODUCTION - Be careful!

Erlang/OTP 27 [erts-15.2.4] [source] [64-bit]

Interactive Elixir (1.19.4) - press Ctrl+C to exit
iex(prismatic@fdaa:31:b55c:a7b:5a6:e1f6:2cac:2)1>

# Now you can run any Elixir code
iex> PrismaticCer.Vetting.get_vetting_by_id("VET-20251207-915696")
```

## Technical Details

### How It Works

Uses Fly.io SSH + Elixir RPC to execute code on the running production node:

```bash
fly ssh console --app prismatic-prod \
  -C '/app/bin/prismatic rpc "code"'
```

**Benefits**:
- ✅ Runs on the live node (Ecto already started)
- ✅ Fast (no app startup time)
- ✅ Access to all running processes
- ✅ Read-only by default (safe)

### Requirements

- Authenticated with Fly.io (`fly auth login`)
- Access to `prismatic-prod` app
- Network connection

### Performance

- **VET query**: ~2-3 seconds
- **Console startup**: ~5 seconds

## Adding More Commands

To add new commands, edit `scripts/prod-query.sh`:

```bash
cmd_my_command() {
  fly ssh console --app "$APP" -C "/app/bin/prismatic rpc '
# Your Elixir code here
IO.puts(\"Hello!\")
'" 2>&1 | grep -v "Connecting"
}

# Add to dispatcher
case "${1:-help}" in
  my-command) cmd_my_command "$2" ;;
  # ... other commands
esac
```

## Troubleshooting

### Command Not Found

```bash
chmod +x ./scripts/prod-query.sh
```

### Fly.io Auth Error

```bash
fly auth login
```

### Connection Timeout

```bash
fly status --app prismatic-prod
```

## Related

- [Production Operations](../docs/operations/PRODUCTION.md)
- [Fly.io Docs](https://fly.io/docs/)

---

**Created**: 2025-12-07
**Purpose**: Easy production database access

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
