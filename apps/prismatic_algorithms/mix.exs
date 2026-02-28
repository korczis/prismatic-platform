defmodule PrismaticAlgorithms.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_algorithms,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      cli: cli(),

      # Documentation
      name: "Prismatic Algorithms",
      docs: docs(),

      # Dialyzer
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core numerical computing
      {:nx, "~> 0.8"},
      {:exla, "~> 0.8", optional: true},

      # In-umbrella dependencies
      {:prismatic_blackboard, in_umbrella: true},
      {:prismatic_bifurcation, in_umbrella: true},

      # Testing
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:excoveralls, "~> 0.18", only: :test},
      {:mox, "~> 1.0", only: :test},

      # Documentation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},

      # Code quality
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      "test.property": ["test --only property"],
      "test.unit": ["test --only unit"],
      quality: ["format --check-formatted", "credo --strict", "dialyzer"]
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

  defp docs do
    [
      main: "readme",
      output: "doc",
      formatters: ["html"],
      extras: [
        "README.md": [title: "Overview"],
        "CLAUDE.md": [title: "Development Guide"],
        "CHANGELOG.md": [title: "Changelog"]
      ],
      groups_for_extras: [
        "Getting Started": ~r/README|Overview/,
        Reference: ~r/CHANGELOG|Development/
      ],
      groups_for_modules: [
        "Main API": [
          PrismaticAlgorithms
        ],
        "Core": [
          ~r/^PrismaticAlgorithms\.Core\./
        ],
        "Preprocessing": [
          ~r/^PrismaticAlgorithms\.Preprocessing\./
        ],
        "Reduction": [
          ~r/^PrismaticAlgorithms\.Reduction\./
        ],
        "Calibration": [
          ~r/^PrismaticAlgorithms\.Calibration\./
        ],
        "Uncertainty": [
          ~r/^PrismaticAlgorithms\.Uncertainty\./
        ],
        "Sensitivity": [
          ~r/^PrismaticAlgorithms\.Sensitivity\./
        ],
        "Counterfactual": [
          ~r/^PrismaticAlgorithms\.Counterfactual\./
        ],
        "Integrity": [
          ~r/^PrismaticAlgorithms\.Integrity\./
        ],
        "Aggregation": [
          ~r/^PrismaticAlgorithms\.Aggregation\./
        ],
        "Drift": [
          ~r/^PrismaticAlgorithms\.Drift\./
        ],
        "Attribution": [
          ~r/^PrismaticAlgorithms\.Attribution\./
        ],
        "Backends": [
          ~r/^PrismaticAlgorithms\.Backend\./
        ]
      ],
      source_url: @source_url,
      source_ref: "v#{@version}",
      api_reference: true
    ]
  end
end
