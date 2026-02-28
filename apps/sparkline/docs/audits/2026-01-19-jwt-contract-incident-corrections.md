# JWT Golden Contract Incident: Documentation Corrections and Audit Hardening

**Document Type**: Audit Correction Record
**Date**: 2026-01-19
**Purpose**: Correct factual errors in existing documentation regarding JWT contract compliance, authority models, and regression prevention invariants
**Scope**: Documentation truth correction only - no code changes

---

## Incident Acknowledgement

### Correction Required

**Previous Documentation State**: Some documents incorrectly stated or implied that "The JWT Golden Contract was never broken" or that the system maintained perfect contract compliance since inception.

**Factual Correction**: A JWT Golden Contract violation incident occurred on 2026-01-19.

### Incident Details

**Date of Incident**: 2026-01-19

**Root Cause**: Engagement confidence values contaminated the canonical decision surface through improper data flow between decision layers.

**Specific Contaminating Values**:
- `safe_to_post`
- `safe_but_weak_signal`
- `high_engagement_potential`

These non-canonical values propagated into the `analysis.decision` field, violating the JWT contract specification which requires only canonical decision values in this field.

**Impact**:
- HTTP 500 errors in production API endpoints
- JWT contract validation failures
- Production API service disruption
- Client integration failures

**Resolution**: Systemic repair completed on 2026-01-19. The contamination pathway was identified, isolated, and corrected. Contract compliance was restored and verified through comprehensive testing.

**Current State**: The JWT Golden Contract is now enforced correctly. All non-canonical values are properly contained within their designated extension fields and cannot contaminate the canonical decision surface.

---

## Decision Authority Model

### Authority Hierarchy Clarification

**Previous Documentation State**: Documentation referred to DecisionLayerV2 as "primary decision surface" and "canonical narrator", creating ambiguity about decision authority and data flow responsibilities.

**Factual Correction**: DecisionLayerV2 is exclusively a UX interpretation and narration layer. It holds no canonical decision authority.

### Canonical Authority Structure

The system maintains strict authority boundaries between three distinct layers:

**1. Canonical Decision Layer** (Highest Authority)
- Location: Core decision engine
- Responsibility: Generate contract-compliant canonical decisions
- Output: Binary canonical values only (`suitable`/`unsuitable`)
- Contract Binding: Strictly bound by JWT Golden Contract specification
- Authority Level: Absolute and exclusive for canonical decisions

**2. Engagement Semantics Layer** (Extension Authority)
- Location: Extension modules
- Responsibility: Generate engagement confidence metadata
- Output: Non-canonical extensions (`safe_to_post`, etc.)
- Contract Binding: Must output to extension fields only
- Authority Level: Limited to semantic extensions

**3. DecisionLayerV2** (No Authority)
- Location: UX/presentation layer
- Responsibility: Interpret and narrate decisions for user interfaces
- Output: Human-readable interpretations and explanations
- Contract Binding: Read-only consumer of canonical decisions
- Authority Level: Zero decision authority

### Critical Constraint

**DecisionLayerV2 MUST NEVER influence canonical decisions.** It is a read-only consumer that provides interpretation services for user interfaces. Any data flow from DecisionLayerV2 back to the Canonical Decision Layer constitutes an architectural violation.

---

## Canonical Decision Invariants

### Core Invariant Definition

**Invariant**: No non-canonical decision value may ever propagate into `analysis.decision` under any circumstance.

This invariant is absolute and admits no exceptions, edge cases, or conditional overrides.

### Invariant Rationale

**Why This Invariant Exists**:
1. **Contract Compliance**: The JWT Golden Contract explicitly defines the allowed values for `analysis.decision`. Any deviation violates the contract.
2. **API Stability**: Client systems depend on predictable, contract-compliant decision values.
3. **Audit Requirements**: Regulatory and compliance audits require demonstrable contract adherence.
4. **System Integrity**: Mixing canonical and non-canonical values creates undefined system states.

### Bug Class Prevention

This invariant prevents the entire class of "contamination cascade" bugs where:
1. Non-canonical values enter the canonical decision path
2. These values propagate through decision logic
3. Contract validation fails at the API boundary
4. System enters an inconsistent state requiring manual intervention

### Enforcement Mechanisms

**What MUST Fail if Violated**:
1. **Unit Tests**: Type-level tests must reject non-canonical values in canonical fields
2. **Contract Tests**: Golden contract regression tests must fail immediately
3. **Runtime Validation**: API layer must reject malformed responses before transmission
4. **CI/CD Pipeline**: Build must fail if contract tests do not pass

### Regression Risk Assessment

**How This Bug Could Reappear**:
1. **Direct Assignment**: Developer directly assigns engagement values to canonical fields
2. **Merge Contamination**: Merging decision objects without proper field filtering
3. **Serialization Errors**: JSON serialization that flattens nested structures incorrectly
4. **Refactoring Mistakes**: Moving code between layers without updating field mappings

**Existing Safeguards**:
1. Golden contract regression test suite
2. Type specifications on canonical decision fields
3. Explicit field mapping in decision layer boundaries
4. API validation layer before response transmission

**What Future Developers MUST NOT Do**:
1. MUST NOT merge engagement confidence values into canonical decision structures
2. MUST NOT create direct data paths from DecisionLayerV2 to canonical decisions
3. MUST NOT modify the canonical decision structure without updating contract tests
4. MUST NOT bypass field validation to "simplify" decision processing
5. MUST NOT treat engagement semantics as canonical decisions

---

## Audit Trail

**Documentation Corrections Applied**:
1. Acknowledged JWT contract violation incident of 2026-01-19
2. Clarified DecisionLayerV2 has no canonical authority
3. Defined explicit canonical decision invariant with enforcement requirements

**Verification**: These corrections align with production code state as of 2026-01-19 post-incident resolution.

**Review Status**: Pending audit team review

---

*End of Document*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
