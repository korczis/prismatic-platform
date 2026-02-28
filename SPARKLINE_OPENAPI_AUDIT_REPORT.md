# SPARKLINE OPENAPI SCHEMA AUDIT REPORT

**ALPHA SQUAD - COMPREHENSIVE SCHEMA AUDIT**
**Date**: 2025-01-01
**Status**: CRITICAL ISSUES IDENTIFIED

## EXECUTIVE SUMMARY

The OpenAPI specification is fundamentally broken. All schemas show as `"type": "string"` in Swagger UI because the schemas contain circular references (`$ref` pointing to themselves) instead of actual type definitions.

## ROOT CAUSE ANALYSIS

### 1. CIRCULAR REFERENCE PROBLEM (CRITICAL)

**Issue**: In `sparkline/priv/static/openapi.json`, ALL schemas are defined as self-referencing:

```json
"SparklineAnalyzeRequest": {
  "$ref": "#/components/schemas/SparklineAnalyzeRequest"
}
```

**Impact**:
- Swagger UI cannot resolve schema definitions
- All fields default to showing as `"type": "string"`
- No proper validation or documentation in UI

**Root Cause**: `OpenApiSpex.resolve_schema_modules()` is NOT properly expanding the schema module references into their actual definitions.

### 2. SCHEMA MODULE RESOLUTION FAILURE

**Location**: `sparkline/lib/sparkline_web/api_spec.ex:140`

```elixir
|> OpenApiSpex.resolve_schema_modules()
```

This function is supposed to:
1. Take module references like `SparklineAnalyzeApi.AnalyzeRequest`
2. Resolve them to their actual schema definitions
3. Replace the references with the expanded schemas

**What's Actually Happening**:
- The function is creating circular references instead of resolving
- Schema modules are not being properly evaluated
- The final spec contains references instead of definitions

### 3. SCHEMA DEFINITION QUALITY (GOOD)

The actual schema definitions in the modules are PROPERLY STRUCTURED:

**Good Examples Found**:
- ✅ Proper type definitions (`type: :object`, `type: :string`, etc.)
- ✅ Nested properties with full specifications
- ✅ Format specifications (`format: :email`, `format: :datetime`)
- ✅ Validation constraints (`minLength`, `maxLength`, `enum`)
- ✅ Rich examples at both field and schema level
- ✅ Required field lists

**Schema Files Analyzed**:
1. `SparklineAnalyzeApi` - Well structured with nested objects
2. `AnalysisApi` - Complex nested schemas with proper types
3. `AuthApi` - Complete auth flow schemas
4. `BillingApi` - Financial schemas with validation
5. `UserApi` - User profile schemas

### 4. PROBLEMATIC PATTERNS IDENTIFIED

#### A. Overuse of `additionalProperties: true`

Found 16 instances where `additionalProperties: true` is used for flexible objects:
- `decision_gates` - Should have defined gate structure
- `metadata` - OK for truly arbitrary data
- `recommendations` - Should have known structure
- `platform_optimization` - Should be structured

**Impact**: Loss of type safety and documentation clarity

#### B. Mixed `anyOf` and `oneOf` Usage

Some schemas use `anyOf` or `oneOf` for nullable fields:
```elixir
anyOf: [
  SparklineWeb.Schemas.AnalysisApi.EpistemicAnalysis,
  %Schema{type: :null}
]
```

**Better Pattern**: Use `nullable: true` attribute instead

#### C. Missing Schema Examples

While top-level examples exist, many nested properties lack field-level examples.

### 5. CONTROLLER INTEGRATION (CORRECT)

Controllers are properly configured:
- ✅ `use OpenApiSpex.ControllerSpecs`
- ✅ `operation/2` macros properly defined
- ✅ Request/response schemas referenced correctly
- ✅ Tags and security specifications present

## CRITICAL ISSUES BY ENDPOINT

### `/api/sparkline/v1/analyze`
- **Schema**: `SparklineAnalyzeRequest` → Circular reference
- **Expected**: Full object with content, platform, timing properties
- **Actual**: Shows as generic string

### `/api/v1/analyses`
- **Schema**: `AnalysisCreateRequest` → Circular reference
- **Expected**: Object with content, image_url, platform, etc.
- **Actual**: Shows as generic string

### `/api/v1/auth/register`
- **Schema**: `RegisterRequest` → Circular reference
- **Expected**: Nested user object with email/password
- **Actual**: Shows as generic string

## ENDPOINTS AFFECTED

All 40+ API endpoints are affected:
- Authentication (8 endpoints)
- Analysis (10 endpoints)
- Billing (12 endpoints)
- User Management (6 endpoints)
- Workspace (4 endpoints)

## RECOMMENDATIONS FOR PHASE 2

### IMMEDIATE FIX (Priority 1)

Fix the schema resolution in `api_spec.ex`:

```elixir
# BROKEN: Creates circular references
|> OpenApiSpex.resolve_schema_modules()

# FIX: Manually expand schemas
def spec do
  %OpenApi{
    ...
    components: %OpenApiSpex.Components{
      schemas: %{
        "SparklineAnalyzeRequest" => SparklineAnalyzeApi.AnalyzeRequest.schema(),
        "SparklineAnalyzeResponse" => SparklineAnalyzeApi.AnalyzeResponse.schema(),
        # ... expand all schemas
      }
    }
  }
  # Remove or fix resolve_schema_modules
end
```

### SCHEMA IMPROVEMENTS (Priority 2)

1. **Replace `additionalProperties: true`** with explicit properties:
   ```elixir
   # BAD
   decision_gates: %Schema{
     type: :object,
     additionalProperties: true
   }

   # GOOD
   decision_gates: %Schema{
     type: :object,
     properties: %{
       gate_name: %Schema{type: :string},
       passed: %Schema{type: :boolean},
       score: %Schema{type: :number}
     }
   }
   ```

2. **Use `nullable` instead of `anyOf/oneOf`**:
   ```elixir
   # BAD
   anyOf: [WorkspaceSchema, %Schema{type: :null}]

   # GOOD
   workspace: %Schema{
     allOf: [WorkspaceSchema],
     nullable: true
   }
   ```

3. **Add missing format specifications**:
   - UUIDs: `format: :uuid`
   - Timestamps: `format: :"date-time"`
   - URLs: `format: :uri`
   - Emails: `format: :email`

### VALIDATION IMPROVEMENTS (Priority 3)

1. Add regex patterns for constrained strings
2. Add min/max for all numeric fields
3. Add array item constraints
4. Add discriminator fields for polymorphic types

## TESTING REQUIREMENTS

After fixes:
1. Generate OpenAPI spec: `mix sparkline.openapi.generate`
2. Validate with OpenAPI validator
3. Test in Swagger UI - all fields should show correct types
4. Verify request/response validation works
5. Check generated client SDKs parse correctly

## FILES TO MODIFY

1. **CRITICAL**: `sparkline/lib/sparkline_web/api_spec.ex`
2. **HIGH**: Schema files with `additionalProperties: true`
3. **MEDIUM**: Add missing format specifications
4. **LOW**: Enhance examples and descriptions

## IMPACT ASSESSMENT

**Current State**:
- ❌ Swagger UI unusable (everything shows as string)
- ❌ No request validation based on schema
- ❌ Client SDK generation produces invalid code
- ❌ API documentation misleading

**After Fix**:
- ✅ Swagger UI shows correct types and structure
- ✅ Request validation works properly
- ✅ Client SDKs generate with correct types
- ✅ API documentation accurate

## CONCLUSION

The schema definitions themselves are well-structured and follow best practices. The critical issue is in the OpenAPI spec generation where `resolve_schema_modules()` creates circular references instead of expanding the schemas. This is a single-point-of-failure that breaks the entire OpenAPI specification.

**Estimated Fix Time**: 2-3 hours for critical fix, 4-6 hours for complete improvements

---

**Generated by ALPHA SQUAD**
**Mission**: OpenAPI Schema Audit
**Status**: Phase 1 Complete - Ready for Tactical Implementation

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
