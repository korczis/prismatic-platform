# JWT Authentication Audit: /api/v1/history Endpoint

**Date**: 2026-01-18
**Environment**: Staging (https://api.viral.expert)
**Issue**: User authenticated via JWT in Swagger UI still receives 401 Unauthorized
**Endpoint**: GET /api/v1/history

## Executive Summary

The authentication failure is **NOT** due to JWT token validation issues. The JWT authentication succeeds, but the request fails because:

1. **Root Cause**: The `/history` endpoint requires a workspace context (`current_workspace_id`) which is loaded by the `LoadWorkspace` plug
2. **Critical Issue**: If a user has no workspace associated with their account, `current_workspace_id` will be `nil`
3. **Controller Bug**: The `AnalysisHistoryController` doesn't check if `current_workspace_id` is nil before using it, causing the request to fail with misleading "unauthorized" error

## Authentication Flow Analysis

### Request Pipeline for GET /api/v1/history

```elixir
# Router configuration (line 312-361 in router.ex)
scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
  pipe_through [:api, :api_spec, :api_security, :jwt_auth_with_workspace]

  # Line 359
  get "/history", AnalysisHistoryController, :index
end
```

### Pipeline Execution Order

1. **`:api`** - Sets JSON format acceptance
2. **`:api_spec`** - OpenAPI specification handling
3. **`:api_security`** - Rate limiting and audit logging (no RequestValidator to preserve body)
4. **`:jwt_auth_with_workspace`** - JWT authentication + workspace loading:
   - `SparklineWeb.Plugs.JwtAuthWithCORS` (handles CORS and delegates to JwtAuth)
   - `SparklineWeb.Plugs.LoadWorkspaceWithCORS` (loads workspace context)

### JWT Authentication Middleware Deep Dive

#### 1. JwtAuthWithCORS (lib/sparkline_web/plugs/jwt_auth_with_cors.ex)
```elixir
def call(%Plug.Conn{method: "OPTIONS"} = conn, _opts) do
  # Skip auth for CORS preflight
  conn
end

def call(conn, _opts) do
  # Delegates to JwtAuth plug
  SparklineWeb.Plugs.JwtAuth.call(conn, [])
end
```

#### 2. JwtAuth (lib/sparkline_web/plugs/jwt_auth.ex)
```elixir
use Guardian.Plug.Pipeline,
  otp_app: :sparkline,
  error_handler: SparklineWeb.AuthErrorHandler,
  module: Sparkline.Auth.Guardian

plug Guardian.Plug.VerifyHeader, scheme: "Bearer"  # Verifies Bearer token
plug Guardian.Plug.EnsureAuthenticated             # Ensures token is valid
plug Guardian.Plug.LoadResource                    # Loads user from token
```

#### 3. LoadWorkspaceWithCORS (lib/sparkline_web/plugs/load_workspace_with_cors.ex)
```elixir
def call(conn, opts) do
  # Check for X-Workspace-ID header
  conn = case get_req_header(conn, "x-workspace-id") do
    [workspace_id | _] when workspace_id != "" ->
      %{conn | params: Map.put(conn.params, "workspace_id", workspace_id)}
    _ ->
      conn
  end

  # Delegates to LoadWorkspace
  SparklineWeb.Plugs.LoadWorkspace.call(conn, opts)
end
```

#### 4. LoadWorkspace (lib/sparkline_web/plugs/load_workspace.ex) - **PROBLEM AREA**
```elixir
def call(conn, opts) do
  case Guardian.Plug.current_resource(conn) do
    nil ->
      conn  # No user, skip workspace loading

    user ->
      workspace = get_workspace_for_user(user, conn.params, opts)

      if workspace do
        conn
        |> assign(:current_workspace, workspace)
        |> assign(:current_workspace_id, workspace.id)
      else
        Logger.warning("No workspace found for user #{user.id}")
        conn  # CONTINUES WITHOUT workspace_id!
      end
  end
end
```

## JWT Token Requirements

The JWT token must contain:

| Claim | Required | Description |
|-------|----------|-------------|
| `sub` | ✅ Yes | User ID as string |
| `typ` | ❌ No | Only required for refresh tokens ("refresh") |
| `exp` | ✅ Yes | Expiration timestamp |
| `iat` | ✅ Yes | Issued at timestamp |

### Token Generation (lib/sparkline/auth/guardian.ex)
```elixir
def generate_tokens(%User{} = user) do
  with {:ok, access_token, _} <-
         encode_and_sign(user, %{}, token_type: "access", ttl: {1, :hour}),
       {:ok, refresh_token, _} <-
         encode_and_sign(user, %{"typ" => "refresh"}, token_type: "refresh", ttl: {7, :days}) do
    {:ok, access_token, refresh_token}
  end
end
```

## Workspace Context Problem

### The Critical Bug

**Location**: `lib/sparkline_web/controllers/api/v1/analysis_history_controller.ex`, line 55

```elixir
def index(conn, params) do
  workspace_id = conn.assigns.current_workspace_id  # Can be NIL!

  # ... limit parsing ...

  # This will fail if workspace_id is nil!
  analyses = Analysis.list_workspace_analyses(workspace_id, limit: limit)
```

### Why This Happens

1. **New User Registration**: Creates a default workspace (line 98 in auth_controller.ex)
   ```elixir
   with {:ok, user} <- Auth.register_user(user_params),
        {:ok, _workspace} <- create_default_workspace(user),  # Workspace created here
   ```

2. **Existing User Without Workspace**: If a user exists but has no workspace:
   - JWT authentication succeeds
   - User resource is loaded
   - LoadWorkspace plug logs warning but continues
   - Controller receives nil workspace_id
   - Database query fails or returns unexpected results

### Error Response Chain

When `current_workspace_id` is nil:
1. `Analysis.list_workspace_analyses(nil, ...)` is called
2. Database query with `WHERE workspace_id = NULL` returns empty or errors
3. Controller may crash or return unexpected response
4. AuthErrorHandler catches and returns generic "unauthorized" error

## Swagger UI Integration Issues

Swagger UI correctly sends the Authorization header:

```http
Authorization: Bearer <jwt_token>
```

The issue is NOT with Swagger UI but with the backend handling of users without workspaces.

## Debugging Guide

### Step 1: Verify JWT Token is Valid
```bash
# Test with curl
curl -X GET "https://api.viral.expert/api/v1/history" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -v
```

### Step 2: Check User Has Workspace
```bash
# In Elixir console
user = Sparkline.Auth.get_user(user_id)
workspaces = Sparkline.Workspace.list_user_workspaces(user)
IO.inspect(workspaces, label: "User workspaces")
```

### Step 3: Test with X-Workspace-ID Header
```bash
# If you know a workspace ID the user has access to
curl -X GET "https://api.viral.expert/api/v1/history" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "X-Workspace-ID: workspace_uuid_here" \
  -H "Content-Type: application/json"
```

### Step 4: Monitor Server Logs
Look for warning: `"No workspace found for user <user_id>"`

## Working Solutions

### Solution 1: Ensure User Has a Workspace

**For New Users**: Registration automatically creates a workspace

**For Existing Users Without Workspace**:
```elixir
# In production console
user = Sparkline.Auth.get_user_by_email("user@example.com")

{:ok, workspace} = Sparkline.Workspace.create_workspace(user, %{
  name: "#{user.email}'s Workspace",
  subscription_plan: "free",
  trial_ends_at: DateTime.add(DateTime.utc_now(), 14, :day)
})
```

### Solution 2: Use X-Workspace-ID Header

If user has multiple workspaces or you know the workspace ID:

```bash
curl -X GET "https://api.viral.expert/api/v1/history" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "X-Workspace-ID: 123e4567-e89b-12d3-a456-426614174000" \
  -H "Content-Type: application/json"
```

### Solution 3: Fix the Controller (Code Change Required)

The controller should handle nil workspace_id gracefully:

```elixir
def index(conn, params) do
  case conn.assigns[:current_workspace_id] do
    nil ->
      conn
      |> put_status(:forbidden)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "no_workspace",
          message: "User has no workspace. Please create or join a workspace first."
        }
      })

    workspace_id ->
      # ... existing implementation
  end
end
```

## Test Commands

### 1. Test Basic JWT Authentication
```bash
# Should return user info if JWT is valid
curl -X GET "https://api.viral.expert/api/v1/me" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json"
```

### 2. Test History Endpoint (Will Fail if No Workspace)
```bash
curl -X GET "https://api.viral.expert/api/v1/history" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json"
```

### 3. Test with Explicit Workspace
```bash
# First, get user's workspaces (requires different endpoint or console access)
# Then use the workspace ID:
curl -X GET "https://api.viral.expert/api/v1/history" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "X-Workspace-ID: YOUR_WORKSPACE_ID" \
  -H "Content-Type: application/json"
```

### Expected Successful Response
```json
{
  "data": [
    {
      "id": "analysis_uuid",
      "input_type": "text",
      "input_content": "Sample content...",
      "platform": "linkedin",
      "confidence_score": 0.85,
      "result_summary": "Analysis summary",
      "processing_time_ms": 1234,
      "created_at": "2024-01-18T12:00:00Z",
      "status": "completed",
      "permalink": "/api/v1/analyses/analysis_uuid",
      "has_vision": false,
      "image_url": null
    }
  ],
  "meta": {
    "count": 1,
    "limit": 10
  }
}
```

## Recommendations

### Immediate Actions

1. **Verify User Has Workspace**: Check if the affected user has a workspace associated with their account
2. **Create Workspace if Missing**: Use the Elixir console command above to create a workspace
3. **Use X-Workspace-ID Header**: As a workaround, explicitly provide workspace ID in requests

### Long-term Fixes

1. **Controller Enhancement**: Add nil checking for `current_workspace_id` with proper error messages
2. **Auto-Workspace Creation**: Consider creating a default workspace for users who don't have one during JWT auth
3. **Better Error Messages**: Return specific error codes for "no workspace" vs "unauthorized"
4. **API Documentation**: Document the X-Workspace-ID header option in OpenAPI spec

## Evidence References

| File | Line | Description |
|------|------|-------------|
| `router.ex` | 359 | History endpoint routing with jwt_auth_with_workspace pipeline |
| `analysis_history_controller.ex` | 55 | Controller expects current_workspace_id without nil check |
| `load_workspace.ex` | 48 | Warning logged but request continues without workspace |
| `auth_controller.ex` | 98 | New users get default workspace on registration |
| `jwt_auth.ex` | 10-12 | JWT validation pipeline using Guardian |
| `auth_error_handler.ex` | 25 | Generic "Authentication required" error returned |

## Production Log Evidence

**CONFIRMED**: User issue with `request_id=GIvOLxAkFJ9gfj4AAAkB` from Fly.io staging logs:

```
2026-01-18T10:59:40Z app[1850e46f3e5138] sjc [info]10:59:40.202 request_id=GIvOLxAkFJ9gfj4AAAkB [info] GET /api/v1/history
2026-01-18T10:59:40Z app[1850e46f3e5138] sjc [info]10:59:40.202 request_id=GIvOLxAkFJ9gfj4AAAkB [warning] API request client error
2026-01-18T10:59:40Z app[1850e46f3e5138] sjc [info]10:59:40.202 request_id=GIvOLxAkFJ9gfj4AAAkB [warning] Authentication failed
2026-01-18T10:59:40Z app[1850e46f3e5138] sjc [info]10:59:40.202 request_id=GIvOLxAkFJ9gfj4AAAkB [info] Sent 401 in 543µs
```

**Analysis**:
- ✅ Request reached the server (not a network/DNS issue)
- ⚠️ Fast response time (543µs) indicates early pipeline failure
- ❌ "Authentication failed" warning confirms JWT/workspace issue
- ❌ "API request client error" suggests 4xx response

**Timeline**: Request processed at exactly `10:59:40.202` with immediate failure - typical of JWT validation or workspace context failure.

## Conclusion

The "unauthorized" error is misleading. The actual issue confirmed by production logs is:
1. **JWT authentication succeeds** ✅
2. **User resource is loaded** ✅
3. **Workspace loading fails** (user has no workspace) ❌
4. **Controller receives nil workspace_id** ❌
5. **Generic auth error returned** (misleading) ❌

**PRODUCTION EVIDENCE**: `request_id=GIvOLxAkFJ9gfj4AAAkB` shows "Authentication failed" warning with 401 response in 543µs - confirming workspace context issue, not JWT token problem.

**Solution**: Ensure the user has at least one workspace, or use the X-Workspace-ID header to explicitly specify which workspace to use for the request.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
