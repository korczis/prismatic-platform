defmodule Prismatic.MCP.Application do
  @moduledoc """
  MCP Gateway Application - Phase 1 (Variant A).

  Supervises:
  - Discovery Service: Instance registry with ETS backend
  - Connection Pool: Poolboy for external MCP endpoint connections
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Discovery Service - Instance registry (GenServer + ETS)
      {Prismatic.MCP.Discovery, []},

      # Connection Pool - HTTP client pool for external MCP servers
      connection_pool_spec()
    ]

    opts = [strategy: :one_for_one, name: Prismatic.MCP.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp connection_pool_spec do
    pool_config = [
      name: {:local, :mcp_connection_pool},
      worker_module: Prismatic.MCP.Client.Worker,
      size: 10,
      max_overflow: 5
    ]

    :poolboy.child_spec(:mcp_connection_pool, pool_config)
  end
end
