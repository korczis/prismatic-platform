defmodule PrismaticLiveIntelligence.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_live_intelligence,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: [:gettext] ++ Mix.compilers(),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      cli: [
        preferred_envs: [
          coveralls: :test,
          "coveralls.detail": :test,
          "coveralls.post": :test,
          "coveralls.html": :test
        ]
      ],
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"}
      ]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {PrismaticLiveIntelligence.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:phoenix_pubsub, "~> 2.1"},
      {:broadway, "~> 1.0"},
      {:gen_stage, "~> 1.0"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.0"},
      {:prismatic_core, in_umbrella: true},
      {:prismatic_patterns, in_umbrella: true},
      {:prismatic_storage, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_dd, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      {:prismatic_intelligence_fusion, in_umbrella: true},

      # Test dependencies
      {:excoveralls, "~> 0.18", only: :test},
      {:benchee, "~> 1.0", only: :test},
      {:stream_data, "~> 1.0", only: :test}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test --warnings-as-errors"],
      quality: [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict"
      ]
    ]
  end
end