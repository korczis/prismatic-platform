defmodule PrismaticMcpCluster.Application do
  @moduledoc """
  Main Application module for Prismatic MCP Cluster.

  Supervises the distributed MCP server cluster with:
  - libcluster for service discovery
  - Horde for distributed process management
  - Phoenix endpoint for HTTP/WebSocket
  - Telemetry for monitoring
  """

  use Application

  @impl true
  def start(_type, _args) do
    # Attach telemetry handlers
    PrismaticMcpCluster.Telemetry.attach()

    # Define cluster topology
    cluster_topologies = Application.get_env(:libcluster, :topologies, [])

    children = [
      # Cluster formation
      {Cluster.Supervisor, [cluster_topologies, [name: PrismaticMcpCluster.ClusterSupervisor]]},

      # Distributed Registry
      {Horde.Registry,
       [
         name: PrismaticMcpCluster.Registry,
         keys: :unique,
         members: :auto
       ]},

      # Distributed DynamicSupervisor
      {Horde.DynamicSupervisor,
       [
         name: PrismaticMcpCluster.DynamicSupervisor,
         strategy: :one_for_one,
         members: :auto
       ]},

      # Core Services
      PrismaticMcpCluster.NodeRegistry,
      PrismaticMcpCluster.ToolRegistry,
      PrismaticMcpCluster.SessionManager,
      PrismaticMcpCluster.LoadBalancer,
      PrismaticMcpCluster.HealthChecker,

      # HTTP Server
      PrismaticMcpCluster.Endpoint,

      # Telemetry
      PrismaticMcpCluster.TelemetryReporter
    ]

    opts = [strategy: :one_for_one, name: PrismaticMcpCluster.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    PrismaticMcpCluster.Endpoint.config_change(changed, removed)
    :ok
  end
end