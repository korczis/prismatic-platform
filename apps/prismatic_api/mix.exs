defmodule PrismaticApi.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_api,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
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

  def application do
    [
      mod: {PrismaticApi.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:phoenix, "~> 1.7"},
      {:jason, "~> 1.4"},
      {:bandit, "~> 1.0"},
      {:open_api_spex, "~> 3.18"},
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:plug, "~> 1.14"},
      # Database dependencies for Phase 2
      {:ecto_sql, "~> 3.11"},
      {:postgrex, "~> 0.17"},
      # HTTP client for real network analysis
      {:req, "~> 0.4"},
      # Umbrella dependencies - only compile-time deps on web for auth plugs
      {:prismatic_core, in_umbrella: true},
      {:prismatic_web, in_umbrella: true},
      # Need access to Prismatic.Repo for database operations
      {:prismatic, in_umbrella: true},
      # Auto-discovered API modules (ensures they're loaded at boot for scanner)
      {:prismatic_dd, in_umbrella: true},
      {:prismatic_labs, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      # MCP service surface exposed through /api/mcp/* (Phase 1 productization)
      {:prismatic_mcp, in_umbrella: true},
      # Real Monte Carlo simulation engine used by /api/openttd/decision
      # (PrismaticApi.Controllers.OpenttdController) to evaluate candidate
      # AI settings against live company state.
      {:prismatic_monte_carlo, in_umbrella: true}
    ]
  end
end
