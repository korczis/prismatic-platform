# Sparkline API Versioning Policy

**Version**: 1.0.0
**Effective Date**: December 30, 2024
**Status**: ENFORCED

## Executive Summary

This document establishes the versioning policy for the Sparkline API. The policy ensures backward compatibility, predictable evolution, and clear migration paths for API consumers.

## Core Principles

1. **Stability First**: API stability is paramount. Breaking changes are exceptional events.
2. **Explicit Versioning**: All APIs use explicit version numbers in their URLs.
3. **Long-Term Support**: Major versions are supported for a minimum of 24 months.
4. **Clear Communication**: All changes are documented with adequate notice periods.

## Version Support Lifecycle

### Current Versions

| Version | Status | URL Path | Release Date | End of Life |
|---------|--------|----------|--------------|-------------|
| v1.0.0  | FROZEN | `/api/sparkline/v1/` | Dec 30, 2024 | Dec 30, 2026 (minimum) |
| v2.0.0  | PLANNED | `/api/sparkline/v2/` | When needed | TBD |

### Version States

- **FROZEN**: No breaking changes allowed. Only bug fixes and security patches.
- **ACTIVE**: Current version accepting new features (non-breaking only).
- **DEPRECATED**: Version marked for retirement. Migration period active.
- **RETIRED**: No longer supported. Requests may be rejected.

## Change Classification

### Non-Breaking Changes (Allowed in v1)

These changes can be made to a FROZEN version without requiring a version bump:

- **Adding** new optional request fields
- **Adding** new fields to response objects
- **Adding** new endpoints to the API
- **Adding** new optional query parameters
- **Adding** new enum values (when clients handle unknowns gracefully)
- **Performance** improvements that don't change behavior
- **Bug fixes** that restore documented behavior
- **Security patches** that don't change the interface

### Breaking Changes (Require New Version)

These changes MUST trigger a new major version:

- **Removing** any field from request or response
- **Renaming** any field, endpoint, or parameter
- **Changing** field types or formats
- **Changing** validation rules to be more restrictive
- **Changing** error codes or formats
- **Changing** authentication mechanisms
- **Changing** rate limiting policies (more restrictive)
- **Removing** endpoints
- **Changing** HTTP methods for existing endpoints
- **Changing** URL patterns for existing endpoints

## V1 Freeze Guarantees

The Sparkline v1 API (as of version 1.0.0) provides these guarantees:

### Contract Guarantees

```json
{
  "endpoint": "/api/sparkline/v1/analyze",
  "method": "POST",
  "request": {
    "content": "string (required)",
    "context": "object (optional)",
    "options": {
      "confidence_threshold": "number (0.0-1.0)",
      "weak_signal_detection": "boolean",
      "counterfactual_analysis": "boolean",
      "max_analysis_depth": "integer (1-10)"
    }
  },
  "response": {
    "200": {
      "confidence": "number",
      "sentiment": "object",
      "entities": "array",
      "topics": "array",
      "weak_signals": "array",
      "counterfactuals": "array"
    }
  }
}
```

### Maintenance Commitments

- **Support Period**: Minimum 24 months from release (until Dec 30, 2026)
- **Bug Fixes**: Applied within 72 hours for critical issues
- **Security Patches**: Applied within 24 hours for critical vulnerabilities
- **Performance**: Response times maintained at p99 < 500ms
- **Availability**: 99.9% uptime SLA maintained

## Migration Path for Consumers

### Version Migration Strategy

1. **Announcement** (T-6 months): New version announced with draft specification
2. **Beta** (T-3 months): Beta version available for testing
3. **Release** (T-0): New version becomes ACTIVE
4. **Transition** (T+0 to T+12 months): Both versions supported
5. **Deprecation** (T+12 months): Old version marked DEPRECATED
6. **Sunset** (T+24 months): Old version RETIRED

### Migration Support

- **Dual Support Period**: Minimum 12 months of parallel version support
- **Migration Guides**: Comprehensive documentation for version transitions
- **SDK Updates**: Client libraries updated 3 months before deprecation
- **Testing Environment**: Sandbox available for migration testing

## Breaking Change Workflow

### Process for Introducing Breaking Changes

1. **Proposal Phase**
   - RFC document created with justification
   - Impact analysis on existing consumers
   - Alternative solutions evaluated

2. **Review Phase**
   - Engineering review (1 week)
   - Security review if applicable
   - Customer advisory board consultation

3. **Approval Phase**
   - Technical lead approval required
   - Product management sign-off
   - Documentation team review

4. **Implementation Phase**
   - New version branch created
   - Full test suite for new version
   - Migration tooling developed

5. **Release Phase**
   - Beta release (3 months before GA)
   - GA release with full documentation
   - Deprecation notices for old version

### Breaking Change Checklist

```markdown
- [ ] RFC document approved
- [ ] Impact analysis completed
- [ ] New version number assigned
- [ ] Migration guide written
- [ ] SDK updates prepared
- [ ] Test coverage > 95%
- [ ] Performance benchmarks verified
- [ ] Security review passed
- [ ] Documentation updated
- [ ] Customer communications sent
```

## Deprecation Timeline

### Standard Deprecation Schedule

| Phase | Duration | Actions |
|-------|----------|---------|
| Active Use | 12+ months | Full support, new features allowed |
| Deprecation Warning | 6 months | Deprecation headers added, warnings in logs |
| Deprecation Enforced | 6 months | No new consumers allowed, migration required |
| End of Life | - | Endpoints return 410 Gone |

### Deprecation Headers

```http
Deprecation: true
Sunset: Sat, 30 Dec 2026 00:00:00 GMT
Link: <https://docs.sparkline.ai/migration/v2>; rel="successor-version"
```

## Version Discovery

### Supported Version Endpoint

```bash
GET /api/sparkline/versions

Response:
{
  "supported_versions": ["v1"],
  "deprecated_versions": [],
  "retired_versions": [],
  "current_version": "v1",
  "latest_version": "v1"
}
```

### Version-Specific Documentation

- v1 Docs: `https://docs.sparkline.ai/api/v1`
- v2 Docs: `https://docs.sparkline.ai/api/v2` (when available)
- Migration Guides: `https://docs.sparkline.ai/migration`

## Implementation Details

### Router Configuration

```elixir
# V1 Routes (FROZEN)
scope "/api/sparkline/v1", SparklineWeb do
  pipe_through [:api, :api_spec]
  post "/analyze", SparklineAnalyzeController, :analyze
end

# V2 Routes (Future)
scope "/api/sparkline/v2", SparklineWeb.Api.V2 do
  pipe_through [:api, :api_spec]
  # New version endpoints
end
```

### Controller Organization

```
lib/sparkline_web/controllers/
├── api/
│   ├── v1/          # Version 1 controllers (frozen)
│   │   └── analysis_controller.ex
│   └── v2/          # Version 2 controllers (future)
│       └── analysis_controller.ex
└── sparkline_analyze_controller.ex  # v1 legacy support
```

## Compliance and Testing

### Contract Testing

All API versions MUST maintain contract tests:

```elixir
# Test file: test/sparkline_web/api/v1/contract_test.exs
defmodule SparklineWeb.Api.V1.ContractTest do
  use SparklineWeb.ConnCase

  test "v1 analyze endpoint contract" do
    # Verify request/response contract
  end
end
```

### Version Compatibility Matrix

| Client Version | API v1 | API v2 |
|----------------|--------|--------|
| SDK 1.x        | ✅     | ❌     |
| SDK 2.x        | ✅     | ✅     |

## Monitoring and Alerts

### Version Usage Metrics

- Track API calls per version
- Monitor deprecation warning acknowledgments
- Alert on deprecated version usage spikes
- Report on migration progress

### Health Checks

```bash
# Version-specific health checks
GET /api/sparkline/v1/health
GET /api/sparkline/v2/health
```

## Exceptions and Emergency Procedures

### Security Exceptions

Critical security vulnerabilities may require immediate breaking changes:

1. Immediate patch with compatibility layer if possible
2. Expedited migration timeline (minimum 30 days)
3. Direct customer notification within 24 hours
4. Security advisory publication

### Emergency Rollback

If a new version has critical issues:

1. Immediate rollback to previous stable version
2. Root cause analysis within 48 hours
3. Fix and re-release with new version number
4. Extended support for affected version

## Governance

### Review Board

- Technical Lead: Architecture decisions
- Product Manager: Business impact assessment
- Customer Success: Consumer impact analysis
- Security Team: Security implications

### Approval Requirements

| Change Type | Approvers Required |
|-------------|-------------------|
| Non-breaking changes | Technical Lead |
| Breaking changes | Tech Lead + Product + Customer Success |
| Security exceptions | Tech Lead + Security + CTO |

## Contact and Support

- **API Support**: api-support@sparkline.ai
- **Version Migration Help**: migration@sparkline.ai
- **Security Issues**: security@sparkline.ai
- **Documentation**: https://docs.sparkline.ai

## Appendix: Version History

| Version | Release Date | Major Changes | Migration Guide |
|---------|--------------|---------------|-----------------|
| v1.0.0 | Dec 30, 2024 | Initial release | N/A |
| v2.0.0 | TBD | TBD | [Link when available] |

---

**Document Version**: 1.0.0
**Last Updated**: December 30, 2024
**Next Review**: June 30, 2025
**Owner**: Sparkline API Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
