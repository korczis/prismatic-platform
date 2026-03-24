# 🚨 Emergency Production Deployment Checklist

## Critical Fixes Applied

### ✅ 1. DashboardCache ETS Crash (CRITICAL - System Restart Every Minute)
- **File**: `apps/prismatic/lib/prismatic/adapters/dashboard_cache.ex`
- **Issue**: Invalid ETS match specification causing `ArgumentError`
- **Fix**: Corrected match specification format from `{{"$1", "$2", "$3"}` to `{{:"$1", :"$2", :"$3"}`
- **Impact**: Prevents dashboard service crashes every 60 seconds

### ✅ 2. Payment System Startup Validation (CRITICAL - Prevents App Start)
- **File**: `apps/sparkline/lib/sparkline/billing/startup_validator.ex`
- **Issue**: Missing billing environment variables failing production startup
- **Fix**: Added production mode detection and graceful fallback for dev/test
- **Environment Variables Required for Production**:
  ```bash
  DODO_API_KEY=<your_api_key>
  DODO_WEBHOOK_SECRET=<webhook_secret>
  DODO_ENVIRONMENT=production
  DODO_STARTER_PRODUCT_ID=<product_id>
  DODO_PRO_PRODUCT_ID=<product_id>
  ```

### ✅ 3. Meilisearch Connection Resilience (HIGH - Search Functionality)
- **File**: `apps/prismatic_storage_meilisearch/lib/prismatic_storage_meilisearch.ex`
- **Issue**: Connection refused errors with no retry/fallback
- **Fix**: Added retry logic, exponential backoff, and better error handling
- **Environment Variables**:
  ```bash
  MEILISEARCH_HOST=http://meilisearch:7700  # Internal service name
  MEILISEARCH_API_KEY=<master_key>          # Optional but recommended
  ```

### ✅ 4. AIAD System Loading (HIGH - AI Functionality)
- **Files**:
  - `apps/prismatic/lib/prismatic/mcp/claude/agents.ex`
  - `apps/prismatic/lib/prismatic/mcp/claude/commands.ex`
- **Issue**: GitTrees failure preventing agent/command loading
- **Fix**: Added filesystem fallback when GitTrees fails
- **Result**: Should now load 1,087+ agents and 225+ commands

## 🚀 Deployment Steps

### 1. Pre-Deployment Verification
```bash
# Run emergency fixes test
cd /app
mix test test/emergency_production_fixes_test.exs

# Check ETS match specification syntax
mix test --grep "DashboardCache"

# Verify Meilisearch connection handling
mix test --grep "Meilisearch"
```

### 2. Environment Variables Setup

**Critical Production Variables**:
```bash
# Billing System (Required for Sparkline)
DODO_API_KEY=<your_production_api_key>
DODO_WEBHOOK_SECRET=<webhook_secret>
DODO_ENVIRONMENT=production
DODO_STARTER_PRODUCT_ID=<starter_product_id>
DODO_PRO_PRODUCT_ID=<pro_product_id>

# Meilisearch (Required for Search)
MEILISEARCH_HOST=http://meilisearch:7700
MEILISEARCH_API_KEY=<master_key>

# Optional: Enable debug logging for first deployment
LOG_LEVEL=info
```

### 3. Service Dependencies

**Ensure these services are running**:
- PostgreSQL database
- Meilisearch search engine
- Redis cache (optional but recommended)

### 4. Deployment Command
```bash
# Build and deploy
fly deploy --ha=false

# Monitor logs during deployment
fly logs -a prismatic-reality
```

### 5. Post-Deployment Verification

**Check application startup**:
```bash
# 1. Monitor startup logs
fly logs -a prismatic-reality --tail

# Expected log messages:
# ✓ "Payment system validation PASSED" (if billing vars set)
# ✓ "Loaded X agents in Yms"
# ✓ "Loaded X commands in Yms"
# ✓ "Dashboard cache initialized"

# 2. Health check
curl https://prismatic-reality.com/health

# 3. Test critical endpoints
curl https://prismatic-reality.com/api/v1/health
curl https://prismatic-reality.com/api/mcp/health
```

## 🔍 Monitoring & Alerts

### Key Metrics to Watch
1. **ETS Errors**: Should drop to zero after DashboardCache fix
2. **Connection Refused Errors**: Should be handled gracefully with retries
3. **Agent/Command Loading**: Should show "Loaded X agents/commands" in startup logs
4. **Payment System**: Should show "validation PASSED" or graceful skip in dev/test

### Error Patterns to Alert On
```bash
# These should NO LONGER occur:
"ArgumentError: not a valid match specification"
"Payment system validation FAILED"
"Loading 0 agents, 0 commands, 0 policies"

# These are now handled gracefully:
"Connection refused" - should show retry attempts
"GitTrees failed to load" - should show fallback to filesystem
```

## 📋 Rollback Plan

If deployment fails:

### 1. Immediate Rollback
```bash
# Rollback to previous version
fly releases --app prismatic-reality
fly releases rollback <previous_version> --app prismatic-reality
```

### 2. Debug Steps
```bash
# Check specific error patterns
fly logs -a prismatic-reality --grep "ERROR\|CRITICAL\|ArgumentError"

# Check service connectivity
fly ssh console -a prismatic-reality
# Inside container:
curl -I http://meilisearch:7700/health
telnet meilisearch 7700
```

### 3. Emergency Fixes
If only specific services fail:

**Disable DashboardCache** (temporary):
```bash
# Set environment variable
fly secrets set DISABLE_DASHBOARD_CACHE=true -a prismatic-reality
```

**Disable Billing Validation** (temporary):
```bash
# Set environment variable
fly secrets set SKIP_BILLING_VALIDATION=true -a prismatic-reality
```

## 🎯 Success Criteria

✅ **Application starts successfully without crashes**
✅ **Dashboard cache operates without ETS errors**
✅ **Payment system validation passes or skips gracefully**
✅ **Meilisearch connections handled with retries**
✅ **AIAD system loads agents and commands (1,087+ agents, 225+ commands)**
✅ **No ArgumentError crashes in logs**
✅ **No startup validation failures**
✅ **All critical API endpoints respond**

## 📞 Emergency Contacts

- **Platform Owner**: Tomáš Korcak (korczis@gmail.com)
- **Deployment**: Check GitHub/GitLab issues for status
- **Documentation**: See `/Users/korczis/dev/prismatic-platform/CLAUDE.md`

---

**Deployment Date**: March 9, 2026
**Fix Version**: Emergency Production Hotfix v1.0
**Estimated Impact**: Resolves 4/5 critical production issues
**Recovery Time**: < 5 minutes after successful deployment