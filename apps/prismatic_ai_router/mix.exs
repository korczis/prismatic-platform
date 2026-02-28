defmodule PrismaticAiRouter.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_ai_router,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: Mix.compilers(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix],
        flags: [:error_handling, :race_conditions, :underspecs]
      ],
      docs: [
        main: "PrismaticAiRouter",
        extras: ["README.md", "CLAUDE.md"]
      ],
      aliases: aliases()
    ]
  end

  def cli do
    [
      preferred_envs: [
        test: :test,
        "test.watch": :test,
        "test.coverage": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticAiRouter.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core dependencies
      {:telemetry, "~> 1.2"},
      {:jason, "~> 1.4"},
      {:phoenix_pubsub, "~> 2.1"},

      # AI/ML dependencies
      {:nx, "~> 0.7"},
      {:axon, "~> 0.6"},
      {:exla, "~> 0.7"},

      # HTTP client for AI provider APIs
      {:finch, "~> 0.18"},
      {:req, "~> 0.5"},

      # Internal umbrella apps
      {:prismatic_core, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ets, in_umbrella: true},
      {:prismatic_ollama, in_umbrella: true},

      # Development and testing
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:benchee, "~> 1.3", only: [:dev, :test]},
      {:stream_data, "~> 1.0", only: [:dev, :test]}
    ]
  end

  defp aliases do
    [
      test: ["test --trace --slowest 10"],
      "test.watch": ["test.watch --trace"],
      "test.coverage": ["coveralls.html --trace"],
      quality: [
        "compile --warnings-as-errors --force",
        "format --check-formatted",
        "credo --strict",
        "dialyzer"
      ]
    ]
  end
end
