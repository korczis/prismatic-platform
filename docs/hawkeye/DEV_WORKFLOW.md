# HAWKEYE Development Workflow
**Version**: 2.0.0 | **Updated**: 2025-12-28 | **Script-Based**

## Quick Start (First Time)

```bash
# 1. Clone and setup
git clone <repo> && cd prismatic-platform
source .hawkeye_aliases              # Load shortcuts (add to .zshrc for persistence)

# 2. Install dependencies
mix deps.get && npm install --prefix apps/prismatic_web

# 3. Initialize development environment
scripts/hawkeye/dev.sh               # Full setup (DB, deps, seeds)
# OR use alias:
hws                                   # Shorthand for dev.sh

# 4. Verify installation
scripts/hawkeye/verify.sh            # Run all checks
# Browser: http://localhost:4000
```

## Daily Development Flow

### Start Your Day
```bash
# Pull latest and setup
git pull origin main
scripts/hawkeye/dev.sh               # Ensures clean state, migrations, seeds

# Quick aliases available
hws                                   # Start server (dev.sh)
hwtest                                # Run tests (test.sh)
hwverify                              # Full verification (verify.sh)
hwhelp                                # Show help (help.sh)
```

### Common Development Tasks
```bash
# Feature development
git checkout -b hawkeye/feature-name
hws                                   # Start server with hot reload

# Testing workflows
hwtest                                # Quick smoke tests
hwtest --full                         # Complete test suite
hwverify                              # Full verification with quality gates

# User management
mix hawkeye.create_user --email test@example.com --password Test123!
mix hawkeye.seed_test_user           # Quick test users

# Quality checks
mix format && mix credo --strict     # Format and lint
mix quality.gates                     # Full quality verification
```

### VS Code Integration
- **Cmd+Shift+B**: Run build tasks (server, test, verify)
- **Tasks configured**: `.vscode/hawkeye.code-workspace`
- **Debugging**: F5 to start, Shift+F5 to stop

## Reset & Recovery

### Database Reset
```bash
# Standard reset (preserves users)
scripts/hawkeye/reset.sh             # OR: hwreset

# Full nuclear reset (wipes everything)
scripts/hawkeye/reset.sh --nuclear

# Manual database operations
mix ecto.drop && mix ecto.create && mix ecto.migrate
mix hawkeye.seed_test_user
```

### Emergency Recovery
```bash
# Port already in use
lsof -i :4000 | grep LISTEN
kill -9 <PID>

# Clear all build artifacts
rm -rf _build deps priv/plts .elixir_ls
mix deps.get && mix compile

# Reset MCP state
rm -f apps/prismatic_web/priv/mcp_state_store.dets

# Full system reset
scripts/hawkeye/reset.sh --nuclear && scripts/hawkeye/dev.sh
```

## Verification & Testing

### Test Commands
```bash
# Quick smoke test (essentials only)
scripts/hawkeye/test.sh              # OR: hwtest

# Full test suite
scripts/hawkeye/test.sh --full

# Specific test targets
mix test test/hawkeye/specific_test.exs
mix test test/hawkeye/ --trace      # Debug mode

# Isolation verification
mix hawkeye.isolation.verify        # OR: hwiso

# Coverage report
mix test --cover
```

### Quality Gates
```bash
# Full verification (recommended before commits)
scripts/hawkeye/verify.sh            # OR: hwverify

# Individual checks
mix compile --warnings-as-errors
mix credo --strict
mix dialyzer
mix quality.gates
```

### Pre-Commit Checklist
```bash
scripts/hawkeye/verify.sh            # Must pass all checks
git add -A
git commit -m "feat(hawkeye): description"
git push origin hawkeye/feature-name
```

## Troubleshooting Quick Reference

### Common Issues

**Server won't start**
```bash
lsof -i :4000                        # Check port usage
scripts/hawkeye/reset.sh             # Reset environment
```

**Authentication problems**
```bash
mix hawkeye.create_user --email test@test.com --password Test123!
mix run -e "PrismaticAccounts.confirm_user_by_email(\"test@test.com\")"
```

**Test failures**
```bash
MIX_ENV=test mix ecto.reset          # Reset test DB
mix test test/hawkeye/ --seed 12345  # Reproducible run
tail -f /tmp/hawkeye_*.log          # Check logs
```

**Email verification issues**
```bash
env | grep MAILGUN                   # Check config
mix run priv/repo/seeds.exs         # Reseed data
```

**Database connection errors**
```bash
brew services restart postgresql@14  # Restart PostgreSQL
mix ecto.migrate --force            # Force migrations
```

### Debug Commands
```bash
# System status
mix hawkeye.status                   # Full report
tail -f /tmp/hawkeye_*.log          # Live logs
iex -S mix phx.server                # Interactive console with Phoenix

# Quick fixes
scripts/hawkeye/reset.sh --nuclear  # Full reset
pkill -f beam.smp                    # Kill all BEAM processes
```

## Script Reference

| Script | Purpose | Alias |
|--------|---------|-------|
| `scripts/hawkeye/dev.sh` | Start development server | `hws` |
| `scripts/hawkeye/reset.sh` | Reset database/state | `hwreset` |
| `scripts/hawkeye/test.sh` | Run test suite | `hwtest` |
| `scripts/hawkeye/verify.sh` | Full verification | `hwverify` |
| `scripts/hawkeye/help.sh` | Show help/documentation | `hwhelp` |

## Environment & Support
**Required**: `DATABASE_URL`, `SECRET_KEY_BASE`
**Optional**: `MAILGUN_API_KEY`, `MAILGUN_DOMAIN`, `HUNTER_API_KEY`
**Debug**: `HAWKEYE_DEBUG=true`, `VERBOSE=true`
**Logs**: `/tmp/hawkeye_*.log` | **Help**: `scripts/hawkeye/help.sh`

---
**Philosophy**: Script-first, team-friendly, repo-versioned workflows

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
