# AUTH FORENSIC AUDIT REPORT

## Executive Summary

**ROOT CAUSE IDENTIFIED**: Both endpoints require a valid JWT token, not just any test token. The 401 error occurs because "Bearer test-token" is not a valid JWT that can be verified by Guardian.

## Authentication Requirements Mapping

### 1. POST /api/v1/analyze_jwt

**File**: `/lib/sparkline_web/router.ex` (Line 307)
**Pipeline**: `:jwt_auth` (Line 295)
```elixir
pipe_through [:api, :api_spec, :api_security, :jwt_auth]
```

**Required Headers**:
- `Authorization: Bearer <VALID_JWT_TOKEN>` - JWT must be signed by Guardian
- `X-Workspace-ID: <workspace-uuid>` - Required, validated in controller

**Controller Action**: `AnalysisController.create_jwt` (Lines 381-426)
```elixir
def create_jwt(conn, params) do
  user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

  with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
       {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
       {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id) do
    # ... proceed with analysis
  end
end
```

### 2. GET /api/v1/analyses/:id

**File**: `/lib/sparkline_web/router.ex` (Line 308)
**Pipeline**: SAME as POST - `:jwt_auth` (Line 295)
```elixir
pipe_through [:api, :api_spec, :api_security, :jwt_auth]
```

**Required Headers**:
- `Authorization: Bearer <VALID_JWT_TOKEN>` - JWT must be signed by Guardian
- `X-Workspace-ID: <workspace-uuid>` - Required, validated in controller

**Controller Action**: `AnalysisController.show_jwt` (Lines 488-534)
```elixir
def show_jwt(conn, %{"id" => id}) do
  user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

  with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
       {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
       {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id),
       # ... retrieve analysis
end
```

## JWT Authentication Pipeline

**File**: `/lib/sparkline_web/plugs/jwt_auth.ex` (Lines 1-14)
```elixir
defmodule SparklineWeb.Plugs.JwtAuth do
  use Guardian.Plug.Pipeline,
    otp_app: :sparkline,
    error_handler: SparklineWeb.AuthErrorHandler,
    module: Sparkline.Auth.Guardian

  plug Guardian.Plug.VerifyHeader, scheme: "Bearer"
  plug Guardian.Plug.EnsureAuthenticated
  plug Guardian.Plug.LoadResource
end
```

**Authentication Flow**:
1. `Guardian.Plug.VerifyHeader` - Extracts and verifies JWT from Bearer token
2. `Guardian.Plug.EnsureAuthenticated` - Ensures token is valid
3. `Guardian.Plug.LoadResource` - Loads the user from the token

## Error Response

**File**: `/lib/sparkline_web/auth_error_handler.ex` (Lines 20-42)
```elixir
def auth_error(conn, {type, _reason}, _opts) do
  {error_code, error_message} =
    case type do
      :unauthenticated -> {"unauthorized", "Authentication required"}
      :invalid_token -> {"invalid_token", "Invalid or expired token"}
      :no_resource_found -> {"unauthorized", "Authentication required"}
      _ -> {"unauthorized", "Authentication required"}
    end
```

**Test Request Result**:
```bash
curl -X GET http://localhost:4000/api/v1/analyses/test-id \
  -H "Authorization: Bearer test-token" \
  -H "X-Workspace-ID: test-workspace"

Response: 401 Unauthorized
{"error":{"code":"invalid_token","message":"Invalid or expired token"}}
```

## Why POST Works But GET Returns 401?

**ANSWER: They BOTH use the exact same authentication pipeline!**

The issue is NOT that they have different auth requirements. Both endpoints:
1. Use the SAME router scope (Lines 294-309)
2. Use the SAME pipeline `:jwt_auth`
3. Require the SAME headers (JWT + X-Workspace-ID)
4. Use the SAME validation logic in controller

The 401 error occurs because "test-token" is not a valid JWT that Guardian can verify.

## Valid JWT Token Generation

From test file `/test/sparkline_web/controllers/api/v1/jwt_analysis_test.exs`:
```elixir
# Generate valid JWT for a user
user = user_fixture()
workspace = workspace_fixture(user)
{:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

# Use the token in requests
conn
|> put_req_header("authorization", "Bearer #{token}")
|> put_req_header("x-workspace-id", workspace.id)
|> post("/api/v1/analyze_jwt", %{content: "Test"})
```

## Minimal Fix Options

### Option A: Generate Valid JWT for Testing
```elixir
# In IEx console
user = Sparkline.Repo.get(Sparkline.Auth.User, user_id)
{:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)
IO.puts("Bearer #{token}")
```

### Option B: Create Test Endpoint (Dev Only)
```elixir
# Add to router.ex in dev scope
if Application.compile_env(:sparkline, :dev_routes) do
  scope "/api/v1/dev", SparklineWeb.Api.V1.Dev do
    pipe_through [:api, :api_spec]

    # Generate test JWT
    post "/generate_test_jwt", DevController, :generate_test_jwt
  end
end
```

### Option C: Smoke Test Endpoint
Create a single endpoint that combines both operations:
```elixir
def smoke_test(conn, params) do
  # 1. Create analysis
  # 2. Wait for completion
  # 3. Return both create and retrieve responses
end
```

## Conclusion

Both endpoints have **IDENTICAL** authentication requirements:
1. Valid JWT token signed by Guardian (not just any string)
2. X-Workspace-ID header with valid UUID
3. User must be member of the workspace

The 401 error is caused by using an invalid test token ("test-token") instead of a properly signed JWT from Guardian.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
