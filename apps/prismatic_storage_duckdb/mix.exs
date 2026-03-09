defmodule PrismaticStorage.DuckDB.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_storage_duckdb,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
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
      description: "DuckDB storage adapter for Prismatic Platform knowledge management",
      elixirc_paths: elixirc_paths(Mix.env())
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticStorage.DuckDB.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # DuckDB native driver
      {:duckdbex, "~> 0.3.3"},

      # Core dependencies
      {:prismatic_storage_core, in_umbrella: true},
      {:jason, "~> 1.4"},
      {:uuid, "~> 1.1"},

      # Testing
      {:ex_machina, "~> 2.7", only: :test},
      {:mock, "~> 0.3", only: :test}
    ]
  end
end
