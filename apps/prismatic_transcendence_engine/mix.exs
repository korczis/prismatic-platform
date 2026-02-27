defmodule PrismaticTranscendenceEngine.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_transcendence_engine,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix]
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticTranscendenceEngine.Application, []}
    ]
  end

  defp deps do
    [
      # Core infrastructure
      {:phoenix_pubsub, "~> 2.1"},
      {:telemetry, "~> 1.0"},
      {:telemetry_metrics, "~> 1.0"},
      {:jason, "~> 1.4"},

      # Platform dependencies
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_patterns, in_umbrella: true},
      {:prismatic_ai_alignment_core, in_umbrella: true},

      # Development and testing
      {:ex_machina, "~> 2.7", only: :test},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      # Standard aliases
      test: ["test --warnings-as-errors"],
      quality: ["format --check-formatted", "deps.unlock --check-unused", "credo --strict", "dialyzer"],

      # Transcendence Engine specific
      "transcendence.start": ["run -e 'PrismaticTranscendenceEngine.start_evolution()'"],
      "transcendence.status": ["run -e 'PrismaticTranscendenceEngine.get_evolution_status() |> IO.inspect()'"],
      "transcendence.discover": ["run -e 'PrismaticTranscendenceEngine.discover_capabilities() |> IO.inspect()'"],
      "transcendence.evolve": ["run -e 'PrismaticTranscendenceEngine.trigger_autonomous_evolution()'"],
      "transcendence.transcend": ["run -e 'PrismaticTranscendenceEngine.achieve_transcendence() |> IO.inspect()'"]
    ]
  end
end