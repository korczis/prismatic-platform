defmodule SparklineWeb.Plugs.LoadWorkspaceWithCORS do
  @moduledoc """
  Workspace loading wrapper that handles CORS preflight requests.

  This plug:
  - Skips workspace loading for OPTIONS requests (CORS preflight)
  - Loads workspace context for all other requests
  - Supports X-Workspace-ID header for explicit workspace selection
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(%Plug.Conn{method: "OPTIONS"} = conn, _opts) do
    # Skip workspace loading for OPTIONS preflight requests
    conn
  end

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
end
