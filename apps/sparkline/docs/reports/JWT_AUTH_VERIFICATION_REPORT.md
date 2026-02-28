# JWT Authentication Verification Report

## ✅ FINDINGS CONFIRMED

### Both endpoints require IDENTICAL authentication:

1. **POST /api/v1/analyze_jwt** and **GET /api/v1/analyses/:id** use the SAME authentication pipeline
2. Both require a valid JWT token signed by Guardian (not just any string like "test-token")
3. Both require the X-Workspace-ID header
4. User must be a member of the specified workspace

## Test Results

### Test 1: Invalid Token Returns 401
```bash
curl -X GET http://localhost:4000/api/v1/analyses/test-id \
  -H "Authorization: Bearer test-token" \
  -H "X-Workspace-ID: <valid-workspace-id>"

Response: 401 Unauthorized
{"error":{"code":"invalid_token","message":"Invalid or expired token"}}
```

### Test 2: Valid JWT Works for POST
```bash
curl -X POST "http://localhost:4000/api/v1/analyze_jwt?wait=false" \
  -H "Authorization: Bearer <VALID_JWT>" \
  -H "X-Workspace-ID: <workspace-id>" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content"}'

Response: 202 Accepted
{"data":{"id":"<analysis-id>","status":"pending","permalink":"/api/v1/analyses/<analysis-id>"}}
```

### Test 3: Valid JWT Works for GET
```bash
curl -X GET http://localhost:4000/api/v1/analyses/<analysis-id> \
  -H "Authorization: Bearer <VALID_JWT>" \
  -H "X-Workspace-ID: <workspace-id>"

Response: 200 OK
{"data":{"id":"<analysis-id>","status":"completed","result":{...}}}
```

## Technical Details

### Router Configuration (router.ex)
Both endpoints are in the SAME scope with identical pipeline:
```elixir
# Lines 294-309
scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
  pipe_through [:api, :api_spec, :api_security, :jwt_auth]

  # JWT-based analysis endpoints
  post "/analyze_jwt", AnalysisController, :create_jwt
  get "/analyses/:id", AnalysisController, :show_jwt
end
```

### JWT Authentication Pipeline (jwt_auth.ex)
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

### Controller Authentication (analysis_controller.ex)
Both actions use identical authentication flow:

**create_jwt** (Lines 381-426):
```elixir
def create_jwt(conn, params) do
  user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

  with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
       {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
       {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id) do
    # ... proceed
  end
end
```

**show_jwt** (Lines 488-534):
```elixir
def show_jwt(conn, %{"id" => id}) do
  user = Sparkline.Auth.Guardian.Plug.current_resource(conn)

  with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
       {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
       {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id),
       # ... retrieve analysis
end
```

## Why "test-token" Fails

The string "test-token" is NOT a valid JWT that Guardian can verify. Guardian performs:
1. JWT signature verification
2. Claims extraction
3. Expiration checking
4. User loading from the token's subject claim

A valid JWT looks like:
```
***REMOVED***
```

## How to Generate Valid JWT for Testing

### Option 1: Via Elixir Script
```elixir
# scripts/generate_jwt.exs
alias Sparkline.Auth
alias Sparkline.Auth.Guardian
alias Sparkline.Workspace

# Create test user
{:ok, user} = Auth.register_user(%{
  email: "test@example.com",
  password: "Test123!",
  password_confirmation: "Test123!"
})

# Create workspace
{:ok, workspace} = Workspace.create_workspace(user, %{
  name: "Test Workspace",
  slug: "test-workspace"
})

# Generate JWT
{:ok, jwt_token, _} = Guardian.encode_and_sign(user)

IO.puts("JWT_TOKEN=#{jwt_token}")
IO.puts("WORKSPACE_ID=#{workspace.id}")
```

### Option 2: Via API
```bash
# 1. Register user
curl -X POST http://localhost:4000/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"Test123!","password_confirmation":"Test123!"}'

# 2. Login to get JWT
curl -X POST http://localhost:4000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"Test123!"}'

# Response includes:
# {"data":{"access_token":"<JWT>","user":{"default_workspace_id":"<workspace-id>"}}}
```

## Conclusion

✅ **CONFIRMED**: Both endpoints have identical authentication requirements
✅ **ROOT CAUSE**: "test-token" is not a valid JWT signed by Guardian
✅ **SOLUTION**: Use a properly generated JWT token from Guardian

The 401 error is expected behavior when using invalid tokens. Both endpoints correctly validate:
1. JWT signature and claims
2. User existence
3. Workspace membership
4. Required headers

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
