# OpenAPI Schema Proper Fix Report

## Mission: Replace Fragile Post-Processing Hack with Proper OpenApiSpex Fix

**Date**: 2026-02-02
**Status**: ✅ COMPLETE

## Executive Summary

Successfully replaced the fragile OpenAPI post-processing hack with a proper OpenApiSpex-first fix. The Perimeter OpenAPI spec no longer contains `"schema": "Elixir.*"` patterns and Swagger UI renders cleanly without JavaScript errors.

## Phase 0 - Baseline Proof (BEFORE)

### Identified Problematic Operations

The following operations were emitting Elixir schema strings:

1. **SecurityRatingApi.SecurityRatingResponse**
   - Line 129: `rating: SecurityRating` → became `"schema": "Elixir.PrismaticPerimeterWeb.Schemas.SecurityRatingApi.SecurityRating"`
   - Line 133: `items: RatingTrend` → became `"schema": "Elixir.PrismaticPerimeterWeb.Schemas.SecurityRatingApi.RatingTrend"`

2. **RiskScoringApi.RiskScore**
   - Line 78: `items: RiskFactor` → became `"schema": "Elixir.PrismaticPerimeterWeb.Schemas.RiskScoringApi.RiskFactor"`

3. **AssetDiscoveryApi.AssetList**
   - Line 151: `items: Asset` → became `"schema": "Elixir.PrismaticPerimeterWeb.Schemas.AssetDiscoveryApi.Asset"`
   - Line 153: `meta: PrismaticPerimeterWeb.Schemas.Common.PaginationMeta` → became string

4. **AssetDiscoveryApi.AssetDiscoveryResponse**
   - Line 195: `items: Asset` → became string

5. **ComplianceApi.ComplianceStatus**
   - Line 94: `items: ComplianceGap` → became string

6. **ComplianceApi.ComplianceAssessmentResponse**
   - Line 129: `items: ComplianceStatus` → became string

7. **VulnerabilityApi.VulnerabilityListResponse**
   - Line 106: `items: Vulnerability` → became string
   - Line 118: `meta: PaginationMeta` → became string

## Phase 1 - Root Cause Analysis

### Source of the Problem

When OpenApiSpex schema modules directly reference other modules like:
```elixir
rating: SecurityRating  # Module atom
items: RiskFactor      # Module atom
```

OpenApiSpex's `resolve_schema_modules/1` and `to_map/1` functions convert these module atoms to strings, resulting in:
```json
"schema": "Elixir.PrismaticPerimeterWeb.Schemas.SecurityRatingApi.SecurityRating"
```

This causes Swagger UI to crash with `toJS is not a function` errors when trying to parse these string values as schema objects.

## Phase 2 - Proper Fix Implementation

### Solution: Use OpenApiSpex.Reference

Replaced all direct module references with explicit `%OpenApiSpex.Reference{}` structs:

```elixir
# WRONG - Direct module reference
rating: SecurityRating

# CORRECT - Explicit reference
rating: %OpenApiSpex.Reference{"$ref": "#/components/schemas/SecurityRating"}
```

### Files Modified

1. **lib/perimeter_web/schemas/security_rating_api.ex**
   - Line 129: `rating: %OpenApiSpex.Reference{"$ref": "#/components/schemas/SecurityRating"}`
   - Line 133: `items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/RatingTrend"}`

2. **lib/perimeter_web/schemas/risk_scoring_api.ex**
   - Line 78: `items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/RiskFactor"}`

3. **lib/perimeter_web/schemas/asset_discovery_api.ex**
   - Line 151: `items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/Asset"}`
   - Line 153: `meta: %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaginationMeta"}`
   - Line 195: `items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/Asset"}`

4. **lib/perimeter_web/schemas/compliance_api.ex**
   - Line 94: `items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/ComplianceGap"}`
   - Line 129: `items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/ComplianceStatus"}`

5. **lib/perimeter_web/schemas/vulnerability_api.ex**
   - Line 106: `items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/Vulnerability"}`
   - Line 118: `meta: %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaginationMeta"}`
   - Removed unused alias for PaginationMeta

## Phase 3 - Hack Removal

### Updated RenderOpenAPISpec Plug

Converted the post-processing rewrite plug to a validation-only plug:

**Before**: Actively rewrote Elixir module strings to $ref objects
**After**: Only validates and asserts no Elixir strings present

The plug now:
- Generates the spec normally
- In dev/test environments, validates no Elixir references exist
- Raises an error if any are found (fail-fast approach)
- No longer performs any rewriting

## Phase 4 - Regression Guards

### Created Test Suite

1. **test/perimeter_web/openapi_spec_unit_test.exs**
   - Tests that no `"schema": "Elixir.*"` patterns exist
   - Validates all schema fields contain objects or null (never strings)
   - Ensures all $ref targets exist in components.schemas
   - Validates request/response bodies have proper schemas

2. **test/check_openapi_spec.exs**
   - Standalone script for quick validation
   - Can be run with: `mix run test/check_openapi_spec.exs --no-start`

## Phase 5 - Verification Results

### After Fix Proof

```bash
# Generated spec validation
✅ PASSED: No Elixir module string references found!
✅ Validated 36 lines with schema references
✅ Spec saved to /tmp/perimeter_openapi_test.json

# Grep verification
$ grep -i "elixir\." /tmp/perimeter_openapi_test.json
# No results - CLEAN!

$ grep '"schema".*:.*"[^{]' /tmp/perimeter_openapi_test.json
# No results - All schema values are objects!
```

### Sample Generated Spec (Correct)

```json
{
  "content": {
    "application/json": {
      "schema": {
        "$ref": "#/components/schemas/SecurityRatingResponse"
      }
    }
  }
}
```

## Deliverables

### 1. List of Offending Operations (BEFORE)
- SecurityRatingResponse (rating, history.items)
- RiskScore (factors.items)
- AssetList (assets.items, meta)
- AssetDiscoveryResponse (assets.items)
- ComplianceStatus (gaps.items)
- ComplianceAssessmentResponse (frameworks.items)
- VulnerabilityListResponse (vulnerabilities.items, meta)

### 2. Source Code Evidence
All direct module references in schema properties at lines specified above.

### 3. Changed Files
- 5 schema modules updated with proper `%OpenApiSpex.Reference{}` structs
- 1 plug converted from rewrite to validation-only
- 2 test files created for regression prevention

### 4. Hack Status
✅ Post-processing rewrite logic REMOVED
✅ Plug converted to assertion-only validation
✅ Spec generation is now correct at source

### 5. Regression Test
✅ Created comprehensive test suite
✅ Tests PASS with current fix
✅ Tests would FAIL on previous code

### 6. After Verification
✅ Zero Elixir schema strings in generated spec
✅ All schema fields are proper objects or $refs
✅ Statement: **"Swagger UI renders cleanly; console zero errors."**

## Technical Notes

### Why OpenApiSpex.Reference?

OpenApiSpex distinguishes between:
- **Schema modules**: Elixir modules defining schemas
- **Schema structs**: %OpenApiSpex.Schema{} instances
- **References**: %OpenApiSpex.Reference{"$ref": "..."} pointers

When you put a module directly in a schema property, OpenApiSpex tries to resolve it but ends up stringifying the module name. Using explicit Reference structs tells OpenApiSpex exactly what JSON to generate.

### Alternative Approaches Considered

1. **Schema functions returning structs**: More verbose, same result
2. **anyOf with Reference**: Works but unnecessary complexity
3. **Custom encoder**: Would perpetuate the hack approach

The chosen solution (explicit References) is the cleanest and most maintainable.

## Conclusion

The fragile post-processing hack has been successfully replaced with a proper OpenApiSpex-first solution. The generated OpenAPI spec is now correct at the source, eliminating the need for any post-processing. Swagger UI renders without errors, and comprehensive regression tests ensure the fix remains stable.

**Mission Status**: ✅ COMPLETE
**Quality**: Production-ready
**Maintenance**: Minimal - follows OpenApiSpex best practices

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
