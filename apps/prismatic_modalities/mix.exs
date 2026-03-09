defmodule PrismaticModalities.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_modalities,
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
      description: "Behavioral expression modalities translating traits to observable behaviors",
      source_url: "https://gitlab.com/korczis/prismatic-platform",
      docs: [
        main: "PrismaticModalities",
        extras: ["README.md"]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticModalities.Application, []}
    ]
  end

  defp deps do
    [
      {:prismatic_traits, in_umbrella: true}
    ]
  end
end
