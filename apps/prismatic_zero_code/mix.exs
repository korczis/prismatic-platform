defmodule PrismaticZeroCode.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_zero_code,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],
      dialyzer: [
        plt_add_deps: :apps_direct,
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        ignore_warnings: "../../.dialyzer_ignore.exs"
      ],
      compilers: Mix.compilers(),
      elixirc_options: [warnings_as_errors: true]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticZeroCode.Application, []},
      env: [
        # 10 minutes
        workflow_timeout: 600_000,
        max_concurrent_workflows: 50,
        # 5 minutes
        component_registry_cache_ttl: 300_000,
        code_generation_timeout: 30_000,
        # 5 minutes per workflow
        execution_timeout: 300_000
      ]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core Dependencies
      {:phoenix, "~> 1.7"},
      {:phoenix_live_view, "~> 1.0"},
      {:jason, "~> 1.4"},
      {:uuid, "~> 1.1"},
      {:libgraph, "~> 0.16"},

      # Platform Dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_patterns, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      {:prismatic_dd, in_umbrella: true},
      {:prismatic_intelligence_fusion, in_umbrella: true},
      {:prismatic_web, in_umbrella: true},

      # Testing & Quality
      {:excoveralls, "~> 0.18", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_machina, "~> 2.7", only: :test}
    ]
  end

  defp aliases do
    [
      quality: [
        "compile --warnings-as-errors --force",
        "format --check-formatted",
        "credo --strict",
        "dialyzer",
        "test --cover"
      ]
    ]
  end
end
