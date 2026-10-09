defmodule PrismaticOsintCzechLegal.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_osint_czech_legal,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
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

  # Specifies which paths to compile per environment
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :telemetry],
      mod: {PrismaticOsintCzechLegal.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core dependencies (in umbrella)
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},

      # Data processing
      {:decimal, "~> 3.1"},
      {:jason, "~> 1.4"},

      # HTTP client for ARES API
      {:httpoison, "~> 2.0"},

      # Telemetry and monitoring
      {:telemetry, "~> 1.2"},

      # Testing
      {:ex_machina, "~> 2.7", only: :test}
    ]
  end

  defp aliases do
    []
  end
end
