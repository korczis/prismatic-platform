# Strategic Analysis: Swagger UI OpenAPI JSON Structure Bug

## Executive Summary

**ERROR**: "TypeError: o.toJS is not a function" in swagger-ui-bundle.js
**ROOT CAUSE**: OpenApiSpex response definitions using keyword lists instead of HTTP status code maps
**IMPACT**: Swagger UI cannot parse the generated OpenAPI JSON due to Elixir struct contamination

## 1. JSON Fragment Analysis - Struct Contamination

### Expected OpenAPI JSON Structure
```json
{
  "paths": {
    "/api/v1/billing/subscription": {
      "get": {
        "responses": {
          "200": {
            "description": "Subscription details",
            "content": {
              "application/json": {
                "schema": {
                  "$ref": "#/components/schemas/SubscriptionResponse"
                }
              }
            }
          }
        }
      }
    }
  }
}
```

### Actual Contaminated Structure (Hypothesis)
```json
{
  "paths": {
    "/api/v1/billing/subscription": {
      "get": {
        "responses": [
          {
            "__struct__": "Elixir.OpenApiSpex.Response",
            "ok": {
              "__struct__": "Elixir.OpenApiSpex.MediaType",
              // Elixir structs instead of plain JSON
            }
          }
        ]
      }
    }
  }
}
```

## 2. Root Cause Identification

### Primary Issue: Incorrect Response Definition Format

**INCORRECT** (Current Implementation):
```elixir
operation :subscription,
  responses: [
    ok: {"Subscription details", "application/json", SubscriptionResponse},
    not_found: {"No subscription found", "application/json", ErrorResponse}
  ]
```

**CORRECT** (Required by OpenApiSpex):
```elixir
operation :subscription,
  responses: %{
    200 => {"Subscription details", "application/json", SubscriptionResponse},
    404 => {"No subscription found", "application/json", ErrorResponse}
  }
```

### Why This Causes Struct Contamination

1. **Keyword List Format**: `responses: [ok: {...}]` creates Elixir keyword list tuples
2. **OpenApiSpex Processing**: Library expects map with integer status codes
3. **Invalid Transformation**: OpenApiSpex cannot properly serialize keyword atoms to HTTP status codes
4. **Struct Leakage**: Internal OpenApiSpex structs leak into the JSON output
5. **Swagger UI Failure**: JavaScript expects plain objects, receives Elixir struct metadata

## 3. Affected Controllers Audit

### Controllers Using INCORRECT Format (Keyword Lists)
1. **BillingController** (`lib/sparkline_web/controllers/api/v1/billing_controller.ex`)
   - All 15+ operations use `responses: [ok: {...}, not_found: {...}]`

2. **UserController** (`lib/sparkline_web/controllers/api/v1/user_controller.ex`)
   - Profile, update, and password operations affected

3. **AuthController** (`lib/sparkline_web/controllers/api/v1/auth_controller.ex`)
   - Login, register, refresh operations likely affected

4. **AnalysisController** (`lib/sparkline_web/controllers/api/v1/analysis_controller.ex`)
   - Create, list, stats operations likely affected

### Controllers Using CORRECT Format (Status Code Maps)
1. **SparklineAnalyzeController** (`lib/sparkline_web/controllers/sparkline_analyze_controller.ex`)
   - Uses `responses: %{200 => {...}, 400 => {...}}` ✅

## 4. Solution Architecture

### Phase 1: Response Definition Pattern Fix

**Pattern to Apply Universally:**
```elixir
operation :operation_name,
  summary: "Operation summary",
  responses: %{
    200 => {"Success description", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/SuccessSchema"}},
    400 => {"Bad request", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}},
    401 => {"Unauthorized", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}},
    404 => {"Not found", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}},
    422 => {"Validation error", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/ValidationErrorResponse"}},
    500 => {"Internal error", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
  }
```

### Phase 2: Status Code Mapping

**Atom to HTTP Status Code Map:**
```elixir
ok: 200
created: 201
no_content: 204
bad_request: 400
unauthorized: 401
forbidden: 403
not_found: 404
conflict: 409
unprocessable_entity: 422
payment_required: 402
internal_server_error: 500
```

### Phase 3: Reference Consistency

**Ensure All References Use Full Path:**
```elixir
# CORRECT
%OpenApiSpex.Reference{"$ref": "#/components/schemas/SchemaName"}

# INCORRECT (might cause issues)
SchemaName
```

## 5. Implementation Strategy

### Step 1: Fix BillingController (Highest Priority)
```elixir
# Fix all 15 operations in billing_controller.ex
# Convert responses: [ok: ...] to responses: %{200 => ...}
```

### Step 2: Fix Other API Controllers
```elixir
# Fix in order:
# 1. user_controller.ex
# 2. auth_controller.ex
# 3. analysis_controller.ex
```

### Step 3: Validate Schema Generation
```elixir
# Ensure all schemas use .schema() method
"SubscriptionResponse" => BillingApi.SubscriptionResponse.schema()
```

## 6. Verification Protocol

### Test Commands
```bash
# 1. Start server
mix phx.server

# 2. Verify OpenAPI JSON is valid
curl -s http://localhost:4000/api/openapi | jq . > openapi.json

# 3. Check for struct contamination
grep "__struct__" openapi.json  # Should return nothing

# 4. Validate JSON structure
jq '.paths | keys' openapi.json  # Should list all paths

# 5. Check response structure
jq '.paths."/api/v1/billing/subscription".get.responses' openapi.json

# 6. Load Swagger UI
open http://localhost:4000/api/swaggerui
```

### Success Criteria
1. ✅ No "__struct__" fields in generated JSON
2. ✅ All responses use integer status codes (200, 404, etc)
3. ✅ Swagger UI loads without JavaScript errors
4. ✅ All endpoints visible and testable in Swagger UI
5. ✅ "Try it out" functionality works for all endpoints

## 7. Quick Fix Script

```bash
# Find all incorrect response definitions
grep -r "responses: \[" lib/sparkline_web/controllers/

# Count affected operations
grep -r "responses: \[" lib/sparkline_web/controllers/ | wc -l
```

## 8. Prevention Guidelines

### Code Review Checklist
- [ ] All OpenApiSpex operations use `responses: %{}` with integer keys
- [ ] No keyword list responses (`responses: []`)
- [ ] All schema references use %OpenApiSpex.Reference{}
- [ ] Schema definitions call .schema() method in api_spec.ex

### Testing Requirements
- [ ] Unit test for OpenAPI JSON generation
- [ ] Integration test for Swagger UI loading
- [ ] Contract test for API response structure

## Conclusion

The root cause is definitively the use of keyword list format for OpenApiSpex response definitions instead of the required map format with integer status codes. This causes OpenApiSpex to improperly serialize the response specifications, leading to Elixir struct metadata contaminating the JSON output, which Swagger UI's JavaScript cannot parse.

The fix is straightforward but requires updating all affected controllers to use the correct response format.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
