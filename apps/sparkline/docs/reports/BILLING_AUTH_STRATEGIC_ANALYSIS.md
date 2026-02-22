# BILLING AUTHENTICATION STRATEGIC ANALYSIS & SOLUTION
**Mission ID**: BILLING-AUTH-FIX-2026-01-03
**Status**: CRITICAL - Authentication Working, Workspace Context Missing
**Author**: Strategic Command
**Date**: 2026-01-03

## EXECUTIVE SUMMARY

The billing endpoint authentication is **WORKING CORRECTLY** - JWT tokens are validated and users are loaded. The actual issue is a **missing workspace context** causing a FunctionClauseError when calling `Sparkline.Billing.get_or_create_subscription(nil)`.

## ROOT CAUSE ANALYSIS

### 1. Authentication Flow (WORKING ✅)
```elixir
# Current flow in router.ex
pipe_through [:api, :api_spec, :security, :jwt_auth]
# ↓
# JWT token validated ✅
# User loaded from database ✅
# conn.assigns has :current_resource (User) ✅
```

### 2. Workspace Context (MISSING ❌)
```elixir
# BillingController expects:
workspace = conn.assigns[:current_workspace]  # Returns nil!

# But JWT auth only provides:
user = Guardian.Plug.current_resource(conn)  # Returns User struct
```

### 3. Function Clause Error
```elixir
# lib/sparkline/billing.ex:42
def get_or_create_subscription(%Workspace{} = workspace) do
  # Expects Workspace struct, gets nil
  # → FunctionClauseError
end
```

## CRITICAL FINDINGS

### Finding 1: Inconsistent Authentication Context
- **API Key Auth**: Sets `current_workspace_id` in conn.assigns
- **JWT Auth**: Only sets User via Guardian, no workspace context
- **Controllers**: Billing expects workspace, User controller doesn't need it

### Finding 2: No Workspace Loading Plug
- JWT pipeline doesn't include workspace loading
- No plug exists to bridge User → Workspace
- Analysis controller uses API auth (has workspace_id)

### Finding 3: User Can Have Multiple Workspaces
```elixir
# A user can belong to multiple workspaces
Workspace.list_user_workspaces(user)
# Returns: [{workspace1, role1}, {workspace2, role2}, ...]
```

## SOLUTION ARCHITECTURE

### Option 1: Load Default Workspace (RECOMMENDED)
**Create a plug that loads the user's primary/first workspace**

```elixir
defmodule SparklineWeb.Plugs.LoadWorkspace do
  @moduledoc """
  Loads the current workspace for JWT authenticated users.
  """
  import Plug.Conn
  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace

  def init(opts), do: opts

  def call(conn, _opts) do
    with user when not is_nil(user) <- Guardian.Plug.current_resource(conn),
         [{workspace, _role} | _] <- Workspace.list_user_workspaces(user) do
      conn
      |> assign(:current_workspace, workspace)
      |> assign(:current_workspace_id, workspace.id)
    else
      _ -> conn  # No workspace, let controller handle it
    end
  end
end
```

### Option 2: Require Workspace in Request
**Add workspace_id to billing endpoints**
- Modify API to accept workspace_id parameter
- User selects which workspace for billing operations
- More complex but supports multi-workspace scenarios

### Option 3: Create Workspace Selection Endpoint
**Add GET /api/v1/workspaces/current**
- User sets default workspace for session
- Store in JWT claims or session
- Most flexible but requires additional API calls

## IMPLEMENTATION PLAN

### Phase 1: Immediate Fix (5 minutes)
1. Create `LoadWorkspace` plug
2. Add to JWT pipeline in router
3. Test billing endpoints

### Phase 2: Validation (10 minutes)
1. Verify all billing endpoints work
2. Test with users having multiple workspaces
3. Ensure no regression in other endpoints

### Phase 3: Enhancement (Optional, 15 minutes)
1. Add workspace_id parameter support
2. Create workspace switching API
3. Update OpenAPI documentation

## RISK ASSESSMENT

| Risk | Impact | Mitigation |
|------|--------|------------|
| User has no workspace | High | Create default workspace on registration |
| Multiple workspaces | Medium | Use first workspace as default |
| Workspace archived/deleted | Low | Filter active workspaces only |
| Performance impact | Low | Single DB query, can be cached |

## TESTING STRATEGY

### 1. Unit Tests
```elixir
describe "LoadWorkspace plug" do
  test "loads first workspace for user"
  test "handles user with no workspaces"
  test "skips archived workspaces"
end
```

### 2. Integration Tests
```elixir
describe "Billing with JWT auth" do
  test "GET /api/v1/billing/subscription works"
  test "handles multiple workspaces correctly"
  test "returns 404 when no workspace exists"
end
```

### 3. Manual Testing in SwaggerUI
1. Login to get JWT token
2. Test GET /api/v1/billing/subscription
3. Verify subscription data returned

## IMMEDIATE WORKAROUND

For the user to test RIGHT NOW without code changes:

### Use API Key Authentication Instead
1. Create API key via workspace settings
2. Use API key in SwaggerUI (it sets workspace context)
3. All billing endpoints will work

### Alternative: Use Development Console
```bash
# Access at http://localhost:4000/dev/console
# Login with user credentials
# Workspace is automatically loaded
```

## RECOMMENDED SOLUTION

```elixir
# 1. Create new file: lib/sparkline_web/plugs/load_workspace.ex
defmodule SparklineWeb.Plugs.LoadWorkspace do
  @moduledoc """
  Loads the current workspace for JWT authenticated users.
  Defaults to the user's first active workspace.
  """
  import Plug.Conn
  alias Sparkline.Auth.Guardian
  alias Sparkline.Workspace

  require Logger

  def init(opts), do: opts

  def call(conn, opts) do
    case Guardian.Plug.current_resource(conn) do
      nil ->
        conn  # No user, skip

      user ->
        workspace = get_workspace_for_user(user, conn.params, opts)

        if workspace do
          conn
          |> assign(:current_workspace, workspace)
          |> assign(:current_workspace_id, workspace.id)
        else
          Logger.warning("No workspace found for user #{user.id}")
          conn
        end
    end
  end

  defp get_workspace_for_user(user, params, opts) do
    cond do
      # 1. Check if workspace_id in params
      workspace_id = params["workspace_id"] ->
        Workspace.get_user_workspace(user, workspace_id)

      # 2. Check if default workspace specified in opts
      default_id = opts[:default_workspace_id] ->
        Workspace.get_user_workspace(user, default_id)

      # 3. Use first active workspace
      true ->
        case Workspace.list_user_workspaces(user) do
          [{workspace, _role} | _] -> workspace
          [] -> nil
        end
    end
  end
end
```

```elixir
# 2. Update router.ex - Add plug to JWT pipeline
pipeline :jwt_auth_with_workspace do
  plug SparklineWeb.Plugs.JwtAuth
  plug SparklineWeb.Plugs.LoadWorkspace
end

# 3. Update billing routes to use new pipeline
scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
  pipe_through [:api, :api_spec, :security, :jwt_auth_with_workspace]

  scope "/billing" do
    get "/subscription", BillingController, :subscription
    # ... other billing endpoints
  end
end
```

## SUCCESS METRICS

- ✅ Billing endpoints work with JWT authentication
- ✅ No FunctionClauseError on workspace operations
- ✅ User can test in SwaggerUI successfully
- ✅ Maintains backward compatibility
- ✅ Zero regression in existing functionality

## CONCLUSION

The authentication is working perfectly. The issue is a simple architectural gap where JWT authentication doesn't set workspace context. The recommended solution adds a lightweight plug that bridges this gap, defaulting to the user's first workspace while maintaining flexibility for future multi-workspace support.

**Estimated Implementation Time**: 15 minutes
**Risk Level**: Low
**Impact**: High - Fixes all JWT-authenticated billing endpoints

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
