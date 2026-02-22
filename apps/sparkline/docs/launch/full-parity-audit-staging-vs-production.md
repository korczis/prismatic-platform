# Full Parity Audit: Staging vs Production
**Date**: 2026-01-21
**Auditor**: Strategic Command
**Mission**: Complete staging-production parity verification

## Executive Summary

### GO/NO-GO Decision: **NO-GO** ⛔

**Critical Issues Found**:
1. ❌ **PHX_HOST Misconfiguration in Staging** - Set to `api.viral.expert` instead of `sparkline-staging.fly.dev`
2. ⚠️ **Resource Disparities** - Different VM specs (1GB/1CPU vs 2GB/2CPU)
3. ⚠️ **Rate Limiting Differences** - 50/hour staging vs 100/hour production
4. ⚠️ **Cost Limits Variance** - $50 daily staging vs $100 daily production
5. ❌ **Missing Production Secrets in Staging** - No Dodo payment credentials

---

## A. CODE/DEPLOYMENT PARITY

### Deployment Status
| Dimension | Staging | Production | Parity |
|-----------|---------|------------|--------|
| **App Name** | sparkline-staging | sparkline | ✅ Expected |
| **Hostname** | sparkline-staging.fly.dev | sparkline.fly.dev | ✅ Expected |
| **Region** | sjc | sjc | ✅ MATCH |
| **Machine State** | started | started | ✅ MATCH |
| **Health Checks** | 1/1 passing | 1/1 passing | ✅ MATCH |
| **Latest Version** | v114 | v153 | ⚠️ DRIFT |
| **Last Deploy** | 18h59m ago | 1h34m ago | ⚠️ DRIFT |

**Evidence**:
- `fly status --app sparkline-staging` (Lines 1-10)
- `fly status --app sparkline` (Lines 1-10)
- `fly releases --app sparkline-staging` (v114 deployed 18h59m ago)
- `fly releases --app sparkline` (v153 deployed 1h34m ago)

**Assessment**: Code deployment shows significant version drift. Production has 39 more deployments than staging.

---

## B. ENVIRONMENT VARIABLE PARITY

### Critical Configuration Differences

#### 1. PHX_HOST Configuration ❌
| Variable | Staging (fly.staging.toml) | Production (fly.toml) | Impact |
|----------|----------------------------|----------------------|--------|
| **PHX_HOST** | api.viral.expert (Line 39) | sparkline.fly.dev (Line 28) | **CRITICAL**: Wrong host in staging config |

**Evidence**: `/fly.staging.toml` Line 39 vs `/fly.toml` Line 28

#### 2. Resource Limits ⚠️
| Variable | Staging | Production | Impact |
|----------|---------|------------|--------|
| **MEMORY_LIMIT_MB** | 1536 (Line 34) | 2048 (Line 25) | Performance difference |
| **VM Memory** | 1gb (Line 89) | 2gb (Line 67) | Resource constraint |
| **VM CPUs** | 1 (Line 91) | 2 (Line 69) | Processing power |
| **Connection Hard Limit** | 500 (Line 78) | 1000 (Line 56) | Capacity difference |
| **Connection Soft Limit** | 400 (Line 79) | 1000 (Line 57) | Capacity difference |

**Evidence**: `/fly.staging.toml` Lines 34,89,91,78-79 vs `/fly.toml` Lines 25,67,69,56-57

#### 3. Vision Processing Limits
| Variable | Staging | Production | Impact |
|----------|---------|------------|--------|
| **VISION_DAILY_COST_LIMIT** | $50.00 (Line 46) | $100.00 (Line 35) | Operational limit |
| **VISION_MAX_COST** | $0.30 (Line 49) | $0.50 (Line 38) | Per-analysis limit |
| **VISION_RATE_LIMIT** | 50/hour (Line 51) | 100/hour (Line 40) | Throughput limit |

**Evidence**: `/fly.staging.toml` Lines 46,49,51 vs `/fly.toml` Lines 35,38,40

#### 4. Staging-Specific Variables
| Variable | Staging | Production | Purpose |
|----------|---------|------------|---------|
| **ENVIRONMENT** | staging (Line 54) | Not set | Environment indicator |
| **STAGING_ENV** | true (Line 55) | Not set | Staging flag |
| **STAGING_TEST_AUTH** | true (Line 59) | Not set | Test auth mode |
| **STAGING_TEST_API_KEY** | ***REMOVED*** (Line 60) | Not set | Test API key |
| **SWAGGER_TEST_MODE** | true (Line 61) | Not set | Swagger test |
| **SWAGGER_TEST_API_KEY** | sk_test_staging_swagger (Line 62) | Not set | Swagger key |

**Evidence**: `/fly.staging.toml` Lines 54-62

---

## C. DATABASE PARITY

### Database Configuration
| Aspect | Staging | Production | Parity |
|--------|---------|------------|--------|
| **Database Type** | PostgreSQL (Fly internal) | PostgreSQL (MPG) | ✅ Same engine |
| **SSL Configuration** | ssl: false (Line 221) | ssl: true (Lines 224-229) | ⚠️ Security difference |
| **Connection String** | Internal .flycast | External MPG | ✅ Expected |
| **Migrations** | Same migration files | Same migration files | ✅ MATCH |

**Evidence**: `/config/runtime.exs` Lines 218-243

### Migration Status
All migrations present in both environments:
- Latest: `20260119000001_add_business_dashboard_indexes.exs`
- Total migrations: 16 files
- **Evidence**: `/priv/repo/migrations/` directory listing

---

## D. SECRETS PARITY

### Secret Comparison
| Secret | Staging | Production | Status |
|--------|---------|------------|--------|
| **DATABASE_URL** | ✅ Present | ✅ Present | ✅ MATCH |
| **SECRET_KEY_BASE** | ✅ Present | ✅ Present | ✅ MATCH |
| **ANTHROPIC_API_KEY** | ✅ Present | ✅ Present | ✅ MATCH |
| **MAILGUN_API_KEY** | ✅ Present | ✅ Present | ✅ MATCH |
| **MAILGUN_DOMAIN** | ✅ Present | ✅ Present | ✅ MATCH |
| **GUARDIAN_SECRET_KEY** | ✅ Present | ✅ Present | ✅ MATCH |
| **SWAGGER_UI_USER/PASS** | ✅ Present | ✅ Present | ✅ MATCH |
| **BILLING_PROVIDER** | ✅ Present | ✅ Present | ✅ MATCH |
| **DODO_API_KEY** | ❌ Missing | ✅ Present | ❌ MISSING |
| **DODO_WEBHOOK_SECRET** | ❌ Missing | ✅ Present | ❌ MISSING |
| **DODO_PRODUCT_IDS** | ❌ Missing | ✅ Present | ❌ MISSING |

**Evidence**:
- `fly secrets list --app sparkline-staging`
- `fly secrets list --app sparkline`

### Staging-Only Secrets
- **ENVIRONMENT**: staging
- **PHX_HOST**: api.viral.expert (INCORRECT)
- **STAGING_EMAIL_ALLOWLIST**: Present
- **STAGING_EMAIL_ENABLED**: true
- **STAGING_EMAIL_ALLOWLIST_DOMAINS**: Present

---

## E. API ENDPOINT PARITY

### Health Check Endpoints
| Endpoint | Staging Response | Production Response | Parity |
|----------|------------------|-------------------|--------|
| **/webhooks/health** | 200 OK "healthy" | 200 OK "healthy" | ✅ MATCH |
| **Response Time** | 326ms | 483ms | ✅ Acceptable |

**Evidence**: curl tests to both endpoints (timestamps verified)

### API Endpoints
| Endpoint | Staging | Production | Parity |
|----------|---------|------------|--------|
| **/api/v1** | 404 Not Found | 404 Not Found | ✅ MATCH |
| **/swaggerui** | 404 Not Found | 404 Not Found | ✅ MATCH |
| **CORS Headers** | Present | Present | ✅ MATCH |
| **X-Release-SHA** | 0.1.0 | 0.1.0 | ✅ MATCH |

**Evidence**: HTTP response headers captured via curl

---

## F. EMAIL CONFIGURATION PARITY

### Email Provider Setup
| Aspect | Staging | Production | Status |
|--------|---------|------------|--------|
| **Provider** | Mailgun | Mailgun | ✅ MATCH |
| **Domain** | viral.expert | viral.expert | ✅ MATCH |
| **Base URL** | api.eu.mailgun.net | api.eu.mailgun.net | ✅ MATCH |
| **Wrapper** | StagingWrapper (Line 184) | None | ⚠️ Safety control |
| **Allowlist** | Enabled | Not applicable | ⚠️ Expected |

**Evidence**: `/config/runtime.exs` Lines 171-194, 324-328

---

## G. FEATURE FLAGS PARITY

All feature flags match between environments:
| Flag | Staging | Production | Status |
|------|---------|------------|--------|
| **FF_ANTHROPIC_ENABLED** | true | true | ✅ MATCH |
| **FF_ANTHROPIC_ROLLOUT** | 100 | 100 | ✅ MATCH |
| **FF_PREFLIGHT_ENABLED** | true | true | ✅ MATCH |
| **FF_PREFLIGHT_ROLLOUT** | 100 | 100 | ✅ MATCH |
| **FF_VISION_ENABLED** | true | true | ✅ MATCH |
| **FF_VISION_ROLLOUT** | 100 | 100 | ✅ MATCH |

**Evidence**: `/fly.staging.toml` Lines 25-31 vs `/fly.toml` Lines 19-24

---

## CRITICAL FINDINGS

### 1. PHX_HOST Misconfiguration (BLOCKING) ❌
**Issue**: Staging `fly.staging.toml` has PHX_HOST set to `api.viral.expert` instead of `sparkline-staging.fly.dev`
**Impact**: URLs generated by the application will be incorrect
**Fix Required**: Update Line 39 in `fly.staging.toml`

### 2. Missing Payment Provider Credentials ❌
**Issue**: Staging lacks Dodo payment API keys and webhook secrets
**Impact**: Payment flows cannot be tested in staging
**Fix Required**: Add DODO_API_KEY, DODO_WEBHOOK_SECRET with test credentials

### 3. Resource Disparity ⚠️
**Issue**: Staging has 50% less memory and CPU than production
**Impact**: Performance characteristics differ; load testing unreliable
**Consideration**: May be acceptable for cost optimization

### 4. Rate Limiting Differences ⚠️
**Issue**: Staging has 50% lower rate limits for vision processing
**Impact**: Cannot test production-level throughput
**Consideration**: May be acceptable for cost control

---

## RECOMMENDATIONS FOR GO STATUS

### Required Actions Before GO:
1. **IMMEDIATE**: Fix PHX_HOST in staging to `sparkline-staging.fly.dev`
2. **IMMEDIATE**: Add test Dodo payment credentials to staging secrets
3. **VERIFY**: Confirm staging email wrapper is functioning correctly
4. **DEPLOY**: Sync staging to latest production code (39 version gap)

### Optional Improvements:
1. Consider increasing staging resources to 75% of production
2. Document intentional differences in operations playbook
3. Set up automated parity monitoring

---

## AUDIT VERIFICATION COMMANDS

```bash
# Verify PHX_HOST fix
fly secrets set PHX_HOST=sparkline-staging.fly.dev --app sparkline-staging

# Add missing payment secrets (test credentials)
fly secrets set DODO_API_KEY=test_key_staging --app sparkline-staging
fly secrets set DODO_WEBHOOK_SECRET=test_secret_staging --app sparkline-staging

# Verify deployment sync
fly deploy --app sparkline-staging --config fly.staging.toml

# Test API after fixes
curl -s https://sparkline-staging.fly.dev/webhooks/health | jq .
```

---

**Audit Complete**: 2026-01-21 16:45:00 UTC
**Next Review Required After**: Fixes implemented
**Estimated Time to GO**: 2-4 hours after fixes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
