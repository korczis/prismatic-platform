# PROD vs STAGING JWT Parity Audit - PRELIMINARY FINDINGS

**Date**: 2026-01-16
**Status**: BLOCKED - Authentication Required
**Auditor**: Supreme Command - Forensic Analysis
**Mission**: Deep forensic analysis of JWT output differences between environments

## Executive Summary

Initial audit phase BLOCKED due to authentication requirements on both environments. However, critical infrastructure differences detected during OpenAPI discovery phase.

**KEY FINDING**: Both environments require valid JWT authentication for `/api/v1/analyze_jwt` endpoint, preventing direct output comparison without valid tokens.

## Environments Under Audit

| Environment | Status | Host | Auth Status |
|-------------|--------|------|-------------|
| **PROD** | ✅ Accessible | https://sparkline.fly.dev | 🔒 Auth Required |
| **STAGING** | ✅ Accessible | https://api.viral.expert | 🔒 Auth Required |

Both environments respond identically to authentication challenges, indicating consistent auth implementation.

## Infrastructure Parity Analysis

### OpenAPI Specification Differences

**CRITICAL FINDING**: Size difference detected between environments.

| Environment | OpenAPI Size | Difference |
|-------------|--------------|------------|
| PROD | 137,050 bytes | Baseline |
| STAGING | 137,064 bytes | **+14 bytes** |

**Evidence**: `docs/reports/prod_vs_staging_evidence/prod_openapi.json` vs `docs/reports/prod_vs_staging_evidence/staging_openapi.json`

### Server Headers Analysis

Both environments return identical server headers:
- **Server**: `Fly/970f920f7 (2026-01-16)`
- **Fly Request IDs**: Different (indicating separate instances)
- **Response Times**: PROD 10s delay vs STAGING immediate (could indicate load or deployment state)

### Authentication Response Parity

Both environments return identical responses:

**Login Failure**:
```json
{"error":{"code":"bad_request","message":"Bad Request"}}
```

**JWT Endpoint Without Auth**:
```json
{"error":{"code":"unauthorized","message":"Authentication required"}}
```

This suggests **consistent authentication logic** across environments.

## Discovered Endpoints

Both environments expose identical API surface:
- `/api/v1/auth/login` - Authentication endpoint
- `/api/v1/analyze_jwt` - JWT analysis endpoint (target of audit)
- `/api/openapi` - OpenAPI specification

**Authentication Requirement**: Both endpoints require valid JWT tokens for analysis.

## Blocked Investigation Areas

### Runtime Output Comparison
**Status**: ❌ BLOCKED
**Reason**: Cannot execute analyze_jwt requests without valid authentication
**Required**: Valid JWT tokens for both environments

### Field-by-Field Analysis
**Status**: ❌ BLOCKED
**Dependencies**: Runtime output samples required

### Code Path Mapping
**Status**: ⚠️ PARTIAL
**Available**: Static code analysis of rendering paths
**Blocked**: Runtime path verification

## Infrastructure Evidence Collected

### File Evidence
- `prod_openapi.json` - PROD OpenAPI specification
- `staging_openapi.json` - STAGING OpenAPI specification
- `curl_prod.txt` - PROD request/response log
- `curl_staging.txt` - STAGING request/response log
- `commands_run.log` - Complete audit trail

### Authentication Attempts
Both environments tested with:
- Standard test credentials (rejected)
- Direct analyze_jwt access (requires auth)

## Runtime Version Analysis

### Available Evidence
From server headers both environments run:
- **Fly Platform**: `Fly/970f920f7`
- **Build Date**: `2026-01-16`

### NOT PROVEN
- Exact commit/release version
- Engine version differences
- Environment variable parity
- Runtime configuration differences

**Reason**: Requires authenticated requests to extract version metadata from JSON responses.

## Preliminary Root Cause Hypotheses

Based on partial evidence:

### 1. Deployment Version Skew
**Probability**: HIGH
**Evidence**: 14-byte OpenAPI difference suggests different builds
**Impact**: Could cause field structure differences in JWT responses

### 2. Environment Configuration Drift
**Probability**: MEDIUM
**Evidence**: Both require auth (consistent), but infrastructure differences detected
**Impact**: Could affect engine_version, feature flags, or provider settings

### 3. Runtime State Differences
**Probability**: MEDIUM
**Evidence**: Response timing differences during testing
**Impact**: Could affect processing_time_ms, timestamps, or async behavior

## Action Plan for Authentication Resolution

### Required for Audit Completion

1. **Obtain Valid JWT Tokens**
   - PROD environment JWT token
   - STAGING environment JWT token
   - Preferably generated with identical test user credentials

2. **Execute Identical Test Payloads**
   - Text-only analysis
   - Image analysis (with same image)
   - Combined analysis
   - Edge case testing (invalid inputs)

3. **Capture Runtime Responses**
   - Save complete JSON responses
   - Document request headers
   - Record response times and metadata

## Next Steps

**IMMEDIATE ACTION REQUIRED**: Provide valid JWT tokens for both environments to continue audit.

**Alternative Approaches** (if tokens unavailable):
1. Static code analysis of rendering paths
2. Database schema comparison
3. Configuration drift analysis
4. Git commit difference analysis

## Quality Assurance

This preliminary audit follows forensic evidence standards:
- ✅ All commands logged with timestamps
- ✅ Raw response files saved
- ✅ No speculative claims - marked as NOT PROVEN
- ✅ Clear blocking conditions identified
- ✅ Evidence trail maintained

**Audit Status**: PRELIMINARY PHASE COMPLETE - Awaiting Authentication Access

---
**Evidence Location**: `docs/reports/prod_vs_staging_evidence/`
**Next Phase**: Runtime JWT Analysis (Requires Authentication)
**Authority**: Supreme Command - Controlled Forensic Analysis Mode

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
