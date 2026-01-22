# Sparkline Open Questions and Known Issues

## Overview

This document captures unresolved questions, known issues, potential risks, and areas requiring further investigation or decision-making for the Sparkline platform as of January 21, 2025.

## Critical Open Questions

### 1. Counterfactual Analysis Contract

**Issue**: Multiple fixes applied to counterfactual analysis but canonical JSON contract may have edge cases.

**Location**:
- `lib/sparkline/analysis/response_formatter.ex`
- `lib/sparkline/core/counterfactual_engine.ex`
- `test/sparkline_web/api/counterfactuals_integration_test.exs`

**Questions**:
- Is the `is_viral` field correctly calculated in all scenarios?
- Should `confidence_score` be nullable or required?
- Are timing fields (`timing_ms`, `processing_time`) consistently formatted?

**Risk**: Contract violations could break API consumers.

**Next Steps**:
- Run comprehensive integration tests
- Monitor production for contract violations
- Add contract versioning support

### 2. JWT vs API Key Authentication Strategy

**Issue**: System supports both JWT and API key authentication with unclear precedence.

**Location**:
- Router lines 127-135 (JWT pipelines)
- Router lines 112-120 (API auth pipelines)

**Questions**:
- Which authentication method should be primary?
- Should API keys be deprecated in favor of JWT?
- How to handle migration for existing API key users?

**Risk**: Authentication confusion, security vulnerabilities.

**Recommendation**: Standardize on JWT for user-facing, API keys for service-to-service.

### 3. Credit Expiration Policy

**Issue**: Credits expire after 365 days but policy not clearly communicated.

**Location**: `lib/sparkline/billing/credit_expiration_job.ex`

**Questions**:
- Should users be notified before credits expire?
- Should expired credits be refundable?
- How to handle partial expiration?

**Risk**: Customer dissatisfaction, potential legal issues.

### 4. Staging Environment Test Data

**Issue**: Staging test endpoints could expose sensitive patterns.

**Location**:
- `lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex`
- Router lines 313, 469-473

**Questions**:
- Are staging endpoints properly secured?
- Could test token generation be abused?
- Should test endpoints auto-disable after time period?

**Risk**: Security vulnerability if staging endpoints accessible in production.

## Known Technical Issues

### 1. Development-Only Routes in Production Code

**Issue**: Test routes present but commented "REMOVE IN PRODUCTION"

**Location**: Router lines 204-207

```elixir
# TODO: Remove these routes before deploying to production
get "/test", TestAppController, :index
post "/test/analyze", TestAppController, :analyze
```

**Severity**: High
**Impact**: Potential security exposure
**Solution**: Add compile-time guards or environment checks

### 2. Webhook Signature Verification

**Issue**: Webhook controller has signature verification but implementation unclear.

**Location**:
- `lib/sparkline_web/controllers/webhook_controller.ex`
- `lib/sparkline_web/plugs/capture_raw_body.ex`

**Questions**:
- Is signature verification enforced for all webhooks?
- What happens if signature verification fails?
- Are replay attacks prevented?

**Risk**: Webhook exploitation, duplicate processing.

### 3. Rate Limiting Inconsistencies

**Issue**: Different rate limit strategies for different auth types.

**Location**: `lib/sparkline_web/plugs/rate_limiter_plug.ex`

**Current Limits**:
- API Keys: 1000/hour
- JWT: 100/minute
- Anonymous: 20/minute

**Questions**:
- Are these limits appropriate?
- Should limits be configurable per workspace?
- How to handle rate limit bypass for internal services?

### 4. CORS Configuration

**Issue**: CORS handling split between endpoint and auth plugs.

**Location**:
- `lib/sparkline_web/endpoint.ex` (line 21)
- `lib/sparkline_web/plugs/jwt_auth_with_cors.ex`

**Questions**:
- Is CORS properly configured for all endpoints?
- Are preflight requests handled correctly?
- Should CORS be more restrictive?

## Data Model Concerns

### 1. Workspace Isolation

**Issue**: Workspace isolation relies on application logic, not database constraints.

**Questions**:
- Should we add database-level RLS (Row Level Security)?
- How to prevent cross-workspace data leaks?
- Should workspace_id be part of all primary keys?

**Risk**: Data leakage between workspaces.

### 2. Soft Deletes

**Issue**: No clear soft delete strategy.

**Questions**:
- Should analyses be soft-deleted or hard-deleted?
- How long to retain deleted data?
- GDPR compliance for data deletion?

### 3. Audit Trail

**Issue**: Audit logging exists but incomplete.

**Location**: `lib/sparkline_web/plugs/audit_logger.ex`

**Missing**:
- Data changes audit
- Admin action logging
- Credit transaction audit trail

## Performance Concerns

### 1. Image Processing

**Issue**: Large images could cause memory/timeout issues.

**Questions**:
- What's the maximum image size we should support?
- Should we implement image preprocessing/compression?
- How to handle batch image processing?

**Current Limit**: 10MB (request validator)

### 2. Database Connection Pool

**Issue**: Pool size may be insufficient under load.

**Current Setting**: `POOL_SIZE=10`

**Questions**:
- What's the optimal pool size?
- Should we implement connection pooling per service?
- How to handle connection exhaustion?

### 3. Analysis Queue

**Issue**: No queuing system for analysis requests.

**Questions**:
- Should we implement job queuing (Oban, Broadway)?
- How to handle long-running analyses?
- Priority queue for premium users?

## Security Concerns

### 1. API Key Storage

**Issue**: API keys might be stored in plaintext.

**Questions**:
- Are API keys hashed before storage?
- How to rotate compromised keys?
- Should we implement key versioning?

### 2. JWT Secret Rotation

**Issue**: No clear JWT secret rotation strategy.

**Questions**:
- How to rotate JWT secrets without breaking existing tokens?
- Should we support multiple valid secrets?
- Key rotation schedule?

### 3. Development Bypass

**Issue**: Development bypass code in production build.

**Location**: `lib/sparkline_web/plugs/api_auth.ex` lines 15-29

```elixir
if dev_bypass_enabled?() do
  # Bypass authentication
end
```

**Risk**: Accidental enablement in production.
**Solution**: Remove or add compile-time guards.

## Integration Questions

### 1. Dodo Payment Provider

**Issue**: Dodo integration status unclear.

**Questions**:
- Is Dodo fully configured for production?
- Fallback payment provider?
- How to handle Dodo downtime?

### 2. Email Service

**Issue**: Email configuration incomplete.

**Location**: `lib/sparkline_web/controllers/email_test_controller.ex`

**Questions**:
- Which email provider to use?
- Transactional vs marketing emails?
- Email template management?

### 3. Vision Providers

**Issue**: Multiple vision providers but fallback strategy unclear.

**Config Location**: `config/runtime.exs` lines 28-67

**Questions**:
- When to fallback from Anthropic to OpenAI?
- Cost optimization strategy?
- Provider-specific error handling?

## Deployment Questions

### 1. Database Migrations

**Issue**: No clear migration strategy for production.

**Questions**:
- Zero-downtime migrations?
- Rollback strategy for failed migrations?
- Migration testing in staging?

### 2. Secret Management

**Issue**: Secrets in environment variables.

**Questions**:
- Should we use a secret management service (Vault, AWS Secrets)?
- How to rotate secrets?
- Secret versioning?

### 3. Monitoring and Alerting

**Issue**: Basic monitoring only.

**Current**: Health endpoints only

**Missing**:
- APM (Application Performance Monitoring)
- Error tracking (Sentry, Rollbar)
- Business metrics dashboards
- Alerting rules

## Business Logic Questions

### 1. Credit Pricing

**Issue**: Hard-coded credit prices.

**Location**: Credit packages in controllers

**Questions**:
- Dynamic pricing strategy?
- Regional pricing?
- Promotional pricing?

### 2. Analysis Retention

**Issue**: No clear data retention policy.

**Questions**:
- How long to keep analysis results?
- Storage cost vs user experience?
- Compliance requirements?

### 3. Free Tier Limits

**Issue**: 10 welcome credits might be too generous/restrictive.

**Questions**:
- Optimal free tier credits?
- Rate limiting for free users?
- Upgrade prompts?

## Testing Gaps

### 1. Integration Tests

**Missing Tests**:
- End-to-end billing flow
- Webhook processing
- Credit expiration
- Rate limiting

### 2. Load Testing

**Questions**:
- Target requests per second?
- Concurrent user limits?
- Database connection limits?

### 3. Security Testing

**Missing**:
- Penetration testing
- OWASP compliance check
- SQL injection tests
- XSS vulnerability scan

## Documentation Gaps

### 1. API Documentation

**Missing**:
- WebSocket endpoints (if any)
- Batch processing endpoints
- Admin endpoints
- Internal service endpoints

### 2. Deployment Documentation

**Missing**:
- Production deployment checklist
- Disaster recovery procedures
- Backup restoration process
- Monitoring setup guide

### 3. Business Documentation

**Missing**:
- SLA definitions
- Support procedures
- Escalation paths
- Customer communication templates

## Immediate Action Items

1. **Remove test routes** from production build (lines 204-207)
2. **Secure staging endpoints** with additional checks
3. **Document credit expiration** policy for users
4. **Implement webhook signature** verification tests
5. **Add database-level** workspace isolation
6. **Configure production** monitoring and alerting
7. **Create migration** rollback procedures
8. **Test rate limiting** under load
9. **Audit security** configurations
10. **Complete API** documentation

## Risk Matrix

| Risk | Probability | Impact | Priority |
|------|------------|--------|----------|
| Test routes in production | Medium | High | Critical |
| Workspace data leakage | Low | Critical | High |
| Credit expiration issues | High | Medium | High |
| Webhook exploitation | Low | High | Medium |
| Performance under load | Medium | High | High |
| Authentication confusion | Medium | Medium | Medium |
| Missing monitoring | High | Medium | High |
| Incomplete documentation | High | Low | Low |

## Next Steps

1. **Security Audit**: Immediate review of authentication and authorization
2. **Load Testing**: Establish baseline performance metrics
3. **Documentation Sprint**: Complete missing documentation
4. **Monitoring Setup**: Implement comprehensive monitoring
5. **Code Cleanup**: Remove development-only code
6. **Policy Decisions**: Resolve business logic questions
7. **Integration Testing**: Complete end-to-end test coverage

## Contact for Clarification

For questions about:
- **Technical Architecture**: Check router.ex and controllers
- **Business Logic**: Review billing and credit controllers
- **Security**: Examine auth plugs and middleware
- **Database**: Check migrations and schemas
- **Deployment**: Review fly.toml and runtime.exs