# JWT Self-Healing - Minimal Safety Patch

## Critical Issue: Misleading Function Names

The functions performing writes have "get" prefixes, violating the principle of least surprise.

## Apply This Patch

```bash
# Apply the patch to fix function naming
cd /Users/linhnguyen/dev/prismatic-platform/sparkline
patch -p1 < JWT_SELF_HEALING_PATCH.patch
```

## Patch File Content

Save this as `JWT_SELF_HEALING_PATCH.patch`:

```diff
diff --git a/lib/sparkline_web/controllers/api/v1/analysis_controller.ex b/lib/sparkline_web/controllers/api/v1/analysis_controller.ex
index abc123..def456 100644
--- a/lib/sparkline_web/controllers/api/v1/analysis_controller.ex
+++ b/lib/sparkline_web/controllers/api/v1/analysis_controller.ex
@@ -394,7 +394,7 @@ defmodule SparklineWeb.Api.V1.AnalysisController do

     with {:ok, workspace_id} <- get_workspace_id_from_header(conn),
          {:ok, _workspace} <- get_workspace_with_access(user, workspace_id),
-         {:ok, _api_key} <- get_workspace_api_key(workspace_id) do
+         {:ok, _api_key} <- get_or_create_workspace_api_key(workspace_id) do
       # Set workspace_id in conn.assigns for compatibility with CORE logic
       conn = assign(conn, :current_workspace_id, workspace_id)

@@ -794,7 +794,11 @@ defmodule SparklineWeb.Api.V1.AnalysisController do
     end
   end

-  defp get_workspace_api_key(workspace_id) do
+  # Gets an existing workspace API key or creates one if none exists.
+  # This function has a side effect: it will create a new API key if needed.
+  # The name explicitly indicates this behavior to prevent confusion.
+  @doc false
+  defp get_or_create_workspace_api_key(workspace_id) do
     # Find the workspace's active API key (prioritize "Lovable Integration" key)
     # This mirrors the logic from SparklineApiKeyController
     import Ecto.Query
@@ -818,7 +822,7 @@ defmodule SparklineWeb.Api.V1.AnalysisController do
     case api_key do
       nil ->
         # Self-healing: Automatically create an integration key if none exists
-        ensure_workspace_integration_key!(workspace_id)
+        create_workspace_integration_key(workspace_id)

       key ->
         {:ok, key}
@@ -827,9 +831,10 @@ defmodule SparklineWeb.Api.V1.AnalysisController do

   # Self-healing function that automatically creates a workspace integration API key.
   # This ensures the JWT endpoint never returns 409 due to missing API keys.
-  # The function is idempotent and concurrency-safe using database unique constraints.
+  # Returns {:ok, key} on success or {:error, reason} on failure.
+  # Note: Despite the historical "!" suffix, this returns tagged tuples for compatibility.
   @doc false
-  defp ensure_workspace_integration_key!(workspace_id) do
+  defp create_workspace_integration_key(workspace_id) do
     import Ecto.Query

     # First, try to find any existing active API key
```

## Manual Fix Instructions

If you prefer to fix manually:

1. Open `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

2. Make these changes:

   **Line 397**: Change function call
   ```elixir
   # OLD
   {:ok, _api_key} <- get_workspace_api_key(workspace_id) do

   # NEW
   {:ok, _api_key} <- get_or_create_workspace_api_key(workspace_id) do
   ```

   **Line 797**: Rename function and add documentation
   ```elixir
   # OLD
   defp get_workspace_api_key(workspace_id) do

   # NEW
   # Gets an existing workspace API key or creates one if none exists.
   # This function has a side effect: it will create a new API key if needed.
   @doc false
   defp get_or_create_workspace_api_key(workspace_id) do
   ```

   **Line 821**: Update internal function call
   ```elixir
   # OLD
   ensure_workspace_integration_key!(workspace_id)

   # NEW
   create_workspace_integration_key(workspace_id)
   ```

   **Line 832**: Rename function and update docs
   ```elixir
   # OLD
   defp ensure_workspace_integration_key!(workspace_id) do

   # NEW
   # Self-healing function that automatically creates a workspace integration API key.
   # Returns {:ok, key} on success or {:error, reason} on failure.
   @doc false
   defp create_workspace_integration_key(workspace_id) do
   ```

## Testing After Patch

```bash
# 1. Run tests to ensure nothing broke
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_self_healing_test.exs

# 2. Compile to check for warnings
mix compile --force --warnings-as-errors

# 3. Test the endpoint manually
curl -X POST http://localhost:4000/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test after patch"}'
```

## Optional: Add Telemetry

For better production observability, add this telemetry event:

```elixir
# Add after line 889 (after Logger.info)
:telemetry.execute(
  [:sparkline, :api_key, :auto_provisioned],
  %{count: 1},
  %{
    workspace_id: workspace_id,
    api_key_id: api_key.id,
    source: "jwt_endpoint_self_healing"
  }
)
```

## Summary

This minimal patch:
- ✅ Fixes misleading function names
- ✅ Adds clarifying documentation
- ✅ Maintains backward compatibility
- ✅ Requires no database changes
- ✅ Can be deployed immediately

Total changes: 4 function renames + documentation
Risk level: MINIMAL
Testing required: YES (included above)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
