defmodule PrismaticStorage.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_storage,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
      test_coverage: [
        tool: ExCoveralls,
        minimum_coverage: 100,
        output: "cover",
        html_output: "cover",
        export: "none",
        fail_on_minimum: true
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :os_mon],
      mod: {PrismaticStorage.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core shared functionality
      {:prismatic_core, in_umbrella: true},

      # Core storage traits and protocols
      {:prismatic_storage_core, in_umbrella: true},

      # Storage adapter dependencies (consolidated from individual apps)
      # Meilisearch adapter
      {:req, "~> 0.5"},

      # Redis adapter
      {:redix, "~> 1.2"},

      # KuzuDB adapter - optional due to GLIBC requirements
      {:kuzu_nif, "~> 0.10.1", optional: true},

      # DuckDB adapter
      {:duckdbex, "~> 0.3.3"},
      {:uuid, "~> 1.1"},

      # Common JSON serialization for all adapters
      {:jason, "~> 1.4"},

      # Telemetry for metrics and monitoring
      {:telemetry, "~> 1.2"},

      # Phoenix PubSub for event broadcasting
      {:phoenix_pubsub, "~> 2.1"},

      # Ecto for SQL adapter monitoring
      {:ecto_sql, "~> 3.13"},

      # GenStage for streaming operations
      {:gen_stage, "~> 1.2"},

      # Fault tolerance libraries
      {:retry, "~> 0.19"},
      {:fuse, "~> 2.5"},

      # Distributed systems support
      {:horde, "~> 0.10"},
      {:libcluster, "~> 3.4"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:propcheck, "~> 1.4", only: :test}
    ]
  end
end
