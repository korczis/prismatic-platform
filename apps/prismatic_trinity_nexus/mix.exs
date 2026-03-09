defmodule PrismaticTrinityNexus.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_trinity_nexus,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
test_coverage: [
  tool: ExCoveralls,
  minimum_coverage: 100,
  output: "cover",
  html_output: "cover",
  export: "none",
  fail_on_minimum: true
],
      description: "Real-time AI-first investigation platform with live OSINT dashboard",
      package: package(),
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticTrinityNexus.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Phoenix and LiveView for real-time dashboard
      {:phoenix, "~> 1.7"},
      {:phoenix_live_view, "~> 1.1.0"},
      {:phoenix_pubsub, "~> 2.1"},
      {:phoenix_html, "~> 4.0"},
      {:gettext, "~> 0.26"},

      # HTTP client for OSINT sources
      {:finch, "~> 0.18"},
      {:req, "~> 0.5"},

      # JSON processing
      {:jason, "~> 1.4"},

      # WebSocket and streaming
      {:websock_adapter, "~> 0.5"},

      # GenStage for streaming pipeline
      {:gen_stage, "~> 1.2"},
      {:broadway, "~> 1.0"},

      # Database and storage
      {:ecto, "~> 3.12"},

      # AI integration
      {:openai, "~> 0.6"},

      # Telemetry and monitoring
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},

      # Rate limiting
      {:ex_rated, "~> 2.1"},

      # Graph processing for correlations
      {:libgraph, "~> 0.16"},

      # Internal umbrella dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},
      {:prismatic_agents, in_umbrella: true}
    ]
  end

  defp package do
    [
      name: "prismatic_trinity_nexus",
      files: ~w[lib priv mix.exs README* LICENSE*],
      licenses: ["Proprietary"],
      links: %{"Prismatic Platform" => "https://prismatic-platform.com"}
    ]
  end

  defp docs do
    [
      name: "Prismatic Trinity Nexus",
      source_url: "https://gitlab.com/korczis/prismatic-platform",
      homepage_url: "https://prismatic-platform.com",
      extras: ["README.md"]
    ]
  end
end
