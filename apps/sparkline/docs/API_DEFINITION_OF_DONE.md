# REST API Definition of Done (DoD)

**Status**: MANDATORY for all REST endpoint work
**Authority**: Enforced by CI, PR reviews, and QA
**Scope**: Every endpoint under `/api/*`

---

## What is "Done"?

A REST endpoint is **DONE** if and only if **ALL** criteria below are met.

**If ANY criterion is unmet → endpoint is NOT done.**

---

## Definition of Done Criteria

### ✅ 1. OpenAPI Specification Updated

- [ ] **Schema module exists** in `lib/sparkline_web/schemas/`
- [ ] **Request schema defined** (if endpoint accepts parameters/body)
- [ ] **Response schemas defined** for ALL possible status codes:
  - Success responses (200, 201, 202, 204)
  - Error responses (400, 401, 403, 404, 422, 500)
- [ ] **Schemas are complete** (all fields typed, descriptions provided)
- [ ] **Examples included** in schemas (for Swagger UI testing)

**Verification**:
```bash
mix openapi.spec.json
# → Spec compiles without errors
# → New endpoint appears in output JSON
```

---

### ✅ 2. Controller Operation Declared

- [ ] **Controller has `use OpenApiSpex.ControllerSpecs`**
- [ ] **`operation/2` exists for the action**:
  ```elixir
  operation :create,
    summary: "Create analysis",
    request_body: {"Request", "application/json", CreateRequest},
    responses: [
      created: {"Success", "application/json", AnalysisResponse},
      unauthorized: {"Auth failed", "application/json", ErrorResponse}
    ]
  ```
- [ ] **All parameters documented** (path, query, body)
- [ ] **Security requirements specified** (if authenticated)

**Verification**:
```bash
grep -r "operation :action_name" lib/sparkline_web/controllers/
# → Operation declaration found
```

---

### ✅ 3. Request/Response Schemas Exist

- [ ] **Request schema module exists**:
  ```elixir
  defmodule SparklineWeb.Schemas.AnalysisApi.CreateRequest do
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "AnalysisCreateRequest",
      type: :object,
      required: [:content],
      properties: %{
        content: %Schema{type: :string, minLength: 1}
      }
    })
  end
  ```

- [ ] **Response schema module exists**:
  ```elixir
  defmodule SparklineWeb.Schemas.AnalysisApi.AnalysisResponse do
    OpenApiSpex.schema(%{
      title: "AnalysisResponse",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{ref: AnalysisData}
      }
    })
  end
  ```

- [ ] **Error schema referenced**:
  ```elixir
  bad_request: {"Invalid input", "application/json", ErrorResponse}
  ```

**Verification**:
```bash
ls lib/sparkline_web/schemas/
# → Schema files exist

mix openapi.spec.json | jq '.components.schemas'
# → Schemas appear in spec
```

---

### ✅ 4. Contract Test Validates Response

- [ ] **Test file exists**: `test/sparkline_web/controllers/api/v1/*_test.exs`
- [ ] **Contract test validates schema conformance**:
  ```elixir
  test "POST /api/v1/analyze conforms to schema" do
    response = post(conn, "/api/v1/analyze", valid_params())

    # Validate response matches OpenAPI schema
    assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)

    # Additional assertions
    assert response.status == 201
    assert response.data.platform_intelligence.decision_gates_available == true
  end
  ```

- [ ] **All response status codes tested**:
  ```elixir
  test "returns 400 for invalid input" do
    response = post(conn, "/api/v1/analyze", %{content: ""})
    assert_openapi_valid!(response, ErrorResponse)
    assert response.status == 400
  end

  test "returns 401 for missing auth" do
    response = post(build_conn(), "/api/v1/analyze", valid_params())
    assert response.status == 401
  end
  ```

- [ ] **Tests pass locally**:
  ```bash
  mix test test/sparkline_web/controllers/api/v1/analysis_controller_test.exs
  # → All tests passing
  ```

**Verification**:
```bash
mix test --only api_contract
# → All contract tests pass
```

---

### ✅ 5. Swagger Spec Compiles and Serves

- [ ] **Spec compiles without errors**:
  ```bash
  mix openapi.spec.json
  # → No errors
  # → Valid JSON output
  ```

- [ ] **Swagger UI renders endpoint**:
  - Start server: `mix phx.server`
  - Navigate to: `http://localhost:4000/api/swaggerui`
  - Locate endpoint in UI
  - Click "Try it out"
  - Execute request with example data
  - Verify response matches schema

- [ ] **OpenAPI JSON includes endpoint**:
  ```bash
  mix openapi.spec.json | jq '.paths."/api/v1/analyze"'
  # → Endpoint definition appears
  ```

**Verification**: Screenshot of Swagger UI showing endpoint

---

## Additional "CORE Analysis" Criteria

**For endpoints returning analysis results, ALSO verify:**

### ✅ 6. CORE Mode Enforced

- [ ] **`analysis_type` hardcoded to `"core"`** in controller:
  ```elixir
  analysis_params
  |> Map.put("analysis_type", "core")  # NO mode switching
  ```

- [ ] **No `mode` parameter accepted** in request schema
- [ ] **Tests verify CORE enforcement**:
  ```elixir
  test "always uses CORE mode" do
    response = post(conn, "/api/v1/analyze", %{content: "test"})
    assert response.data.mode == "core"
  end
  ```

---

### ✅ 7. Platform Intelligence Included

- [ ] **Response includes `platform_intelligence` field**
- [ ] **`decision_gates_available == true`**
- [ ] **`decision_gates` is non-empty map**
- [ ] **`decision_gates_summary.best_platform` is NOT NULL**
- [ ] **Test validates platform intelligence**:
  ```elixir
  test "includes complete platform intelligence" do
    response = post(conn, "/api/v1/analyze", valid_params())

    pi = response.data.platform_intelligence
    assert pi.decision_gates_available == true
    assert pi.platform_gates_mode == "decision_gates"
    assert map_size(pi.decision_gates) > 0
    assert pi.decision_gates_summary.best_platform != nil
  end
  ```

---

## Checklist Summary

**An endpoint is DONE when:**

```
✅ OpenAPI spec updated (schemas defined)
✅ Controller operation/2 exists
✅ Request/response schemas exist
✅ Contract test validates schema
✅ Swagger spec compiles and serves

FOR ANALYSIS ENDPOINTS ALSO:
✅ CORE mode enforced (no mode switching)
✅ Platform intelligence included in response
```

**If ANY checkbox unchecked → NOT DONE.**

---

## Workflow Integration

### Developer Workflow

1. **Implement endpoint** (controller action)
2. **Define schemas** (request/response)
3. **Add operation/2** (OpenAPI declaration)
4. **Write contract tests** (schema validation)
5. **Verify Swagger UI** (manual testing)
6. **Run full test suite** (`mix test`)
7. **Self-review against DoD** (all boxes checked?)
8. **Submit PR** (include DoD checklist in description)

### Reviewer Workflow

1. **Open DoD checklist**
2. **For each endpoint**, verify ALL criteria
3. **Run verification commands**:
   ```bash
   mix openapi.spec.json
   mix test test/sparkline_web/controllers/api/v1/*
   mix phx.server
   # → Visit Swagger UI
   ```
4. **If ANY criterion unmet**: Request changes
5. **If ALL criteria met**: Approve PR

---

## Examples

### ✅ DONE Endpoint

```elixir
# Schema
defmodule SparklineWeb.Schemas.AnalysisApi.CreateRequest do
  OpenApiSpex.schema(%{
    type: :object,
    required: [:content],
    properties: %{content: %Schema{type: :string}}
  })
end

# Controller
use OpenApiSpex.ControllerSpecs

operation :create,
  request_body: {"Request", "application/json", CreateRequest},
  responses: [created: {"Success", "application/json", AnalysisResponse}]

def create(conn, params) do
  # CORE mode enforced
  params = Map.put(params, "analysis_type", "core")
  # ... implementation
end

# Test
test "conforms to OpenAPI schema" do
  response = post(conn, "/api/v1/analyze", %{content: "test"})
  assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)
  assert response.data.platform_intelligence.decision_gates_available == true
end
```

**Verification**:
- ✅ Schema exists
- ✅ Operation declared
- ✅ Contract test passes
- ✅ Swagger UI renders
- ✅ CORE mode enforced
- ✅ Platform intelligence included

**Result**: DONE ✅

---

### ❌ NOT DONE Endpoint

```elixir
# Missing OpenAPI
def create(conn, params) do
  # No operation/2
  # No schemas
  # No contract tests
end
```

**Verification**:
- ❌ No schema
- ❌ No operation
- ❌ No contract test
- ❌ Doesn't appear in Swagger

**Result**: NOT DONE ❌

---

## Enforcement

### CI Gate

```yaml
# .github/workflows/ci.yml
- name: Validate OpenAPI Spec
  run: mix openapi.spec.json

- name: Run Contract Tests
  run: mix test --only api_contract

- name: Check Operation Coverage
  run: ./scripts/check_api_coverage.sh
```

### Pre-commit Hook

```bash
#!/bin/bash
# Validate OpenAPI spec before commit
mix openapi.spec.json || exit 1
echo "✅ OpenAPI spec valid"
```

---

## Questions?

**Q: What if I can't write a schema for a complex response?**
A: Start with `additionalProperties: true`, then incrementally type fields. Ask for help in PR.

**Q: What if legacy data doesn't match the schema?**
A: Use safe defaults in JSON rendering. Document backward compatibility in schema description.

**Q: What if tests are flaky?**
A: Fix flakiness before marking as done. DoD requires reliable tests.

---

**Last Updated**: 2026-01-01
**Version**: 1.0.0
**Authority**: MANDATORY (NO EXCEPTIONS)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
