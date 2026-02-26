defmodule PrismaticCustomerSuccess.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_customer_success,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit]
      ],

      # Documentation
      name: "Prismatic Customer Success",
      description: "Enterprise customer success analytics and metrics tracking",
      docs: [
        main: "PrismaticCustomerSuccess",
        extras: ["README.md", "CHANGELOG.md"]
      ],

      # Package information
      package: [
        maintainers: ["OMEGA ALPHA SQUAD"],
        licenses: ["MIT"],
        links: %{
          "GitHub" => "https://github.com/korczis/prismatic-platform",
          "Docs" => "https://hexdocs.pm/prismatic_customer_success"
        }
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [
        "test.watch": :test,
        "test.coverage": :test,
        "test.coverage.html": :test,
        quality: :test,
        coveralls: :test,
        "coveralls.html": :test,
        "coveralls.json": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PrismaticCustomerSuccess.Application, []}
    ]
  end

  defp deps do
    [
      # Core dependencies
      {:ecto, "~> 3.11"},
      {:ecto_sql, "~> 3.11"},
      {:postgrex, "~> 0.17"},
      {:jason, "~> 1.4"},
      {:decimal, "~> 2.1"},
      {:timex, "~> 3.7"},

      # Analytics and metrics
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:statistics, "~> 0.6"},

      # Data processing
      {:flow, "~> 1.2"},
      {:nimble_csv, "~> 1.2"},
      {:statistex, "~> 1.0"},

      # Caching
      {:nebulex, "~> 2.5"},
      {:decorator, "~> 1.4"},
      {:telemetry_registry, "~> 0.3"},

      # HTTP client for external integrations
      {:req, "~> 0.5"},
      {:finch, "~> 0.18"},

      # Chart and visualization support
      {:vega_lite, "~> 0.1"},
      {:kino_vega_lite, "~> 0.1"},

      # Report generation
      {:pdf_generator, "~> 0.6"},
      {:nimble_publisher, "~> 1.0"},

      # Testing
      {:ex_machina, "~> 2.7", only: [:test]},
      {:faker, "~> 0.17", only: [:test]},
      {:mox, "~> 1.1", only: [:test]},

      # Development and testing
      {:excoveralls, "~> 0.18", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.31", only: [:dev], runtime: false}
    ]
  end

  defp aliases do
    [
      # Database
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],

      # Testing
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "test.watch": ["test.watch --stale"],
      "test.coverage": ["coveralls"],
      "test.coverage.html": ["coveralls.html"],

      # Quality
      quality: [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "dialyzer"
      ],

      # Metrics and analytics
      "metrics.collect": ["run -e PrismaticCustomerSuccess.MetricsCollector.collect_all()"],
      "metrics.report": ["run -e PrismaticCustomerSuccess.ReportGenerator.generate_daily_reports()"],

      # Dashboard
      "dashboard.seed": ["run priv/repo/dashboard_seeds.exs"],
      "dashboard.demo": ["run -e PrismaticCustomerSuccess.Dashboard.generate_demo_data()"]
    ]
  end

end