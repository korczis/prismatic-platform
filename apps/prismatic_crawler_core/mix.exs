defmodule PrismaticCrawlerCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_crawler_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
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
      ],
      docs: docs(),
      description: description(),
      package: package()
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticCrawlerCore.Application, []},
      # telemetry is a runtime dependency
      included_applications: []
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Umbrella dependencies
      # REMOVED: Circular dependency - prismatic is top-level orchestrator
      # {:prismatic, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},

      # External dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      {:finch, "~> 0.18"},

      # Testing dependencies
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},
      {:mox, "~> 1.1", only: :test},

      # Documentation generation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md"]
    ]
  end

  defp description do
    """
    Core crawler engine, behaviors, protocols, and infrastructure for Prismatic Platform.
    Provides foundation for distributed web crawling with nano-latency coordination.
    """
  end

  defp package do
    [
      name: "prismatic_crawler_core",
      files: ~w(lib .formatter.exs mix.exs README.md),
      licenses: ["Apache-2.0"],
      links: %{"GitHub" => "https://github.com/korczis/prismatic-platform"}
    ]
  end
end
