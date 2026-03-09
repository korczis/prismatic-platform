defmodule PrismaticClaude.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :prismatic_claude,
      version: @version,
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
],
      elixirc_paths: elixirc_paths(Mix.env()),
      dialyzer: dialyzer()
    ]
  end

  def cli do
    [
      preferred_envs: [
        "prismatic.claude.validate": :test,
        "prismatic.claude.import": :dev,
        "prismatic.claude.export": :dev,
        "prismatic.claude.merge": :dev
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticClaude.Application, []}
    ]
  end

  defp deps do
    [
      # REMOVED: Circular dependency - prismatic is top-level orchestrator
      # {:prismatic, in_umbrella: true},
      {:jason, "~> 1.4"},
      {:yaml_elixir, "~> 2.9"},
      {:ymlr, "~> 5.0"},
      {:ex_json_schema, "~> 0.10"},
      {:telemetry, "~> 1.0"},
      {:finch, "~> 0.16"},
      {:plug, "~> 1.15"},
      {:ecto, "~> 3.11"},
      {:oban, "~> 2.17"},
      {:prismatic_core, in_umbrella: true},
      {:prismatic, in_umbrella: true},
      {:prismatic_ir_pvm, in_umbrella: true}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp dialyzer do
    [
      ignore_warnings: ".dialyzer_ignore.exs",
      list_unused_filters: false
    ]
  end
end
