defmodule PrismaticStorageCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_storage_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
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
      ]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticStorageCore.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Required dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      # lib/ uses Decimal (canonical/*) and UUID (adapter.ex generate_key) —
      # previously undeclared: worked at umbrella root (siblings load them)
      # but broke per-app runs. Versions already in the umbrella mix.lock.
      {:decimal, "~> 3.1"},
      {:uuid, "~> 1.1"},

      # Testing dependencies
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},
      {:propcheck, "~> 1.4", only: :test},

      # Documentation generation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end
end
