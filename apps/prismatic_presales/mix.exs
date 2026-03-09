defmodule PrismaticPresales.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_presales,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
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
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticPresales.Application, []}
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:yaml_elixir, "~> 2.9"},
      {:prismatic, in_umbrella: true},
      {:prismatic_storage, in_umbrella: true},
      {:prismatic_agents, in_umbrella: true}
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md"]
    ]
  end
end
