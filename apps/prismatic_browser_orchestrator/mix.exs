defmodule PrismaticBrowserOrchestrator.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_browser_orchestrator,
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
      test_coverage: [
        tool: ExCoveralls,
        minimum_coverage: 100,
        output: "cover",
        html_output: "cover",
        export: "none",
        fail_on_minimum: true
      ],
      description: "Policy-gated browser task orchestration with planner contract and approval workflow"
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticBrowserOrchestrator.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_browser, in_umbrella: true},
      {:prismatic_core, in_umbrella: true},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},
      {:excoveralls, "~> 0.18", only: :test},
      {:mox, "~> 1.0", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end

  defp aliases do
    [
      "test.coverage": ["coveralls.html --warnings-as-errors"],
      test: ["test --trace"]
    ]
  end
end
