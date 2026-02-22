# History Endpoint Backend Infrastructure Audit

Date: 2026-01-18
Commit SHA: 56fe003f348bd21c8addd9a589703b418c8425a1
Auditor: Claude Code (backend-performance-engineer)

## 1) Executive Summary (Non-Technical)

- **What's failing**: The history endpoint (`/api/v1/history`) may return 500 errors or empty responses when JWT authentication doesn't properly load workspace context
- **Most likely root cause**: Missing nil-check for workspace_id assignment when user authentication fails or no workspace is loaded
- **Secondary contributing causes**:
  1. Async analysis processing means UUIDs are generated asynchronously, potentially causing temporary "UUID missing" errors
  2. The LoadWorkspace plug may silently fail to assign workspace_id without proper error handling
- **What is CONFIRMED vs UNPROVEN**:
  - CONFIRMED: History endpoint relies on `conn.assigns.current_workspace_id` being set (line 55)
  - CONFIRMED: LoadWorkspace plug can fail silently without assigning workspace (lines 48-50)
  - UNPROVEN: Whether JWT authentication itself is failing (would need runtime logs)

## 2) Request Flow Mapping

**Complete flow from HTTP request to response:**

```
HTTP Request → Router (line 359) → Pipelines → Controller → Database → Response
```

**Detailed trace with evidence:**

1. **Router Entry** (`lib/sparkline_web/router.ex`, lines 358-360):
   ```elixir
   # Analysis history endpoints (JWT auth with workspace context)
   get "/history", AnalysisHistoryController, :index
   delete "/history/:id", AnalysisHistoryController, :delete
   ```

2. **Pipeline Configuration** (`lib/sparkline_web/router.ex`, lines 313-314):
   ```elixir
   pipe_through [:api, :api_spec, :api_security, :jwt_auth_with_workspace]
   ```

3. **JWT Auth Pipeline** (`lib/sparkline_web/router.ex`, lines 120-123):
   ```elixir
   pipeline :jwt_auth_with_workspace do
     plug SparklineWeb.Plugs.JwtAuthWithCORS
     plug SparklineWeb.Plugs.LoadWorkspaceWithCORS
   end
   ```

4. **Controller Execution** (`lib/sparkline_web/controllers/api/v1/analysis_history_controller.ex`, line 55):
   ```elixir
   workspace_id = conn.assigns.current_workspace_id
   ```

## 3) Authentication Chain Analysis

**JWT Authentication Flow:**

1. **JwtAuthWithCORS Plug** (`lib/sparkline_web/plugs/jwt_auth_with_cors.ex`, lines 24-25):
   ```elixir
   def call(conn, _opts) do
     # For all other methods, apply JWT authentication pipeline
     SparklineWeb.Plugs.JwtAuth.call(conn, [])
   end
   ```

2. **JwtAuth Plug** (`lib/sparkline_web/plugs/jwt_auth.ex`, lines 5-13):
   ```elixir
   use Guardian.Plug.Pipeline,
     otp_app: :sparkline,
     error_handler: SparklineWeb.AuthErrorHandler,
     module: Sparkline.Auth.Guardian

   plug Guardian.Plug.VerifyHeader, scheme: "Bearer"
   plug Guardian.Plug.EnsureAuthenticated
   plug Guardian.Plug.LoadResource
   ```

3. **Guardian Resource Loading** (`lib/sparkline/auth/guardian.ex`, lines 20-24):
   ```elixir
   def resource_from_claims(%{"sub" => id}) do
     case Auth.get_user(id) do
       nil -> {:error, :resource_not_found}
       user -> {:ok, user}
     end
   end
   ```

**CRITICAL FINDING**: When JWT authentication fails, `Guardian.Plug.current_resource(conn)` returns `nil`, but this is NOT checked in the history controller.

## 4) Workspace Loading Logic

**LoadWorkspaceWithCORS Plug** (`lib/sparkline_web/plugs/load_workspace_with_cors.ex`, lines 20-33):
```elixir
def call(conn, opts) do
  # Check for X-Workspace-ID header and add to params if present
  conn =
    case get_req_header(conn, "x-workspace-id") do
      [workspace_id | _] when workspace_id != "" ->
        # Add the header value to params so LoadWorkspace can use it
        %{conn | params: Map.put(conn.params, "workspace_id", workspace_id)}
      _ ->
        conn
    end

  # Load workspace with potentially updated params
  SparklineWeb.Plugs.LoadWorkspace.call(conn, opts)
end
```

**LoadWorkspace Plug** (`lib/sparkline_web/plugs/load_workspace.ex`, lines 34-51):
```elixir
def call(conn, opts) do
  case Guardian.Plug.current_resource(conn) do
    nil ->
      # No authenticated user, skip workspace loading
      conn

    user ->
      workspace = get_workspace_for_user(user, conn.params, opts)

      if workspace do
        conn
        |> assign(:current_workspace, workspace)
        |> assign(:current_workspace_id, workspace.id)
      else
        Logger.warning("No workspace found for user #{user.id}")
        conn  # <-- CRITICAL: Returns conn WITHOUT workspace_id assigned!
      end
  end
end
```

**CRITICAL FINDING**: If no workspace is found, the plug logs a warning but continues WITHOUT setting `current_workspace_id`.

## 5) Database Query Analysis

**list_workspace_analyses Function** (`lib/sparkline/analysis.ex`, lines 267-287):
```elixir
def list_workspace_analyses(workspace_id, opts \\ []) do
  limit =
    opts
    |> Keyword.get(:limit, 10)
    |> max(1)
    |> min(100)

  query =
    from a in Analysis,
      where: a.workspace_id == ^workspace_id,
      where: is_nil(a.archived_at),
      order_by: [desc: a.inserted_at],
      limit: ^limit,
      select: %{
        id: a.id,
        input_type: a.input_type,
        input_content: a.input_content,
        platform: fragment("?->'platform'", a.input_metadata),
        confidence_score: a.confidence_score,
        result_summary: a.result_summary,
        processing_time_ms: a.processing_time_ms,
```

**Database Schema** (`priv/repo/migrations/20251229164303_create_analyses.exs`, lines 6-8):
```elixir
create table(:analyses, primary_key: false) do
  add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
  add :workspace_id, references(:workspaces, type: :uuid, on_delete: :delete_all), null: false
```

**FINDING**: UUIDs are generated by PostgreSQL at insert time (`gen_random_uuid()`), not in application code.

## 6) Async Processing Pipeline

**Analysis Creation with Async** (`lib/sparkline/analysis.ex`, lines 51-72):
```elixir
if Application.get_env(:sparkline, :analysis_async, true) do
  # Async mode (dev/prod): Start supervised async processing
  task_spec = %{
    id: "analysis_#{analysis.id}",
    start: {Task, :start_link, [fn -> execute_analysis_safe(analysis) end]},
    restart: :temporary
  }

  case DynamicSupervisor.start_child(Sparkline.AnalysisSupervisor, task_spec) do
    {:ok, _pid} ->
      {:ok, analysis}

    {:error, reason} ->
      # Fallback: mark as failed immediately
      update_analysis(analysis, %{
        status: "failed",
        error_message: "Failed to start analysis: #{inspect(reason)}",
        failed_at: DateTime.utc_now()
      })
```

**DynamicSupervisor Setup** (`lib/sparkline/application.ex`, lines 54-55):
```elixir
# Dynamic Supervisors
{DynamicSupervisor, strategy: :one_for_one, name: Sparkline.AnalysisSupervisor},
{DynamicSupervisor, strategy: :one_for_one, name: Sparkline.WorkerSupervisor},
```

**FINDING**: Analyses are processed asynchronously via DynamicSupervisor with Task processes. UUIDs exist immediately after insert, but processing happens later.

## 7) Error Handling Paths

**Controller Error Handling** (`lib/sparkline_web/controllers/api/v1/analysis_history_controller.ex`, lines 97-107):
```elixir
rescue
  error ->
    conn
    |> put_status(:internal_server_error)
    |> JsonUtils.safe_json(%{
      error: %{
        code: "database_error",
        message: "Failed to retrieve analysis history",
        details: inspect(error)
      }
    })
```

**Auth Error Handler** (`lib/sparkline_web/auth_error_handler.ex`, lines 22-29):
```elixir
def auth_error(conn, {type, _reason}, _opts) do
  # Map Guardian error types to canonical error codes
  {error_code, error_message} =
    case type do
      :unauthenticated -> {"unauthorized", "Authentication required"}
      :invalid_token -> {"invalid_token", "Invalid or expired token"}
      :no_resource_found -> {"unauthorized", "Authentication required"}
      _ -> {"unauthorized", "Authentication required"}
    end
```

**FINDING**: Auth errors return 401, but workspace loading failures pass through silently.

## 8) Critical Code Points

### **Point 1: Missing Nil Check for workspace_id**
**File**: `lib/sparkline_web/controllers/api/v1/analysis_history_controller.ex`
**Line**: 55
```elixir
workspace_id = conn.assigns.current_workspace_id  # Can be nil!
```
**Issue**: No nil check before using workspace_id in database query

### **Point 2: Silent Workspace Loading Failure**
**File**: `lib/sparkline_web/plugs/load_workspace.ex`
**Lines**: 48-50
```elixir
else
  Logger.warning("No workspace found for user #{user.id}")
  conn  # Returns without assigning workspace_id
```
**Issue**: Continues request processing without workspace context

### **Point 3: Recent JWT Nil User Fix NOT Applied to History Controller**
**Evidence**: Git commit 845133617 fixed nil user issues in `analysis_controller.ex` but NOT in `analysis_history_controller.ex`
```bash
# From commit message:
"fix(jwt): Handle nil user gracefully in JWT endpoints to prevent 500 errors"
# But history controller was only updated for formatting, not nil checks
```

## 9) Root Cause Analysis

### **Primary Root Cause: Missing Nil Safety in History Controller**

The history controller assumes `current_workspace_id` is always present in `conn.assigns`, but this can be nil when:
1. JWT authentication fails (user is nil)
2. User has no workspaces
3. Workspace loading fails for any reason

**Evidence Chain:**
1. LoadWorkspace plug can return conn WITHOUT workspace_id (line 50)
2. History controller directly uses workspace_id without nil check (line 55)
3. Database query with nil workspace_id would return empty results or error
4. Recent fix (commit 845133617) addressed this in other controllers but NOT history

### **Secondary Issues:**

1. **Async Processing Confusion**: While analyses are created asynchronously, UUIDs are generated immediately by PostgreSQL. The "UUID missing" error likely refers to workspace_id being nil, not analysis IDs.

2. **Silent Failures**: The LoadWorkspace plug logs warnings but doesn't halt the request, allowing it to proceed with incomplete context.

## 10) Recommendations

### **IMMEDIATE FIX REQUIRED:**

1. **Add nil check in history controller** (Priority: CRITICAL):
   ```elixir
   def index(conn, params) do
     workspace_id = conn.assigns[:current_workspace_id]

     if is_nil(workspace_id) do
       conn
       |> put_status(:unauthorized)
       |> JsonUtils.safe_json(%{
         error: %{
           code: "workspace_required",
           message: "No workspace context available"
         }
       })
     else
       # existing code...
     end
   end
   ```

2. **Apply same fix pattern from commit 845133617** that was used for other JWT endpoints

3. **Make LoadWorkspace plug fail explicitly** when no workspace is available:
   ```elixir
   # Instead of returning bare conn, halt with error
   conn
   |> put_status(:forbidden)
   |> JsonUtils.safe_json(%{error: %{code: "no_workspace", message: "No workspace access"}})
   |> halt()
   ```

### **LONG-TERM IMPROVEMENTS:**

1. Add correlation IDs for request tracing
2. Implement comprehensive nil-safety checks across all JWT-protected endpoints
3. Add telemetry/monitoring for workspace loading failures
4. Consider making workspace context required at the pipeline level

## Appendix: Command Outputs

All commands executed successfully with outputs documented inline above.

## Verification Checklist

- [x] Router configuration verified (lines 358-360, 313-314, 120-123)
- [x] Authentication pipeline traced (JwtAuthWithCORS → JwtAuth → Guardian)
- [x] Workspace loading logic analyzed (LoadWorkspaceWithCORS → LoadWorkspace)
- [x] Database query examined (list_workspace_analyses function)
- [x] Async processing understood (DynamicSupervisor + Task)
- [x] Error handling paths documented
- [x] Recent fixes reviewed (commit 845133617)
- [x] Root cause identified with evidence

## Conclusion

The history endpoint is vulnerable to 500 errors when `current_workspace_id` is nil, which can occur when JWT authentication succeeds but workspace loading fails. This is a known issue pattern that was fixed in other controllers (commit 845133617) but not yet applied to the history controller. The fix is straightforward: add nil checking before using workspace_id, following the same pattern used in the recent JWT fixes.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
