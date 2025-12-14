defmodule PrismaticAgents.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_agents,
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
      test_coverage: [tool: ExCoveralls]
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
      mod: {PrismaticAgents.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      {:prismatic_mcp, in_umbrella: true},
      {:prismatic_logic_prolog, in_umbrella: true},
      # {:prismatic, in_umbrella: true},  # Circular dependency - events handled via PubSub directly
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.0"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:broadway, "~> 1.0"},
      {:gen_stage, "~> 1.0"},
      {:flow, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},
      {:nimble_options, "~> 1.0"},
      # Horde for distributed ecosystem
      {:horde, "~> 0.9.0"},
      {:libcluster, "~> 3.3"},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:meck, "~> 0.9.2", only: :test}
    ]
  end

  defp aliases do
    []
  end
end
