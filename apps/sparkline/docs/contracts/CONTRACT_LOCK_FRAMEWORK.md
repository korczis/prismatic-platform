# SPARKLINE Contract Lock Framework v1.0.0

**Status**: ACTIVE
**Frozen Date**: 2026-01-28
**Authority**: CONSOLIDATION ARCHITECT
**Compliance**: NO MERCY/NO DOUBTS Doctrine

---

## Table of Contents

1. [Overview](#overview)
2. [Contract Hierarchy](#contract-hierarchy)
3. [Schema Locations](#schema-locations)
4. [Invariant System](#invariant-system)
5. [Version Management](#version-management)
6. [Breaking Change Policy](#breaking-change-policy)
7. [Enforcement Mechanisms](#enforcement-mechanisms)
8. [Contract Test Requirements](#contract-test-requirements)
9. [Migration Procedures](#migration-procedures)
10. [Audit Trail](#audit-trail)

---

## Overview

The SPARKLINE Contract Lock Framework provides a comprehensive system for API contract standardization, enforcement, and evolution. This framework ensures backward compatibility, prevents accidental breaking changes, and maintains clear versioning for all API contracts.

### Core Principles

1. **Immutability**: Frozen contracts cannot be modified without version bump
2. **Verifiability**: All contracts have machine-readable JSON Schema definitions
3. **Traceability**: Every contract change is documented with rationale
4. **Enforceability**: Contract violations are detected at compile-time and runtime
5. **Predictability**: Breaking changes follow strict 6-month deprecation policy

---

## Contract Hierarchy

### Layer 1: Core API Contracts (FROZEN)

| Contract | Version | Frozen Date | Schema |
|----------|---------|-------------|--------|
| Auth API | 1.0.0 | 2026-01-03 | `api_contract_freeze_v1.md` |
| Analysis API | 1.0.0 | 2024-12-29 | `core_api_contract.md` |
| Billing API | 1.0.0 | 2026-01-28 | `priv/schemas/v1/billing.schema.json` |
| Credit System | 1.0.0 | 2026-01-28 | `priv/schemas/v1/credits.schema.json` |
| Webhook System | 1.0.0 | 2026-01-28 | `priv/schemas/v1/webhooks.schema.json` |

### Layer 2: Internal Contracts

| Contract | Version | Status | Description |
|----------|---------|--------|-------------|
| JWT Golden Contract | 1.0.0 | FROZEN | 27 invariants for JWT response format |
| Response Formatter | 1.6.1 | FROZEN | Analysis response structure |
| Error Response | 1.0.0 | FROZEN | Standardized error envelope |

### Layer 3: Integration Contracts

| Contract | Version | Status | Description |
|----------|---------|--------|-------------|
| AIAD Integration | 1.0.0 | ACTIVE | External system integration schemas |
| Dodo Webhook | 1.0.0 | FROZEN | Payment provider webhook format |
| Stripe Webhook | 1.0.0 | FROZEN | Payment provider webhook format |

---

## Schema Locations

```
apps/sparkline/
├── priv/
│   └── schemas/
│       └── v1/
│           ├── billing.schema.json      # Billing API contract
│           ├── credits.schema.json      # Credit system contract
│           └── webhooks.schema.json     # Webhook contract with versioning
├── docs/
│   ├── api_contract_freeze_v1.md        # Auth API contract
│   ├── core_api_contract.md             # Analysis API contract
│   └── contracts/
│       └── CONTRACT_LOCK_FRAMEWORK.md   # This document
└── lib/
    └── sparkline/
        └── analysis/
            └── contract_enforcer.ex     # Runtime enforcement (27 invariants)
```

---

## Invariant System

### Invariant Levels

| Level | Description | Violation Action |
|-------|-------------|------------------|
| **HARD** | Critical invariant, must never be violated | Immediate rejection |
| **SOFT** | Important but not critical | Warning + logging |
| **METADATA** | Non-breaking marking | Monitoring only |

### Contract Invariant Summary

#### Billing API (BILL-xxx)

| ID | Level | Description |
|----|-------|-------------|
| BILL-001 | HARD | Money amounts in cents |
| BILL-002 | HARD | ISO 8601 timestamps with timezone |
| BILL-003 | HARD | Subscription state machine compliance |
| BILL-004 | HARD | Error responses have code + message |
| BILL-005 | HARD | Valid RFC 4122 UUIDs |
| BILL-006 | SOFT | Pagination includes total count |
| BILL-007 | HARD | Lowercase ISO 4217 currency codes |

#### Credit System (CRED-xxx)

| ID | Level | Description |
|----|-------|-------------|
| CRED-001 | HARD | Balance never negative |
| CRED-002 | HARD | Positive integer credit amounts |
| CRED-003 | HARD | Webhook idempotency |
| CRED-004 | HARD | Transaction balance consistency |
| CRED-005 | HARD | Package ID enum validation |
| CRED-006 | HARD | Data envelope pattern |
| CRED-007 | SOFT | Transaction history ordering |
| CRED-008 | HARD | Valid workspace UUID |

#### Webhook System (HOOK-xxx)

| ID | Level | Description |
|----|-------|-------------|
| HOOK-001 | HARD | Valid HMAC signature |
| HOOK-002 | HARD | Timestamp within 5 minutes |
| HOOK-003 | HARD | Idempotency key uniqueness |
| HOOK-004 | HARD | Event type from enum |
| HOOK-005 | HARD | 30-second response timeout |
| HOOK-006 | SOFT | Order preservation for same entity |
| HOOK-007 | HARD | Retry policy compliance |
| HOOK-008 | HARD | Valid RFC 4122 UUIDs |

---

## Version Management

### Semantic Versioning

All contracts follow Semantic Versioning 2.0.0:

- **MAJOR** (X.0.0): Breaking changes
- **MINOR** (x.Y.0): Backward-compatible additions
- **PATCH** (x.y.Z): Backward-compatible fixes

### Version Headers

| Header | Purpose | Example |
|--------|---------|---------|
| `X-API-Version` | API version negotiation | `1.0` |
| `X-Sparkline-Webhook-Version` | Webhook envelope version | `1.0` |
| `X-Contract-Version` | Response contract version | `jwt_golden_1.0` |

### Supported Versions Matrix

| Contract | Current | Supported | Deprecated | Sunset |
|----------|---------|-----------|------------|--------|
| Auth API | 1.0.0 | 1.0 | - | - |
| Billing API | 1.0.0 | 1.0 | - | - |
| Credit API | 1.0.0 | 1.0 | - | - |
| Webhooks | 1.0.0 | 1.0 | - | - |

---

## Breaking Change Policy

### Definition of Breaking Change

A breaking change is any modification that could cause existing API consumers to fail:

1. Removing or renaming response fields
2. Changing field types or formats
3. Adding new required request fields
4. Changing error code enum values
5. Modifying HTTP status codes
6. Changing authentication requirements
7. Altering rate limits without notice

### Change Process

```
1. PROPOSAL (30 days)
   ├── Document proposed changes
   ├── Impact analysis
   └── Migration guide draft

2. REVIEW (30 days)
   ├── Technical review
   ├── Security review
   └── Client impact assessment

3. DEPRECATION NOTICE (90 days)
   ├── Announce deprecation
   ├── Add deprecation warnings
   └── Update documentation

4. PARALLEL OPERATION (30 days)
   ├── Run old and new versions
   ├── Monitor migration progress
   └── Support client migration

5. SUNSET (30 days)
   ├── Final migration reminder
   ├── Sunset old version
   └── Archive documentation

Total: 6 months minimum
```

### Non-Breaking Changes (Allowed)

- Adding optional response fields
- Adding new endpoints
- Adding new optional query parameters
- Adding new enum values (with careful consideration)
- Performance improvements
- Bug fixes that align with documented behavior

---

## Enforcement Mechanisms

### Compile-Time Enforcement

```elixir
# Schema validation in tests
defmodule BillingContractTest do
  use ExUnit.Case

  test "subscription response matches schema" do
    schema = load_schema("billing.schema.json")
    response = BillingController.get_subscription(conn)

    assert JsonSchema.validate(schema, response) == :ok
  end
end
```

### Runtime Enforcement

```elixir
# ContractEnforcer module
defmodule Sparkline.Analysis.ContractEnforcer do
  def enforce!(response) do
    violations = check_all_invariants(response)
    hard_violations = filter_hard(violations)

    if Enum.empty?(hard_violations) do
      {:ok, add_contract_metadata(response)}
    else
      {:error, format_violation_report(violations)}
    end
  end
end
```

### CI/CD Gates

1. **Pre-Commit**: Schema validation
2. **PR Gate**: Contract test suite
3. **Deploy Gate**: Breaking change detector
4. **Post-Deploy**: Contract monitoring

---

## Contract Test Requirements

### Test Categories

| Category | Coverage | Enforcement |
|----------|----------|-------------|
| Schema Validation | 100% | BLOCKING |
| Invariant Tests | 100% | BLOCKING |
| Error Scenario | 100% | BLOCKING |
| Pagination | 100% | BLOCKING |
| Authentication | 100% | BLOCKING |

### Required Test Files

```
test/sparkline_web/controllers/api/v1/
├── billing_controller_contract_test.exs
├── credit_controller_contract_test.exs
├── auth_controller_contract_test.exs
└── analysis_controller_contract_test.exs

test/sparkline_web/contracts/
├── billing_schema_validation_test.exs
├── credit_schema_validation_test.exs
└── webhook_schema_validation_test.exs
```

### Test Template

```elixir
defmodule SparklineWeb.Api.V1.BillingControllerContractTest do
  use SparklineWeb.ConnCase, async: false

  describe "GET /api/v1/billing/subscription" do
    test "response matches frozen schema" do
      # Arrange
      conn = authenticated_conn()

      # Act
      response = get(conn, "/api/v1/billing/subscription")

      # Assert - Schema validation
      assert_schema_valid(response, "billing.schema.json", "SubscriptionResponse")

      # Assert - Invariants
      assert_invariant(response, "BILL-002")  # ISO 8601 timestamps
      assert_invariant(response, "BILL-005")  # Valid UUIDs
    end
  end
end
```

---

## Migration Procedures

### Adding New Contract

1. Create JSON Schema in `priv/schemas/v{version}/`
2. Document in `docs/contracts/`
3. Add invariants to schema
4. Create contract test file
5. Add to CI/CD pipeline
6. Update this framework document

### Deprecating Contract Version

1. Add `deprecated: true` to schema
2. Add sunset date to documentation
3. Add deprecation warnings to responses
4. Create migration guide
5. Monitor usage metrics
6. Remove after sunset date

### Emergency Contract Fix

For critical security or data integrity issues:

1. Document emergency with justification
2. Apply fix with backward compatibility
3. Notify all known API consumers
4. Create post-incident report
5. Update contract tests

---

## Audit Trail

### Contract Change Log

| Date | Contract | Change | Version | Author |
|------|----------|--------|---------|--------|
| 2026-01-28 | Billing | Initial freeze | 1.0.0 | Agent a3621d1 |
| 2026-01-28 | Credits | Initial freeze | 1.0.0 | Agent a3621d1 |
| 2026-01-28 | Webhooks | Initial freeze | 1.0.0 | Agent a3621d1 |
| 2026-01-03 | Auth | Initial freeze | 1.0.0 | Previous |
| 2024-12-29 | Analysis | Initial freeze | 1.0.0 | Previous |

### Verification Commands

```bash
# Validate all schemas
mix sparkline.contracts.validate

# Run contract tests
mix test --only contract

# Check for breaking changes
mix sparkline.contracts.breaking_check

# Generate contract documentation
mix sparkline.contracts.docs
```

---

## References

- [Auth API Contract Freeze v1.0](../api_contract_freeze_v1.md)
- [Core API Contract](../core_api_contract.md)
- [Contract Enforcer](../../lib/sparkline/analysis/contract_enforcer.ex)
- [Billing OpenAPI Schemas](../../lib/sparkline_web/schemas/billing_api.ex)
- [Credit OpenAPI Schemas](../../lib/sparkline_web/schemas/credit_api.ex)

---

**Document Version**: 1.0.0
**Last Updated**: 2026-01-28
**Next Review**: 2026-04-28

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
