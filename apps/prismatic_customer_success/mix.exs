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
      name: "Prismatic Customer Success - OMEGA OSCAR Transcendence",
      description: "Revolutionary customer success transcendence platform achieving 99%+ satisfaction and 95%+ loyalty through autonomous optimization",
      docs: [
        main: "PrismaticCustomerSuccess",
        extras: ["README.md", "CHANGELOG.md"]
      ],

      # Package information
      package: [
        maintainers: ["OMEGA OSCAR SQUAD"],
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

      # Phoenix for PubSub
      {:phoenix, "~> 1.7"},
      {:phoenix_pubsub, "~> 2.1"},

      # Analytics and transcendence metrics
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:statistics, "~> 0.6"},

      # Data processing and AI optimization
      {:flow, "~> 1.2"},
      {:nimble_csv, "~> 1.2"},
      {:statistex, "~> 1.0"},

      # Caching for high-performance optimization
      {:nebulex, "~> 2.5"},
      {:decorator, "~> 1.4"},
      {:telemetry_registry, "~> 0.3"},

      # HTTP client for transcendence integrations
      {:req, "~> 0.5"},
      {:finch, "~> 0.18"},

      # Visualization for transcendence dashboards
      {:vega_lite, "~> 0.1"},
      {:kino_vega_lite, "~> 0.1"},

      # Report generation for transcendence analytics
      {:pdf_generator, "~> 0.6"},
      {:nimble_publisher, "~> 1.0"},

      # Testing transcendence scenarios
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

      # Transcendence operations
      "transcendence.deploy": ["run -e \"customer_id = 'demo-customer'; context = %{industry: \\\"Financial Services\\\", satisfaction_target: 99.5}; PrismaticCustomerSuccess.deploy_transcendent_success(customer_id, context)\""],
      "transcendence.status": ["run -e PrismaticCustomerSuccess.get_platform_transcendence_status()"],
      "transcendence.optimize": ["run -e \"PrismaticCustomerSuccess.optimize_customer_experience('demo-customer')\""],

      # Metrics and analytics
      "metrics.transcendence": ["run -e \"PrismaticCustomerSuccess.get_transcendence_metrics('demo-customer')\""],
      "metrics.prediction": ["run -e \"PrismaticCustomerSuccess.predict_customer_success_journey('demo-customer', 12)\""],

      # Dashboard and demo
      "dashboard.seed": ["run priv/repo/dashboard_seeds.exs"],
      "dashboard.demo": ["run -e PrismaticCustomerSuccess.Dashboard.generate_demo_data()"]
    ]
  end

end