# 🦅 HAWKEYE Quick Reference Card

## Essential Commands

### 🚀 Quick Start
```bash
source .hawkeye_aliases      # Load shortcuts
hawkeye_start()              # Initialize session
hws                          # Start server
```

### 🔧 Development
```bash
hwreset                      # Reset database
hwseed                       # Seed test users
hwuser                       # Create user
hwiex                        # IEx with Phoenix
hwformat                     # Format code
```

### 🧪 Testing
```bash
hwtest                       # Smoke tests
hwverify                     # Full verification
hwiso                        # Isolation check
hwcover                      # Test coverage
hawkeye_test_all()          # Complete suite
```

### 📊 Quality
```bash
hwqual                       # Quality gates
hwcredo                      # Credo strict
hwcompile                    # Compile strict
hawkeye_check()             # Quick check
```

### 📁 Navigation
```bash
hwroot                       # Project root
hwweb                        # Web app
hwvi                         # Visitor Intelligence
hwtest_dir                   # Test directory
```

### 🔍 Status
```bash
hawkeye_status()            # Full status
hwstatus                    # Git status
hwdiff                      # Git diff
hwlog                       # Git log
hwtail                      # Tail logs
```

## Mix Tasks

### Core Tasks
```bash
mix hawkeye.server          # Start server
mix hawkeye.dev.reset       # Reset dev DB
mix hawkeye.seed_test_user  # Add test user
mix hawkeye.create_user     # Create user
mix hawkeye.smoke           # Smoke tests
mix hawkeye.verify          # Full verify
mix hawkeye.isolation.verify # Isolation
mix hawkeye.simulate        # Simulation
mix hawkeye.demo            # Demo mode
```

### Helper Functions
```bash
hawkeye_start()             # Full init
hawkeye_check()             # Quick verify
hawkeye_test_all()          # All tests
hawkeye_status()            # Status report
hawkeye_emergency_reset()   # Nuclear reset
hwhelp                      # Show help
```

## File Locations

### Source Code
```
apps/prismatic/lib/mix/tasks/hawkeye*.ex     # Mix tasks
apps/prismatic_web/lib/hawkeye_web/          # Web components
apps/prismatic_visitor_intelligence/         # VI module
test/hawkeye/                                # Test files
```

### Configuration
```
.hawkeye_aliases                             # Shell aliases
.vscode/hawkeye.code-workspace              # VS Code config
HAWKEYE_CHECKLIST.md                        # Dev checklist
HAWKEYE_TROUBLESHOOTING.md                  # Debug guide
```

### Logs & State
```
/tmp/hawkeye_*.log                          # Runtime logs
priv/mcp_state_store.dets                   # MCP state
_build/dev/                                 # Build artifacts
```

## Common Workflows

### Start Development Session
```bash
source .hawkeye_aliases
hawkeye_start()
hws
# Open browser to http://localhost:4000
```

### Run Full Test Suite
```bash
hawkeye_check()        # Quick validation
hawkeye_test_all()     # Complete tests
```

### Create and Test User
```bash
hwuser --email user@example.com --password Pass123!
hwtest
hwverify
```

### Debug Failed Tests
```bash
mix test test/hawkeye/failing_test.exs --trace
tail -f /tmp/hawkeye_*.log
hwiex
# In IEx:
> :observer.start()
```

### Deploy to Production
```bash
hawkeye_check()                    # Validate
git add -A
git commit -m "feat(hawkeye): ..."
git push origin main
fly deploy -a prismatic
```

## Environment Variables

### Required
```bash
DATABASE_URL=postgres://user:pass@localhost/prismatic_dev
SECRET_KEY_BASE=xxx
PHX_HOST=localhost
PHX_PORT=4000
```

### Optional
```bash
HAWKEYE_DEBUG=true
MAILGUN_API_KEY=xxx
MAILGUN_DOMAIN=xxx
HUNTER_API_KEY=xxx
VERBOSE=true
```

## Git Workflow

### Feature Branch
```bash
git checkout -b hawkeye/feature-name
# ... make changes ...
hawkeye_check()
git add -A
git commit -m "feat(hawkeye): description"
git push origin hawkeye/feature-name
```

### Hotfix
```bash
git checkout -b hotfix/hawkeye-issue
# ... fix issue ...
hawkeye_test_all()
git commit -m "fix(hawkeye): critical fix"
git push origin hotfix/hawkeye-issue
```

## Keyboard Shortcuts (VS Code)

- `Cmd+Shift+B` - Start Hawkeye Server
- `Cmd+Shift+T` - Run Tests
- `Cmd+P` - Quick file open
- `Cmd+Shift+P` - Command palette
- `F5` - Start debugging
- `Shift+F5` - Stop debugging

## Port Reference

- `4000` - Phoenix development
- `4001` - Phoenix test
- `4002` - LiveView
- `5432` - PostgreSQL
- `6379` - Redis (if used)
- `7700` - Meilisearch (if used)

## Emergency Commands

```bash
# Full reset
hawkeye_emergency_reset()

# Kill all BEAM processes
pkill -f beam.smp

# Clear everything
rm -rf _build deps priv/plts .elixir_ls
mix deps.get && mix compile

# Reset Git
git reset --hard HEAD
git clean -xfd
```

---
**Version**: 1.0.0 | **Updated**: 2025-12-28
**Quick Help**: Type `hwhelp` for interactive help

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
