defmodule PrismaticMycelialNx.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://gitlab.com/korczis/prismatic-platform"

  def project do
    [
      app: :prismatic_mycelial_nx,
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
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],

      # Documentation
      name: "Prismatic Mycelial NX",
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
      extra_applications: [:logger, :crypto],
      mod: {PrismaticMycelialNx.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Core dependencies
      {:flow, "~> 1.2"},
      {:broadway, "~> 1.0"},
      {:gen_stage, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},

      # Umbrella dependencies
      {:prismatic_core, in_umbrella: true},

      # Testing
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:benchee_json, "~> 1.0", only: [:dev, :test]},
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
      "test.all": ["test --include integration"],
      "test.property": ["test --only property"],
      "test.unit": ["test --only unit"],
      benchmark: ["run -e 'PrismaticMycelialNx.Benchmark.Suite.run_all()'"],
      "benchmark.ci": ["run -e 'PrismaticMycelialNx.Benchmark.Suite.run_ci()'"],
      quality: ["format --check-formatted", "credo --strict", "dialyzer"]
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: [
        "README.md",
        "ARCHITECTURE.md",
        "CHANGELOG.md"
      ],
      groups_for_modules: [
        "Core Protocols": [
          ~r/^PrismaticMycelialNx\.Core\.Protocols\./
        ],
        "Core Behaviours": [
          ~r/^PrismaticMycelialNx\.Core\.Behaviours\./
        ],
        "Graph Engine": [
          ~r/^PrismaticMycelialNx\.Graph\./
        ],
        "Cache System": [
          ~r/^PrismaticMycelialNx\.Cache\./
        ],
        "Flow Integration": [
          ~r/^PrismaticMycelialNx\.Flow\./
        ],
        "Broadway Integration": [
          ~r/^PrismaticMycelialNx\.Broadway\./
        ],
        "Metaprogramming": [
          ~r/^PrismaticMycelialNx\.Meta\./
        ],
        "Testing": [
          ~r/^PrismaticMycelialNx\.Testing\./
        ],
        "Benchmarking": [
          ~r/^PrismaticMycelialNx\.Benchmark\./
        ]
      ],
      source_url: @source_url,
      source_ref: "v#{@version}"
    ]
  end
end
