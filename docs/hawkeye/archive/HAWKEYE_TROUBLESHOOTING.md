# HAWKEYE Troubleshooting Guide

## Common Issues and Solutions

### 1. Server Won't Start

**Symptoms:**

- `mix hawkeye.server` fails
- Port 4000 already in use error
- Cannot connect to database

**Solutions:**

```bash
# Check if port is in use
lsof -i :4000
# Kill existing process if needed
kill -9 <PID>

# Reset database connection
mix ecto.drop
mix ecto.create
mix ecto.migrate

# Clear build artifacts
rm -rf _build deps
mix deps.get
mix compile
```

### 2. Authentication Issues

**Symptoms:**

- Can't log in
- Email verification not working
- Session timeouts

**Solutions:**

```bash
# Create test user manually
mix hawkeye.create_user --email test@example.com --password Test123!

# Check user in database
mix run -e "PrismaticAccounts.get_user_by_email(\"test@example.com\") |> IO.inspect"

# Reset user password
mix run -e "PrismaticAccounts.reset_user_password(\"test@example.com\", \"NewPass123!\")"

# Clear MCP state
rm -f apps/prismatic_web/priv/mcp_state_store.dets
```

### 3. Test Failures

**Symptoms:**

- Smoke tests failing
- Isolation tests timing out
- Random test failures

**Solutions:**

```bash
# Run tests with seed for reproducibility
mix test test/hawkeye/ --seed 12345

# Run with trace for debugging
mix test test/hawkeye/ --trace

# Clear test database
MIX_ENV=test mix ecto.drop
MIX_ENV=test mix ecto.create
MIX_ENV=test mix ecto.migrate

# Run single test file
mix test test/hawkeye/specific_test.exs:42
```

### 4. Email Verification Problems

**Symptoms:**

- Verification emails not sent
- Links expired
- Token invalid errors

**Solutions:**

```bash
# Check Mailgun configuration
env | grep MAILGUN

# Test email sending manually
mix run -e "PrismaticMailer.deliver_user_confirmation_instructions(user, url)"

# Generate new confirmation token
mix run -e "PrismaticAccounts.deliver_user_confirmation_instructions(user, &url/1)"

# Manually confirm user
mix run -e "PrismaticAccounts.confirm_user(token)"
```

### 5. Landing Page Issues

**Symptoms:**

- Landing page not loading
- JavaScript errors
- Styling broken

**Solutions:**

```bash
# Rebuild assets
cd apps/prismatic_web
npm install
npm run build

# Clear Phoenix digest cache
mix phx.digest.clean

# Check guardian plug
mix run -e "PrismaticWeb.Plugs.LandingPageGuardian.check_landing_protection()"
```

### 6. Database Connection Errors

**Symptoms:**

- Postgrex connection timeout
- Pool timeout errors
- Migration failures

**Solutions:**

```bash
# Check PostgreSQL status
pg_ctl status
# or
brew services list | grep postgresql

# Restart PostgreSQL
brew services restart postgresql@14

# Increase pool size in config
# config/dev.exs
config :prismatic, Prismatic.Repo,
  pool_size: 20,
  timeout: 60_000

# Run migrations with force
mix ecto.migrate --force
```

### 7. Quality Gate Failures

**Symptoms:**

- Credo violations
- Dialyzer errors
- Compilation warnings

**Solutions:**

```bash
# Fix formatting
mix format

# Auto-fix some Credo issues
mix credo suggest --format=json | jq '.issues[] | select(.priority=="high")'

# Clear Dialyzer PLT cache
rm -rf priv/plts/
mix dialyzer --plt

# Find unused dependencies
mix deps.unlock --unused
```

### 8. Memory/Performance Issues

**Symptoms:**

- High memory usage
- Slow responses
- Process timeouts

**Solutions:**

```bash
# Monitor processes in IEx
iex> :observer.start()

# Check process info
iex> Process.list() |> Enum.map(&Process.info(&1, [:memory, :message_queue_len]))

# Garbage collect all processes
iex> :erlang.garbage_collect()

# Increase VM memory limits
export ERL_MAX_ETS_TABLES=50000
export ERL_MAX_PORTS=100000
```

### 9. Git/Version Issues

**Symptoms:**

- Merge conflicts
- Outdated dependencies
- Version mismatches

**Solutions:**

```bash
# Reset to clean state
git stash
git checkout main
git pull origin main
git checkout -b fresh-start

# Update all dependencies
mix deps.update --all

# Clean and rebuild
mix deps.clean --all
mix deps.get
mix compile --force
```

### 10. Deployment Issues

**Symptoms:**

- Fly.io deployment fails
- Environment variable missing
- Release compilation errors

**Solutions:**

```bash
# Check Fly.io status
fly status -a prismatic

# Set environment variables
fly secrets set MAILGUN_API_KEY=xxx -a prismatic

# Deploy with verbose output
fly deploy -a prismatic --verbose

# Check deployment logs
fly logs -a prismatic

# SSH into container
fly ssh console -a prismatic
```

## Debug Commands

### Information Gathering

```bash
# System information
mix hawkeye.status
hawkeye_status()

# Database state
mix run -e "Prismatic.Repo.query!(\"SELECT COUNT(*) FROM users\")"

# Check migrations
mix ecto.migrations

# List routes
mix phx.routes | grep hawkeye
```

### Quick Fixes

```bash
# Full reset (nuclear option)
hawkeye_emergency_reset()

# Quick recompile
mix compile --force

# Clear all caches
rm -rf _build deps priv/plts .elixir_ls

# Reset test environment
MIX_ENV=test mix do ecto.drop, ecto.create, ecto.migrate
```

### Advanced Debugging

```elixir
# In IEx - trace function calls
iex> :dbg.tracer()
iex> :dbg.p(:all, :c)
iex> :dbg.tpl(PrismaticWeb.AuthController, :_)

# Check supervision tree
iex> Supervisor.which_children(Prismatic.Supervisor)

# Inspect GenServer state
iex> :sys.get_state(MyGenServer)

# Force garbage collection
iex> :erlang.garbage_collect()
```

## Error Patterns

### Pattern: "Cannot connect to database"

1. Check PostgreSQL is running
1. Verify DATABASE_URL
1. Check pg_hba.conf permissions
1. Ensure user/password correct

### Pattern: "Token has expired"

1. Check token TTL configuration
1. Verify system time sync
1. Clear token cache
1. Generate new token

### Pattern: "Process timeout"

1. Increase GenServer timeout
1. Check for infinite loops
1. Add async processing
1. Use Task.async_stream

### Pattern: "Memory allocation failed"

1. Increase BEAM memory limit
1. Check for memory leaks
1. Reduce concurrent processes
1. Enable swap if needed

## Getting Help

1. **Check Logs**
  - Application: `/tmp/hawkeye_*.log`
  - Phoenix: `_build/dev/lib/prismatic_web/priv/`
  - System: `dmesg | tail`
1. **Documentation**
  - HAWKEYE README: `docs/hawkeye/`
  - Mix task help: `mix help hawkeye.{task}`
  - IEx help: `h Module.function`
1. **Support Channels**
  - GitHub Issues
  - Internal Slack: #hawkeye-dev
  - Email: hawkeye-support@prismatic.com

## Emergency Contacts

- **On-call Engineer**: Check PagerDuty
- **Database Admin**: dba@prismatic.com
- **Security Team**: security@prismatic.com
- **Platform Lead**: platform@prismatic.com

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
