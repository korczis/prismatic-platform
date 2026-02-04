defmodule AiDriftStandalone.MixProject do
  use Mix.Project

  def project do
    [
      app: :ai_drift_standalone,
      version: "1.0.0",
      # Standalone non-umbrella paths
      config_path: "config/config.exs",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      listeners: [Phoenix.CodeReloader],
      description: "AI Drift Detection for Decision System Monitoring (Standalone)",
      docs: [
        main: "AiDriftStandalone",
        extras: ["README.md", "CLAUDE.md"]
      ]
    ]
  end

  def application do
    # Full functionality mode with real database
    [
      extra_applications: [:logger, :runtime_tools, :swoosh],
      mod: {AiDriftStandalone.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Phoenix for standalone web server
      {:phoenix, "~> 1.8.3"},
      {:phoenix_html, "~> 4.0"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.0"},
      {:bandit, "~> 1.5"},
      {:phoenix_live_dashboard, "~> 0.8"},

      # OpenAPI Documentation
      {:open_api_spex, "~> 3.12"},

      # CORS Support
      {:cors_plug, "~> 3.0"},

      # Telemetry
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},

      # JSON encoding
      {:jason, "~> 1.4"},

      # Database (Ecto)
      {:ecto_sql, "~> 3.12"},
      {:postgrex, "~> 0.19"},

      # HTTP client
      {:req, "~> 0.5"},
      {:httpoison, "~> 2.0"},

      # PDF generation (for reports)
      {:chromic_pdf, "~> 1.15"},

      # Archive/compression (for data export)
      {:zstream, "~> 0.6"},

      # Authentication/Security
      {:joken, "~> 2.6"},
      {:argon2_elixir, "~> 4.0"},

      # Email delivery (for notifications)
      {:swoosh, "~> 1.16"},

      # Statistics libraries
      {:statistics, "~> 0.6", optional: true},

      # Testing
      {:stream_data, "~> 1.0", only: [:test, :dev]},
      {:mox, "~> 1.0", only: :test},
      {:ex_machina, "~> 2.7", only: :test},

      # Benchmarking
      {:benchee, "~> 1.0", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]},

      # Code quality
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end
end