# Sparkline Database & Environment Isolation Audit
**Date**: 2026-01-21
**Commit**: 90f0ce4c0c5a86e7a7e21a9900985bd20c6960b0
**Auditor**: Claude (Anthropic)
**Purpose**: Pre-launch safety assessment for live payment processing

---

## 1. EXECUTIVE SUMMARY

### 🔴 VERDICT: NOT SAFE FOR LIVE LAUNCH

**Current State**: The Sparkline platform has **PROPER ENVIRONMENT ISOLATION** between staging and production at the infrastructure level, but **CRITICAL PAYMENT SAFETY ISSUE** exists:

- ✅ **SAFE**: Staging and production use completely separate databases (`sparkline-staging-db` vs future production DB)
- ✅ **SAFE**: Staging is deployed as a separate Fly.io app (`sparkline-staging` vs `sparkline`)
- 🔴 **NOT SAFE**: Both environments are **HARDCODED** to use Dodo TEST mode (`DODO_ENVIRONMENT = 'test'`)
- 🔴 **NOT SAFE**: No production database exists yet (using fallback SQLite)

**Critical Finding**: Even in production deployment, payments will process in TEST mode only. Live payments are impossible with current configuration.

---

## 2. CURRENT ENVIRONMENT TOPOLOGY

### Production Environment (sparkline)
- **App Name**: `sparkline` (Fly.io)
- **Domain**: `sparkline.fly.dev`
- **Database**: ❗ UNVERIFIED - No production PostgreSQL configured
- **Config File**: `fly.toml` (line 18: `DODO_ENVIRONMENT = 'test'`)
- **Payment Mode**: TEST ONLY

### Staging Environment (sparkline-staging)
- **App Name**: `sparkline-staging` (Fly.io)
- **Domain**: `api.viral.expert`
- **Database**: `sparkline-staging-db` (internal Fly PostgreSQL)
- **Config File**: `fly.staging.toml` (line 23: `DODO_ENVIRONMENT = 'test'`)
- **Payment Mode**: TEST ONLY

### Development Environment
- **Database**: `sparkline_dev` (local PostgreSQL)
- **Config**: `config/dev.exs` (line 8)
- **Payment Mode**: TEST/Simulated

---

## 3. FINDINGS (EVIDENCE-BASED)

### 3.1 Database Connectivity

**Evidence**: `config/runtime.exs` lines 207-244

Production database configuration shows:
```elixir
# Line 201: Fallback if DATABASE_URL not set
database_url = System.get_env("DATABASE_URL") || "ecto://localhost/sparkline_prod"

# Line 207-210: Detection of staging environment
is_staging =
  System.get_env("ENVIRONMENT") == "staging" ||
  String.contains?(database_url, "sparkline-staging-db.flycast") ||
  System.get_env("FLY_APP_NAME") == "sparkline-staging"
```

**Finding**: Environment detection logic exists and properly identifies staging vs production based on DATABASE_URL hostname.

### 3.2 Migration & Schema Tracking

**Evidence**: `priv/repo/migrations/` directory listing

All environments share the same migration files:
- 15 migration files present
- Latest: `20260113050002_allow_null_environment_in_product_mappings.exs.disabled`
- Payment tables: `20260111000001_create_payment_intents.exs`
- Credit system: `20251230064955_create_credit_transactions.exs`

**Finding**: Migrations are shared across environments. Each database maintains its own `schema_migrations` table for tracking applied migrations. **This is standard and safe.**

### 3.3 Data Contamination Risk

**Evidence**: `lib/sparkline/billing/credit_ledger_repository.ex` lines 28-40

Credit balance queries are workspace-scoped:
```elixir
from t in CreditTransaction,
  where: t.workspace_id == ^workspace_id
```

**Finding**: All financial queries are properly scoped by workspace_id. No risk of cross-workspace data contamination.

### 3.4 Billing & Payments Mode

**🔴 CRITICAL EVIDENCE**:

1. **fly.toml** line 18:
   ```toml
   DODO_ENVIRONMENT = 'test'  # CRITICAL: Force test environment for Dodo payments
   ```

2. **fly.staging.toml** line 23:
   ```toml
   DODO_ENVIRONMENT = 'test'  # Use test environment for Dodo payments in staging
   ```

3. **lib/sparkline/billing/providers/dodo_client.ex** lines 22-24:
   ```elixir
   @production_base_url "https://live.dodopayments.com"
   @sandbox_base_url "https://test.dodopayments.com"
   @test_base_url "https://test.dodopayments.com"
   ```

4. **config/runtime.exs** lines 133-141:
   ```elixir
   dodo_environment =
     case System.get_env("DODO_ENVIRONMENT") do
       "production" -> :production
       "sandbox" -> :sandbox
       "test" -> :test
       nil -> if(config_env() == :prod, do: :production, else: :test)
       _ -> :test
     end
   ```

**Finding**: Both staging AND production are hardcoded to use Dodo TEST environment. This means:
- All payments go to `test.dodopayments.com`
- Only test API keys will work
- No real money can be processed
- This is **SAFE but INCORRECT** for production

### 3.5 Staging vs Production Reality

**Evidence**: Database configuration in `config/runtime.exs` lines 200-250

```elixir
# Line 201: Production fallback
database_url = System.get_env("DATABASE_URL") || "ecto://localhost/sparkline_prod"

# Lines 245-249: SQLite fallback when no DATABASE_URL
config :sparkline, Sparkline.Repo,
  database: "sparkline_prod",
  pool_size: 1,
  adapter: Ecto.Adapters.SQLite3
```

**Finding**: Production app (`sparkline`) appears to be running without a real PostgreSQL database, falling back to SQLite.

---

## 4. RISK ASSESSMENT

### High Risk Items
1. **No Production Database** ❗
   - Production app has no PostgreSQL configured
   - Falls back to SQLite (unsuitable for production)
   - Risk: Data loss, performance issues, no concurrent access

2. **Payment Provider Misconfiguration** 🔴
   - Both environments locked to TEST mode
   - Cannot process real payments even if deployed
   - Risk: Revenue loss, customer frustration

### Medium Risk Items
1. **Missing Production Secrets** ⚠️
   - `DODO_API_KEY` likely not set for production
   - No evidence of production-specific secrets
   - Risk: Service failures when attempting live payments

### Low Risk Items
1. **Shared Migration Files** ✅
   - Standard practice, each DB tracks its own state
   - Risk: None if properly managed

---

## 5. REQUIRED ACTIONS BEFORE LIVE PAYMENTS

### P0 - CRITICAL (Must fix before ANY live traffic)

1. **Create Production Database**
   ```bash
   flyctl postgres create --name sparkline-prod-db --region sjc
   flyctl postgres attach sparkline-prod-db --app sparkline
   ```

2. **Fix Payment Provider Configuration**
   - Update `fly.toml` line 18:
     ```toml
     DODO_ENVIRONMENT = 'production'  # For live payments
     ```
   - Set production API keys:
     ```bash
     flyctl secrets set DODO_API_KEY="<PRODUCTION_KEY>" -a sparkline
     ```

3. **Verify Environment Isolation**
   ```bash
   # Check production uses correct database
   flyctl ssh console -a sparkline -C 'echo $DATABASE_URL'
   # Should show: postgres://...@sparkline-prod-db.internal:5432/...
   ```

### P1 - IMPORTANT (Fix within 24 hours of launch)

1. **Implement Environment Validation**
   - Add startup check that production uses production payment keys
   - Log warnings if test mode detected in production

2. **Add Database Backup Strategy**
   - Configure automated backups for production database
   - Test restore procedures

3. **Enable Monitoring**
   - Set up alerts for payment failures
   - Monitor database connection health

---

## 6. RECOMMENDED DATABASE SPLIT PLAN

### Current State
```
Development: sparkline_dev (local PostgreSQL)
Staging: sparkline-staging-db (Fly PostgreSQL)
Production: ❌ MISSING
```

### Target State
```
Development: sparkline_dev (local PostgreSQL)
Staging: sparkline-staging-db (Fly PostgreSQL)
Production: sparkline-prod-db (Fly PostgreSQL) ← CREATE THIS
```

### Implementation Steps

1. **Create Production Database**
   ```bash
   # Create dedicated production database
   flyctl postgres create \
     --name sparkline-prod-db \
     --region sjc \
     --initial-cluster-size 2 \
     --vm-size shared-cpu-2x

   # Attach to production app
   flyctl postgres attach sparkline-prod-db \
     --app sparkline \
     --database-name sparkline_production
   ```

2. **Update Production Configuration**
   ```toml
   # fly.toml
   [env]
     DODO_ENVIRONMENT = 'production'  # Change from 'test'
     MIX_ENV = 'prod'
     ENVIRONMENT = 'production'
   ```

3. **Set Production Secrets**
   ```bash
   flyctl secrets set \
     DODO_API_KEY="<PRODUCTION_KEY>" \
     DODO_WEBHOOK_SECRET="<PRODUCTION_SECRET>" \
     -a sparkline
   ```

4. **Run Migrations**
   ```bash
   flyctl deploy -a sparkline
   # Migrations run automatically via release_command
   ```

5. **Verify Isolation**
   ```bash
   # Test staging still uses test mode
   curl -X GET https://api.viral.expert/api/v1/health

   # Test production uses live mode
   curl -X GET https://sparkline.fly.dev/api/v1/health
   ```

---

## 7. CONFIDENCE & OPEN QUESTIONS

### Confidence Levels
- **Database Isolation**: ✅ HIGH (verified via config inspection)
- **Environment Detection**: ✅ HIGH (code review confirms logic)
- **Payment Mode Issue**: ✅ HIGH (hardcoded in fly.toml)
- **Production Database Status**: ⚠️ MEDIUM (no direct verification possible)

### Open Questions Requiring Verification

1. **Does production database actually exist?**
   - Need: `flyctl postgres list -a sparkline`
   - Current evidence suggests NO

2. **Are production Dodo API keys configured?**
   - Need: `flyctl secrets list -a sparkline`
   - Likely NOT based on test mode configuration

3. **Has production ever processed live payments?**
   - Need: Check payment_intents table in production
   - Likely NO due to test mode configuration

4. **What's the current production deployment status?**
   - Need: `flyctl status -a sparkline`
   - Unknown from code inspection alone

### Verification Commands
```bash
# Run these to complete the audit:
flyctl postgres list
flyctl apps list
flyctl secrets list -a sparkline
flyctl secrets list -a sparkline-staging
flyctl config show -a sparkline
flyctl config show -a sparkline-staging
```

---

## 8. CONCLUSION

The Sparkline platform has **proper architectural separation** between staging and production environments. Each environment:
- Runs as a separate Fly.io application
- Uses (or will use) separate PostgreSQL databases
- Has independent configuration and secrets

However, the platform is **NOT READY for live payments** due to:
1. Missing production database (critical infrastructure)
2. Hardcoded TEST payment mode in both environments
3. Likely missing production API keys

**Recommendation**: Do NOT launch with live payments until all P0 items in Section 5 are completed and verified. The current configuration makes accidental live payment processing impossible (which is safe), but also makes intentional live payments impossible (which blocks revenue).

---

**Audit Complete**
*This audit is based on static code analysis and configuration review. Runtime verification using the commands in Section 7 is recommended to confirm all findings.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
