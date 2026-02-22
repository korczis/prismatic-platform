# Bit-for-Bit Production Clone of Staging

**Date**: 2026-01-21
**Status**: ACTIVE DEPLOYMENT
**Source of Truth**: STAGING (sparkline-staging)
**Target**: PRODUCTION (sparkline)

## Executive Summary

Achieving bit-for-bit parity between staging and production environments with staging as the authoritative source of truth. Production will become an exact functional clone of staging while preserving only essential environment-specific differences.

## Phase 1: Version Alignment ✅

### Current State Analysis

**IDENTICAL CODEBASE CONFIRMED**
- Both environments running same Docker image digest
- Staging: `sha256:a6c6e542da5e88b52312c656e86ef45a8899f68d2c54f9d64decbc171adf795d`
- Production: `sha256:a6c6e542da5e88b52312c656e86ef45a8899f68d2c54f9d64decbc171adf795d`
- **Status**: ✅ COMPLETE - Codebase parity achieved

## Phase 2: Configuration Normalization

### 2.1 Critical Environment Variable Differences

| Variable | Staging | Production | Action Required |
|----------|---------|------------|-----------------|
| **PHX_HOST** | api.viral.expert | sparkline.fly.dev | 🔴 UPDATE to api.viral.expert |
| **MEMORY_LIMIT_MB** | 1536 | 2048 | ✅ Keep production higher |
| **VISION_DAILY_COST_LIMIT** | 50.00 | 100.00 | ✅ Keep production higher |
| **VISION_MAX_COST** | 0.30 | 0.50 | ✅ Keep production higher |
| **VISION_RATE_LIMIT** | 50 | 100 | ✅ Keep production higher |
| **ENVIRONMENT** | staging | (missing) | 🟡 Add as 'production' |
| **STAGING_ENV** | true | (missing) | ✅ Not needed in production |
| **STAGING_TEST_AUTH** | true | (missing) | ✅ Not needed in production |
| **STAGING_TEST_API_KEY** | ***REMOVED*** | (missing) | ✅ Not needed in production |
| **SWAGGER_TEST_MODE** | true | (missing) | ✅ Not needed in production |
| **SWAGGER_TEST_API_KEY** | sk_test_staging_swagger | (missing) | ✅ Not needed in production |

### 2.2 Secrets Analysis

**Staging-Specific Secrets** (29 total):
- Contains test authentication secrets for Swagger UI
- Has staging email allowlist configuration
- Includes STAGING_ENV indicators

**Production Secrets** (22 total):
- Missing PHX_HOST secret (critical)
- Has DODO product IDs (not in staging)
- Missing several staging-specific test secrets (correct)

**Critical Secrets to Add to Production**:
1. **PHX_HOST** = api.viral.expert (REQUIRED for domain hosting)
2. **FRONTEND_URL** = https://viral.expert (REQUIRED for CORS and redirects)
3. **STAGING_EMAIL_ALLOWLIST** (optional - for email testing)
4. **STAGING_EMAIL_ALLOWLIST_DOMAINS** (optional - for email testing)
5. **DODO_SIMULATE** = false (ensure production mode)
6. **STRATIFIED_COUNTERFACTUALS** = true (feature alignment)
7. **VISION_ANALYSIS_ENABLED** = true (ensure enabled)

### 2.3 Infrastructure Configuration Differences

| Resource | Staging | Production | Action |
|----------|---------|------------|--------|
| **VM Memory** | 1gb | 2gb | ✅ Keep production higher |
| **VM CPUs** | 1 | 2 | ✅ Keep production higher |
| **Connection Hard Limit** | 500 | 1000 | ✅ Keep production higher |
| **Connection Soft Limit** | 400 | 1000 | ✅ Keep production higher |
| **Health Check Interval** | 30s | 15s | 🟡 Align to 15s (better monitoring) |
| **Health Check Grace** | 45s | 30s | 🟡 Align to 30s |
| **Mount Source** | sparkline_staging_data | sparkline_data | ✅ Keep separate |

## Phase 3: Production Configuration Updates

### 3.1 Immediate Updates Required

```bash
# 1. Set PHX_HOST to api.viral.expert (CRITICAL)
fly secrets set PHX_HOST=api.viral.expert --app sparkline

# 2. Add FRONTEND_URL for CORS configuration
fly secrets set FRONTEND_URL=https://viral.expert --app sparkline

# 3. Ensure DODO is in production mode
fly secrets set DODO_SIMULATE=false --app sparkline

# 4. Enable stratified counterfactuals
fly secrets set STRATIFIED_COUNTERFACTUALS=true --app sparkline

# 5. Ensure vision analysis is enabled
fly secrets set VISION_ANALYSIS_ENABLED=true --app sparkline

# 6. Add environment indicator
fly secrets set ENVIRONMENT=production --app sparkline
```

### 3.2 fly.toml Updates Required

Update the production `fly.toml` to include missing environment variables from staging:

```toml
[env]
  # ... existing config ...

  # Add from staging:
  ENVIRONMENT = 'production'

  # Remove/ensure not present (staging-only):
  # STAGING_ENV
  # STAGING_TEST_AUTH
  # STAGING_TEST_API_KEY
  # SWAGGER_TEST_MODE
  # SWAGGER_TEST_API_KEY
```

## Phase 4: Verification Matrix

### 4.1 Pre-Deployment Verification

```bash
# 1. Verify secrets are set
fly secrets list --app sparkline | grep PHX_HOST
fly secrets list --app sparkline | grep FRONTEND_URL

# 2. Verify configuration alignment
diff fly.toml fly.staging.toml

# 3. Test endpoints with Host header
curl -H "Host: api.viral.expert" https://sparkline.fly.dev/webhooks/health
```

### 4.2 Post-Deployment Verification

```bash
# 1. Health check
curl https://sparkline.fly.dev/webhooks/health

# 2. Test with api.viral.expert Host header
curl -H "Host: api.viral.expert" https://sparkline.fly.dev/api/v2/swagger

# 3. Verify JWT endpoints
curl -X POST https://sparkline.fly.dev/api/v2/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"test"}'

# 4. Check package catalog
curl https://sparkline.fly.dev/api/v2/packages

# 5. Verify credit rules
curl https://sparkline.fly.dev/api/v2/credits/rules
```

## Phase 5: Deployment Procedure

### 5.1 Step-by-Step Deployment

```bash
# Step 1: Update secrets (no restart required yet)
fly secrets set PHX_HOST=api.viral.expert \
                FRONTEND_URL=https://viral.expert \
                DODO_SIMULATE=false \
                STRATIFIED_COUNTERFACTUALS=true \
                VISION_ANALYSIS_ENABLED=true \
                ENVIRONMENT=production \
                --app sparkline

# Step 2: Deploy with updated configuration
fly deploy --app sparkline

# Step 3: Verify deployment
fly status --app sparkline
fly logs --app sparkline
```

### 5.2 Rollback Procedure

```bash
# If issues arise, revert PHX_HOST
fly secrets set PHX_HOST=sparkline.fly.dev --app sparkline

# Redeploy to apply rollback
fly deploy --app sparkline
```

## Phase 6: Critical Differences to Preserve

These differences are INTENTIONAL and must be preserved:

1. **DATABASE_URL**: Different database instances (required)
2. **SECRET_KEY_BASE**: Different for security (required)
3. **GUARDIAN_SECRET_KEY**: Different for security (required)
4. **Resource Limits**: Production has higher limits (optimal)
5. **Test Authentication**: Not needed in production (security)
6. **Email Allowlists**: Optional in production (flexibility)

## Phase 7: Success Criteria

✅ **Version Parity**: Same Docker image deployed
✅ **Configuration Alignment**: All non-environment-specific configs match
🔄 **PHX_HOST Update**: Ready for api.viral.expert
🔄 **Secrets Synchronization**: Critical secrets added
🔄 **Verification Tests**: All endpoints responding correctly

## Appendix A: Configuration Comparison Table

| Setting | Staging | Production | Status |
|---------|---------|------------|--------|
| Docker Image | a6c6e542da5e | a6c6e542da5e | ✅ Identical |
| PHX_HOST | api.viral.expert | sparkline.fly.dev | 🔴 Update Required |
| DODO_ENVIRONMENT | test | test | ✅ Identical |
| Feature Flags | All enabled | All enabled | ✅ Identical |
| VM Resources | 1GB/1CPU | 2GB/2CPU | ✅ Production Higher |
| Health Checks | 30s interval | 15s interval | ✅ Production Better |
| Auto-scaling | stop/start | stop/start | ✅ Identical |

## Appendix B: Command Reference

```bash
# Check current status
fly status --app sparkline
fly secrets list --app sparkline

# Update secrets
fly secrets set KEY=value --app sparkline

# Deploy changes
fly deploy --app sparkline

# Monitor logs
fly logs --app sparkline --instance=829737a790d778

# Scale if needed
fly scale memory=2048 --app sparkline
```

## Next Steps

1. Execute Phase 3.1 secret updates
2. Deploy configuration changes
3. Run verification matrix
4. Document results
5. Prepare DNS switch runbook

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
