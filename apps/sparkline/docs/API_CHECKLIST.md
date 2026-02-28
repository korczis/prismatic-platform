# REST API Development Checklist

**Status**: MANDATORY for all REST endpoints
**Authority**: Enforced by CI, PR reviews, and pre-commit hooks
**Scope**: Every endpoint under `/api/*` (existing or new)

---

## Purpose

This checklist ensures **every REST endpoint** delivers:
- **Typed inputs/outputs** (OpenApiSpex schemas)
- **Complete documentation** (OpenAPI spec)
- **Contract validation** (ExUnit tests)
- **Real data** (no placeholders)

**If ANY checkbox is unchecked → endpoint is NOT production-ready.**

---

## Checklist: REST Endpoint Requirements

For **EVERY REST endpoint** (existing or new), ALL items MUST be checked:

### 1️⃣ Routing & Authorization

- [ ] **Endpoint is under `/api/*`** (versioned API path)
- [ ] **HTTP method matches intent** (GET/POST/PUT/PATCH/DELETE)
- [ ] **Auth requirement is explicit**:
  - Public (no auth)
  - JWT (requires valid access token)
  - API Key (requires valid API key)
  - Role-based (requires specific permissions)
- [ ] **Route is documented in router** with clear comment

---

### 2️⃣ OpenAPI Declaration (NON-OPTIONAL)

- [ ] **Controller has `use OpenApiSpex.ControllerSpecs`**
- [ ] **Every action has `operation/2` declaration**:
  ```elixir
  @doc """
  GET /api/v1/analyses/:id
  """
  use OpenApiSpex.ControllerSpecs

  operation :show,
    summary: "Get analysis result",
    parameters: [
      id: [in: :path, type: :string, format: :uuid, required: true]
    ],
    responses: [
      ok: {"Analysis found", "application/json", AnalysisResponse},
      not_found: {"Analysis not found", "application/json", ErrorResponse}
    ]

  def show(conn, %{"id" => id}) do
    # implementation
  end
  ```

- [ ] **Path params are typed** (`:path` location, type specified)
- [ ] **Query params are typed** (`:query` location, optional/required explicit)
- [ ] **Request body schema exists** (if endpoint accepts body)
- [ ] **Response schemas exist for ALL status codes**:
  - Success: `200`, `201`, `202`, `204`
  - Client errors: `400`, `401`, `403`, `404`, `422`
  - Server errors: `500`

---

### 3️⃣ Input Typing (Request Schemas)

- [ ] **All inputs are defined in OpenApiSpex schemas** (no silent params)
- [ ] **Enums used where applicable**:
  ```elixir
  platform: %Schema{
    type: :string,
    enum: ["x", "linkedin", "instagram", "tiktok", "threads"]
  }
  ```
- [ ] **Required vs optional is explicit**:
  ```elixir
  required: [:content, :platform]
  properties: %{
    content: %Schema{type: :string, minLength: 1},
    platform: %Schema{type: :string, enum: [...]},
    metadata: %Schema{type: :object}  # optional
  }
  ```
- [ ] **Validation constraints specified** (`minLength`, `maxLength`, `minimum`, `maximum`, `pattern`)
- [ ] **Field descriptions are clear** (for non-developers using Swagger UI)

---

### 4️⃣ Output Contract (Response Schemas)

- [ ] **Response returns REAL computed data** (not placeholders like `null`, `"TODO"`, `%{}`)
- [ ] **JSON-safe only**:
  - String keys (NOT atom keys)
  - No Elixir structs in output
  - No tuples/atoms exposed to API
- [ ] **Response structure matches schema exactly**
- [ ] **Semantics documented in schema descriptions**:
  ```elixir
  confidence_score: %Schema{
    type: :number,
    minimum: 0.0,
    maximum: 1.0,
    description: "Overall confidence (0.0=low, 1.0=high)"
  }
  ```
- [ ] **Nested objects have schemas** (not `additionalProperties: true` unless intentional)

---

### 5️⃣ CORE Analysis Rule (Analysis Endpoints Only)

**For ANY endpoint returning analysis results:**

- [ ] **`analysis_type == "core"` enforced** (LITE is internal-only)
- [ ] **No mode switching exposed** (API always uses CORE)
- [ ] **`platform_intelligence` included in response**:
  ```json
  {
    "platform_intelligence": {
      "platform": "x",
      "optimal_platform": "linkedin",
      "decision_gates_available": true,
      "platform_gates_mode": "decision_gates",
      "decision_gates_summary": {
        "best_platform": "linkedin",
        "best_platform_probability": 0.85,
        "viral_potential_detected": true
      },
      "decision_gates": { /* non-empty map */ }
    }
  }
  ```
- [ ] **`decision_gates_available == true`** (MUST be true in CORE)
- [ ] **`platform_gates_mode == "decision_gates"`**
- [ ] **`decision_gates` is NON-EMPTY map**
- [ ] **`decision_gates_summary.best_platform` is NOT NULL**
- [ ] **All gate types are JSON-normalized** (string values, not atoms)

---

### 6️⃣ Backward Compatibility

- [ ] **Legacy data handled safely** (old records without new fields)
- [ ] **Missing optional fields degrade gracefully** (use defaults or `nil`)
- [ ] **API version clearly communicated** (e.g., `/api/v1/*`)
- [ ] **Breaking changes trigger new version** (`/api/v2/*`)

---

### 7️⃣ Error Handling

- [ ] **Structured error responses**:
  ```json
  {
    "error": {
      "code": "invalid_content",
      "message": "Content field is required",
      "details": "Provide content between 1-10,000 characters"
    }
  }
  ```
- [ ] **Error responses are schema-validated** (ErrorResponse schema exists)
- [ ] **Appropriate HTTP status codes** (400 for validation, 401 for auth, 404 for not found, etc.)
- [ ] **No sensitive data in error messages** (no stack traces, internal paths, etc.)

---

### 8️⃣ Testing Requirements

- [ ] **Controller test exists** (`test/sparkline_web/controllers/api/v1/*_test.exs`)
- [ ] **Contract test validates OpenAPI conformance**:
  ```elixir
  test "POST /api/v1/analyze returns valid schema", %{conn: conn} do
    response = post(conn, "/api/v1/analyze", %{content: "test"})
    assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)
  end
  ```
- [ ] **All success paths tested** (200/201 responses)
- [ ] **All error paths tested** (400/401/404/422 responses)
- [ ] **Edge cases covered** (empty input, invalid types, boundary values)

---

### 9️⃣ Documentation

- [ ] **Endpoint documented in OpenAPI spec** (appears in `/api/openapi` JSON)
- [ ] **Swagger UI renders correctly** (visit `/api/swaggerui`)
- [ ] **Example requests/responses provided** (in schema `example` fields)
- [ ] **Authentication requirements documented** (security schemes in spec)

---

### 🔟 CI/CD Integration

- [ ] **Spec compiles without errors** (`mix openapi.spec.json`)
- [ ] **All tests pass** (`mix test`)
- [ ] **No compilation warnings** (`mix compile --warnings-as-errors`)
- [ ] **Credo checks pass** (`mix credo --strict`)

---

## Usage: PR Review Process

**Before approving any PR that adds/modifies a REST endpoint:**

1. **Reviewer opens this checklist**
2. **For each endpoint in the PR**, verify ALL checkboxes
3. **If ANY checkbox is unchecked**:
   - Request changes
   - Link to this checklist
   - Specify which items are missing
4. **Only approve when ALL items checked**

---

## Usage: Developer Workflow

**Before submitting PR with new/modified endpoint:**

1. **Copy this checklist into PR description**
2. **Check off each item as you complete it**
3. **Attach proof**:
   - Screenshot of Swagger UI
   - Test output showing contract validation
4. **Self-review before requesting review**

---

## Enforcement

This checklist is **MANDATORY** and enforced by:

1. **CI Gate**: Automated checks fail if:
   - Route exists without `operation/2`
   - Schema referenced but not defined
   - OpenAPI spec fails to compile
   - Contract tests missing or failing

2. **PR Review**: PRs are **auto-rejected** if:
   - Checklist not completed
   - Any checkbox unchecked
   - No contract tests included

3. **Pre-commit Hook**: Local validation before commit

---

## Examples

### ✅ GOOD: Complete Endpoint

```elixir
# Controller
defmodule SparklineWeb.Api.V1.AnalysisController do
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias SparklineWeb.Schemas.AnalysisApi

  operation :create,
    summary: "Create new analysis",
    request_body: {"Analysis parameters", "application/json", AnalysisApi.CreateRequest},
    responses: [
      accepted: {"Analysis accepted", "application/json", AnalysisApi.AnalysisResponse},
      unauthorized: {"Invalid API key", "application/json", ErrorResponse},
      unprocessable_entity: {"Invalid parameters", "application/json", ErrorResponse}
    ]

  def create(conn, params) do
    # implementation with CORE mode enforced
  end
end

# Test
test "POST /api/v1/analyze validates schema" do
  response = post(conn, "/api/v1/analyze", %{content: "test"})
  assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)
  assert response.data.platform_intelligence.decision_gates_available == true
end
```

### ❌ BAD: Incomplete Endpoint

```elixir
# Missing OpenApiSpex
def create(conn, params) do
  # No operation/2 declaration
  # No schema validation
  # No contract tests
end
```

---

## Questions?

- **What if I'm unsure about a schema design?** → Ask in PR, reference existing schemas
- **What if legacy data doesn't have new fields?** → Use safe defaults, document in schema
- **What if the endpoint is internal-only?** → Still requires OpenAPI (helps with API evolution)

---

**Last Updated**: 2026-01-01
**Version**: 1.0.0
**Authority**: MANDATORY (NO EXCEPTIONS)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
