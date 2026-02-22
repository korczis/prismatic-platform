# HAWKEYE KNOWN GOOD CONFIGURATION

**Version**: 2.0.0 (HARD ISOLATION COMPLETE)
**Last Updated**: 2025-12-28 (Phase 4 Complete)
**Status**: ✅ Production Ready with Hard Isolation
**Purpose**: Canonical development setup and troubleshooting guide for HAWKEYE hard isolation

## 📋 Quick Reference

### Canonical Start Command (Hard Isolation)

```bash
PRISMATIC_MODE=hawkeye PORT=4001 mix phx.server
```

**Note**: Database isolation is now automatic via `PrismaticHawkeye.Repo` configuration.

### Expected Database
- **Development**: `hawkeye_dev` (enforced by DB sanity guard)
- **Test**: `hawkeye_test`
- **Production**: `hawkeye_prod` (via runtime.exs)

### Expected Port
- **4001** (dedicated Hawkeye endpoint, isolated from main Prismatic port 4000)

## 🏗️ HARD ISOLATION ARCHITECTURE (NEW)

**4 Core Components**:
1. **`apps/prismatic_hawkeye/`** - Domain OTP app with `PrismaticHawkeye.Repo`
2. **`apps/prismatic_hawkeye_web/`** - Web OTP app with dedicated endpoint (port 4001)
3. **Conditional Startup** - Only starts when `PRISMATIC_MODE=hawkeye`
4. **Database Sanity Guard** - Prevents drift via `SELECT current_database()`

## 🔒 ABSOLUTE INVARIANTS (ENHANCED)

**Enhanced Guardrails** (as of Phase 4):

1. **Database Identity Enforcement**
   - Automatic verification: `SELECT current_database()` must return `hawkeye_dev`
   - Runs on startup when `PRISMATIC_MODE=hawkeye` AND `MIX_ENV=dev`
   - **BLOCKS startup** if drift detected with detailed error message

2. **Application Isolation**
   - Hawkeye endpoint only starts in Hawkeye mode
   - Zero impact on default Prismatic mode
   - Dedicated supervision tree and repo

3. **Session Isolation**
   - Session cookies: "_hawkeye_session" (prevents conflicts)
   - Dedicated secret key base for Hawkeye

## 🚀 Development Setup

### Prerequisites

1. **PostgreSQL Running**
   ```bash
   # Verify PostgreSQL is running
   psql -h localhost -U postgres -c "SELECT version();"
   ```

2. **Database Exists**
   ```bash
   # Create if needed
   createdb -h localhost -U postgres hawkeye_dev
   ```

3. **User Data Present**
   ```bash
   # Verify test user exists
   PGPASSWORD=postgres psql -h localhost -U postgres -d hawkeye_dev -c \
     "SELECT email, confirmed_at IS NOT NULL as confirmed FROM users WHERE email = 'kunda@kunda.aaa';"
   ```

### Start Development Server

```bash
# Full command with all required environment variables
DATABASE_URL="postgres://postgres:postgres@localhost:5432/hawkeye_dev" \
PRISMATIC_MODE=hawkeye \
HAWKEYE_STANDALONE_MODE=true \
PORT=4001 \
MIX_ENV=dev \
DISABLE_DUCKDB=true \
mix phx.server
```

### Verification Checklist

After starting, verify these components:

1. **✅ Database Guardrail Logs**
   ```
   HAWKEYE DATABASE CHECK: Current database = "hawkeye_dev"
   HAWKEYE DATABASE CHECK: ✅ Using correct database (hawkeye_dev)
   ```

2. **✅ Server Startup**
   ```
   Access PrismaticWeb.Endpoint at http://localhost:4001
   ```

3. **✅ Routes Available**
   - http://localhost:4001/ (root)
   - http://localhost:4001/hawkeye (main page)
   - http://localhost:4001/hawkeye/login
   - http://localhost:4001/hawkeye/register

## 🔗 Expected Routes and Redirects

### Canonical Routes (Primary)
| Route | Method | Purpose | Expected Response |
|-------|--------|---------|-------------------|
| `/` | GET | Root page | 200 |
| `/hawkeye` | GET | HAWKEYE main page | 200 |
| `/hawkeye/login` | GET | Login form | 200 |
| `/hawkeye/register` | GET | Registration form | 200 |
| `/hawkeye/login` | POST | Login submission | 302 or 422 |
| `/dashboard` | GET | Dashboard (auth required) | 200 or 302→auth |

### Legacy Routes (Compatibility)
| Route | Method | Expected Behavior |
|-------|--------|-------------------|
| `/login` | GET | 200 or 302→/hawkeye/login |
| `/users/log_in` | GET | 200 or 302→/hawkeye/login |
| `/users/register` | GET | 200 or 302→/hawkeye/register |
| `/users/log_in` | POST | Accepts auth submissions |
| `/users/log_out` | GET | 200 or 302 |

## 📧 Email Configuration

**Note**: Email functionality uses main Prismatic mailbox at `localhost:4000/dev/mailbox`.
No separate mailbox exists for Hawkeye endpoint at port 4001.

## 🔧 Troubleshooting Guide

### Problem: "Invalid email or password"

**Root Cause**: Database mismatch or missing user data

**Solution**:
1. Verify database configuration:
   ```bash
   echo "DATABASE_URL: ${DATABASE_URL}"
   echo "Expected: postgres://postgres:postgres@localhost:5432/hawkeye_dev"
   ```

2. Check user exists in correct database:
   ```bash
   PGPASSWORD=postgres psql -h localhost -U postgres -d hawkeye_dev -c \
     "SELECT email, confirmed_at IS NOT NULL as confirmed, LENGTH(hashed_password) as hash_len FROM users WHERE email = 'kunda@kunda.aaa';"
   ```

3. If user missing, seed test data:
   ```bash
   mix hawkeye.seed_test_user
   ```

### Problem: "HAWKEYE_MODE ABORT: WRONG DATABASE DETECTED!"

**Root Cause**: Database guardrail preventing wrong database usage

**Solution**: Set correct DATABASE_URL:
```bash
export DATABASE_URL="postgres://postgres:postgres@localhost:5432/hawkeye_dev"
```

**Why This Happens**:
- Default config uses `prismatic_web_dev`
- HAWKEYE mode requires `hawkeye_dev`
- Guardrail enforces this invariant

### Problem: Server won't start

**Common Causes & Solutions**:

1. **Port 4001 already in use**
   ```bash
   # Find and kill process using port 4001
   lsof -ti:4001 | xargs kill
   ```

2. **PostgreSQL not running**
   ```bash
   # Check PostgreSQL status
   pg_ctl -D /usr/local/var/postgres status
   # Start if needed
   brew services start postgresql
   ```

3. **Database doesn't exist**
   ```bash
   createdb -h localhost -U postgres hawkeye_dev
   ```

4. **Missing dependencies**
   ```bash
   mix deps.get
   mix ecto.migrate
   ```

### Problem: Routes return 404

**Investigation Steps**:

1. Check if server is in HAWKEYE mode:
   ```bash
   echo "PRISMATIC_MODE: ${PRISMATIC_MODE}"
   # Should be: hawkeye
   ```

2. Verify routes with Phoenix:
   ```bash
   PRISMATIC_MODE=hawkeye mix phx.routes | grep -E "(hawkeye|login|register)"
   ```

3. Run router invariants test:
   ```bash
   mix test apps/prismatic_hawkeye_web/test/prismatic_hawkeye_web/router_invariants_test.exs
   ```

### Problem: Authentication issues

**Debugging Steps**:

1. **Check authentication context**:
   ```bash
   # Verify Accounts module is available
   grep -r "defmodule.*Accounts" apps/prismatic_web/lib/
   ```

2. **Test password verification**:
   ```elixir
   # In iex -S mix
   email = "kunda@kunda.aaa"
   password = "Test123!"
   Bcrypt.verify_pass(password, "$2b$12$WnuP8xY9pO7YzRgzNj0X8Oqv7F6bZKkQRbz8JvKZuE4dLx8E6KRfe")
   ```

3. **Check session configuration**:
   ```bash
   grep -A5 -B5 "session" config/dev.exs
   ```

## 🧪 Testing and Validation

### Three-Layer Testing Infrastructure (Phase 3)

**Layer 1: Database Validation** (no server required)
```bash
# Verify database identity without starting server
mix hawkeye.smoke --database-only
```

**Layer 2: Router Invariants** (9 comprehensive test categories)
```bash
# Test route existence, mapping, responses, database isolation, security
mix test apps/prismatic_hawkeye_web/test/prismatic_hawkeye_web/router_invariants_test.exs
```

**Layer 3: Live Server Smoke Tests** (server must be running)
```bash
# Run bash smoke test script (6 smoke tests)
bash scripts/hawkeye/smoke.sh

# Or use mix task wrapper
mix hawkeye.smoke
```

### Manual Verification

1. **Database Connection**:
   ```bash
   PGPASSWORD=postgres psql -h localhost -U postgres -d hawkeye_dev -c "SELECT 'Connected to hawkeye_dev' as status;"
   ```

2. **Route Accessibility**:
   ```bash
   curl -s -o /dev/null -w "%{http_code}" http://localhost:4001/hawkeye
   # Should return: 200
   ```

3. **Authentication Flow**:
   ```bash
   # Test login form loads
   curl -s http://localhost:4001/hawkeye/login | grep -q "email" && echo "✅ Login form" || echo "❌ Login issue"
   ```

### Test Accounts

| Email | Password | Status | Purpose |
|-------|----------|--------|---------|
| kunda@kunda.aaa | Test123! | Confirmed | Primary test account |

## 📁 Key File Locations

### Hard Isolation Architecture (Phase 1-2)
- **Hawkeye Domain App**: `apps/prismatic_hawkeye/`
  - Repo: `apps/prismatic_hawkeye/lib/prismatic_hawkeye/repo.ex`
  - Application: `apps/prismatic_hawkeye/lib/prismatic_hawkeye/application.ex`
  - Mix config: `apps/prismatic_hawkeye/mix.exs`
- **Hawkeye Web App**: `apps/prismatic_hawkeye_web/`
  - Endpoint: `apps/prismatic_hawkeye_web/lib/prismatic_hawkeye_web/endpoint.ex`
  - Router: `apps/prismatic_hawkeye_web/lib/prismatic_hawkeye_web/router.ex`
  - Application: `apps/prismatic_hawkeye_web/lib/prismatic_hawkeye_web/application.ex`
  - DB Sanity Guard: lines 24-52 in application.ex

### Configuration Files
- **Dev Config**: `config/dev.exs`
  - Hawkeye Repo config: ~line 563
- **Test Config**: `config/test.exs`
  - Hawkeye Repo config: ~line 187
- **Runtime Config**: `config/runtime.exs`
  - Hawkeye Repo config: ~line 297

### Testing Infrastructure (Phase 3)
- **Router Invariants**: `apps/prismatic_hawkeye_web/test/prismatic_hawkeye_web/router_invariants_test.exs`
- **Smoke Script**: `scripts/hawkeye/smoke.sh` (315 lines, 6 smoke tests)
- **Mix Task**: `apps/prismatic/lib/mix/tasks/hawkeye.smoke.ex` (276 lines)

## 🚨 Common Mistakes to Avoid

1. **DON'T use default `mix phx.server`**
   - Missing required environment variables
   - Will use wrong database (`prismatic_web_dev`)

2. **DON'T start without DATABASE_URL**
   - Guardrail will crash server immediately
   - Must be explicit about database choice

3. **DON'T use PORT=4000**
   - Conflicts with full Prismatic mode
   - HAWKEYE uses PORT=4001

4. **DON'T skip PRISMATIC_MODE=hawkeye**
   - Server will start in full mode
   - Wrong services will load
   - Database guardrail won't activate

5. **DON'T modify config/dev.exs**
   - Use DATABASE_URL override instead
   - Preserves default for full Prismatic mode

## ✅ Success Indicators

When everything is working correctly, you should see:

1. **Server Logs**:
   ```
   🦅 ARCHER SUPREME HAWKEYE MODE: Starting lightweight Visitor Intelligence runtime
   HAWKEYE DATABASE CHECK: Current database = "hawkeye_dev"
   HAWKEYE DATABASE CHECK: ✅ Using correct database (hawkeye_dev)
   Access PrismaticWeb.Endpoint at http://localhost:4001
   ```

2. **Routes Working**:
   - All routes return expected status codes
   - No 404 errors on critical paths
   - Authentication forms load properly

3. **Database Connectivity**:
   - Can query users table
   - Test account exists and is confirmed
   - Authentication flow works end-to-end

4. **Mailer Integration**:
   - Dev mailbox accessible
   - Email sending doesn't crash

---

**Maintained by**: HAWKEYE Development Team
**Contact**: See project documentation for support
**Version History**:
- 1.0.0 (2025-12-28): Initial version with database guardrails and route invariants

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
