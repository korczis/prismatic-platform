import Config

# Prismatic MCP Cluster Configuration

# Application configuration
config :prismatic_mcp_cluster,
  # HTTP server configuration
  http: [
    port: String.to_integer(System.get_env("PRISMATIC_MCP_CLUSTER_HTTP_PORT", "3000")),
    ip: {0, 0, 0, 0}
  ],

  # Node configuration
  node_name: System.get_env("PRISMATIC_MCP_CLUSTER_NODE_NAME", "prismatic_mcp_cluster@localhost"),

  # Cluster coordination
  cluster_cookie: System.get_env("PRISMATIC_MCP_CLUSTER_COOKIE", "prismatic-mcp-cluster-cookie")

# libcluster configuration for automatic node discovery
config :libcluster,
  debug: System.get_env("PRISMATIC_MCP_CLUSTER_DEBUG") == "true",
  topologies: [
    prismatic_mcp: [
      strategy: cluster_strategy(),
      config: cluster_config()
    ]
  ]

# Horde configuration for distributed processes
config :horde,
  # Horde Registry for distributed process names
  registry: [
    name: PrismaticMcpCluster.Registry,
    keys: :unique,
    members: :auto,
    # Sync every 5 seconds
    sync_interval: 5_000,
    # Graceful shutdown timeout
    shutdown: 30_000
  ],

  # Horde DynamicSupervisor for distributed process management
  supervisor: [
    name: PrismaticMcpCluster.DynamicSupervisor,
    strategy: :one_for_one,
    members: :auto,
    # Process distribution strategy
    distribution_strategy: Horde.UniformQuorumDistribution,
    # Sync every 5 seconds
    sync_interval: 5_000,
    # Graceful shutdown timeout
    shutdown: 30_000
  ]

# Phoenix Endpoint configuration
config :prismatic_mcp_cluster, PrismaticMcpCluster.Endpoint,
  url: [host: "localhost"],
  render_errors: [view: PrismaticMcpCluster.ErrorView, accepts: ~w(json)],
  pubsub_server: PrismaticMcpCluster.PubSub,
  live_view: [signing_salt: "prismatic_mcp_cluster"]

# Logger configuration
config :logger,
  level: String.to_atom(System.get_env("PRISMATIC_MCP_CLUSTER_LOG_LEVEL", "info")),
  backends: [:console]

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :node, :pid, :module]

# Telemetry configuration
config :telemetry_poller,
  measurements: [
    # System metrics
    {PrismaticMcpCluster.Telemetry, :dispatch_system_metrics, []},
    # Cluster metrics
    {PrismaticMcpCluster.Telemetry, :dispatch_cluster_metrics, []},
    # MCP metrics
    {PrismaticMcpCluster.Telemetry, :dispatch_mcp_metrics, []}
  ],
  period: 10_000  # Every 10 seconds

# Helper functions for environment-based configuration
defp cluster_strategy do
  case System.get_env("PRISMATIC_MCP_CLUSTER_STRATEGY", "local") do
    "local" -> Cluster.Strategy.LocalEpmd
    "epmd" -> Cluster.Strategy.Epmd
    "dns" -> Cluster.Strategy.DNSPoll
    "kubernetes" -> Cluster.Strategy.Kubernetes
    "docker" -> Cluster.Strategy.Docker
    strategy -> raise "Unknown cluster strategy: #{strategy}"
  end
end

defp cluster_config do
  strategy = System.get_env("PRISMATIC_MCP_CLUSTER_STRATEGY", "local")

  case strategy do
    "local" ->
      # Local development - connect to specific nodes
      [hosts: []]  # Will connect to any available local nodes

    "epmd" ->
      # EPMD-based discovery
      hosts = System.get_env("PRISMATIC_MCP_CLUSTER_EPMD_HOSTS", "")
      |> String.split(",")
      |> Enum.reject(&(&1 == ""))
      |> Enum.map(&String.to_atom/1)

      [hosts: hosts]

    "dns" ->
      # DNS-based discovery
      query = System.get_env("PRISMATIC_MCP_CLUSTER_DNS_QUERY", "_prismatic-mcp._tcp.local")
      interval = String.to_integer(System.get_env("PRISMATIC_MCP_CLUSTER_DNS_INTERVAL", "5000"))

      [
        query: query,
        interval: interval,
        # Optional: specify which node basename to use
        node_basename: "prismatic_mcp_cluster"
      ]

    "kubernetes" ->
      # Kubernetes discovery
      selector = System.get_env("PRISMATIC_MCP_CLUSTER_K8S_SELECTOR", "app=prismatic-mcp-cluster")
      namespace = System.get_env("PRISMATIC_MCP_CLUSTER_K8S_NAMESPACE", "default")

      [
        mode: :dns,
        kubernetes_node_basename: "prismatic_mcp_cluster",
        kubernetes_selector: selector,
        kubernetes_namespace: namespace,
        polling_interval: 5_000
      ]

    "docker" ->
      # Docker/Docker Swarm discovery
      service_name = System.get_env("PRISMATIC_MCP_CLUSTER_DOCKER_SERVICE", "prismatic-mcp-cluster")

      [
        service_name: service_name,
        polling_interval: 5_000
      ]
  end
end