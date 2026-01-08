defmodule SparklineWeb.Plugs.LoadWorkspaceWithCORS do
  @moduledoc """
  Workspace loading wrapper that handles CORS preflight requests.

  This plug:
  - Skips workspace loading for OPTIONS requests (CORS preflight)
  - Loads workspace context for all other requests
  """

  def init(opts), do: opts

  def call(%Plug.Conn{method: "OPTIONS"} = conn, _opts) do
    # Skip workspace loading for OPTIONS preflight requests
    conn
  end

  def call(conn, opts) do
    # For all other methods, load workspace
    SparklineWeb.Plugs.LoadWorkspace.call(conn, opts)
  end
end