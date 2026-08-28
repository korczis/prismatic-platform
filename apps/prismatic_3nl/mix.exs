defmodule Prismatic3NL.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_3nl,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit]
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
      extra_applications: [:logger],
      mod: {Prismatic3NL.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core platform dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_logic_prolog, in_umbrella: true},
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_safety, in_umbrella: true},

      # Elixir ecosystem
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.0"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gen_stage, "~> 1.0"},
      {:flow, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},
      {:nimble_options, "~> 1.0"},
      {:fuse, "~> 2.5"},

      # L2 Learning Layer - Neural networks and tensor computation
      {:nx, "~> 0.7"},
      {:exla, "~> 0.7", optional: true},
      {:axon, "~> 0.6"},
      {:polaris, "~> 0.1"},
      {:bumblebee, "~> 0.5", optional: true},
      {:tokenizers, "~> 0.4", optional: true},

      # Statistics
      {:statistics, "~> 0.6"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end

  defp aliases do
    [
      "test.l1": ["test test/prismatic_3nl/l1_logic/"],
      "test.l2": ["test test/prismatic_3nl/l2_learning/"],
      "test.l3": ["test test/prismatic_3nl/l3_language/"],
      "bench.l1": ["run bench/l1_logic_bench.exs"],
      "bench.l2": ["run bench/l2_learning_bench.exs"]
    ]
  end
end
