defmodule PrismaticPerformance.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_performance,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Quality and documentation
      docs: docs(),
      test_coverage: [tool: ExCoveralls],

      # Compilation settings
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: Mix.compilers(),

      # Warnings as errors in all environments for zero-warning policy
      elixirc_options: [warnings_as_errors: true],

      # CLI configuration
      cli: cli()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PrismaticPerformance.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},

      # Test dependencies
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  defp cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  defp aliases do
    [
      # Quality gates
      quality: ["format", "credo --strict", "dialyzer", "test"],

      # Performance monitoring
      "performance.monitor": ["run -e \"Mix.Tasks.Performance.Monitor.run(System.argv())\""],
      "performance.optimize": ["run -e \"Mix.Tasks.Performance.Optimize.run(System.argv())\""]
    ]
  end

  defp docs do
    [
      name: "Prismatic Performance",
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://github.com/korczis/prismatic-platform",
      main: "readme",
      extras: ["README.md"]
    ]
  end
end