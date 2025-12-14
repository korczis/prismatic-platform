defmodule PrismaticMcpCluster.MixProject do
  use Mix.Project

  @version "1.0.0"
  @description "Standalone MCP Server with Cluster Coordination"

  def project do
    [
      app: :prismatic_mcp_cluster,
      version: @version,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: @description,
      package: package(),
      docs: docs(),
      aliases: aliases(),
      releases: releases()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools, :crypto, :ssl],
      mod: {PrismaticMcpCluster.Application, []}
    ]
  end

  defp deps do
    [
      # Core Elixir/OTP
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.1"},

      # HTTP Server & WebSockets
      {:bandit, "~> 1.5"},
      {:phoenix, "~> 1.7"},
      {:websock_adapter, "~> 0.5"},

      # Clustering & Distribution
      {:libcluster, "~> 3.3"},
      {:horde, "~> 0.9"},

      # Circuit Breaker & Resilience
      {:fuse, "~> 2.5"},
      {:retry, "~> 0.18"},

      # Configuration & Validation
      {:nimble_options, "~> 1.1"},

      # JSON Schema validation for MCP protocol
      {:ex_json_schema, "~> 0.10"},

      # HTTP Client for external MCP servers
      {:req, "~> 0.5"},

      # Development & Testing
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:mox, "~> 1.1", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end

  defp package do
    [
      files: ~w(lib priv config system .formatter.exs mix.exs README* LICENSE*),
      licenses: ["Apache-2.0"],
      links: %{"GitHub" => "https://github.com/korczis/prismatic-mcp-cluster"}
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: [
        "README.md",
        "docs/DEPLOYMENT.md",
        "docs/CLUSTERING.md",
        "docs/CLIENT_INTEGRATION.md"
      ],
      groups_for_modules: [
        "Core": [
          PrismaticMcpCluster,
          PrismaticMcpCluster.Application,
          PrismaticMcpCluster.Server
        ],
        "Clustering": [
          PrismaticMcpCluster.Cluster,
          PrismaticMcpCluster.ClusterTopology,
          PrismaticMcpCluster.NodeRegistry
        ],
        "MCP Protocol": [
          PrismaticMcpCluster.Protocol,
          PrismaticMcpCluster.ToolRegistry,
          PrismaticMcpCluster.Session
        ],
        "Client Integration": [
          PrismaticMcpCluster.ClientManager,
          PrismaticMcpCluster.LoadBalancer,
          PrismaticMcpCluster.HealthChecker
        ]
      ]
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "compile"],
      test: ["test --warnings-as-errors"],
      "test.watch": ["test.watch --stale"],
      quality: ["format", "credo --strict", "dialyzer"],
      release: ["quality", "test", "release --overwrite"]
    ]
  end

  defp releases do
    [
      prismatic_mcp_cluster: [
        include_executables_for: [:unix],
        applications: [runtime_tools: :permanent],
        steps: [:assemble, :tar],
        config_providers: [
          {Config.Reader, {:system, "RELEASE_ROOT", "config/releases.exs"}}
        ]
      ]
    ]
  end
end