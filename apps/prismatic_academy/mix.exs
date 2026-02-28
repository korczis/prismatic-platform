defmodule PrismaticAcademy.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_academy,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # Test configuration following NO MERCY doctrine
      test_coverage: [
        tool: ExCoveralls,
        # NO MERCY: 95% minimum coverage
        minimum_coverage: 95,
        output: "cover",
        html_output: "cover",
        export: "none"
      ],
      elixirc_paths: elixirc_paths(Mix.env()),
      aliases: aliases(),
      docs: docs(),
      dialyzer: [
        plt_add_deps: :app_tree,
        plt_add_apps: [:mix],
        check_plt: true,
        ignore_warnings: ".dialyzer_ignore.exs",
        # Enable all checks for comprehensive analysis
        flags: [:error_handling, :race_conditions, :underspecs, :unknown]
      ],
      # Property-based testing configuration
      stream_data: [
        # Comprehensive property testing
        max_runs: 1000,
        max_shrinking_steps: 2000
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "test.comprehensive": :test,
        "test.property": :test,
        "test.performance": :test,
        "test.integration": :test
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :crypto],
      mod: {PrismaticAcademy.Application, []}
    ]
  end

  # Compilation paths by environment
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help deps" to get examples of dependencies.
  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:ecto_sql, "~> 3.11"},
      {:postgrex, ">= 0.0.0"},

      # Umbrella dependencies
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ecto, in_umbrella: true},
      {:prismatic_labs, in_umbrella: true},
      {:prismatic, in_umbrella: true},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},

      # Property-based testing
      {:stream_data, "~> 1.1", only: [:test, :dev]},

      # Performance testing and benchmarking
      {:benchee, "~> 1.3", only: [:dev, :test]},

      # Test utilities
      # Only for external service mocking when absolutely necessary
      {:mox, "~> 1.1", only: :test},
      # Only for HTTP service mocking when testing integrations
      {:bypass, "~> 2.1", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "compile"],

      # Standard test commands with NO MERCY enforcement
      test: ["test --warnings-as-errors --cover"],
      "test.watch": ["test.watch --warnings-as-errors"],

      # Comprehensive test suites
      "test.comprehensive": ["test --warnings-as-errors --cover --include comprehensive"],
      "test.property": [
        "test --warnings-as-errors --include property --exclude integration --exclude performance"
      ],
      "test.performance": ["test --warnings-as-errors --include performance"],
      "test.integration": ["test --warnings-as-errors --include integration"],

      # Coverage reporting
      "test.coverage": ["coveralls.html --warnings-as-errors"],
      "test.coverage.detail": ["coveralls.detail --warnings-as-errors"],

      # All tests with full coverage
      "test.all": [
        "test.comprehensive",
        "test.property",
        "test.performance",
        "test.integration",
        "coveralls.html"
      ],

      # Quality gates with comprehensive checks
      quality: [
        "compile --warnings-as-errors --force",
        "format --check-formatted",
        "credo --strict",
        "dialyzer",
        "test.comprehensive",
        "coveralls"
      ],
      "quality.fix": ["format", "credo --strict --fix"],

      # NO MERCY: Quality enforcement with zero tolerance
      "quality.enforce": [
        "deps.unlock --check-unused",
        "compile --warnings-as-errors --force",
        "format --check-formatted",
        "credo --strict",
        "dialyzer --halt-exit-status",
        "test.all"
      ]
    ]
  end

  defp docs do
    [
      name: "Prismatic Academy",
      source_url: "https://github.com/korczis/prismatic-platform",
      main: "PrismaticAcademy",
      extras: ["README.md", "CLAUDE.md"]
    ]
  end
end
