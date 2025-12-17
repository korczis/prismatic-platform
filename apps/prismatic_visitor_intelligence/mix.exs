defmodule PrismaticVisitorIntelligence.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_visitor_intelligence,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {PrismaticVisitorIntelligence.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},

      # Database
      {:ecto_sql, "~> 3.11"},
      {:postgrex, "~> 0.17"},

      # Streaming & Backpressure
      {:broadway, "~> 1.0"},
      {:gen_stage, "~> 1.2"},
      {:flow, "~> 1.2"},

      # Background Jobs
      {:oban, "~> 2.17"},

      # HTTP Client
      {:req, "~> 0.5"},
      {:finch, "~> 0.18"},
      {:httpoison, "~> 2.0"},

      # JSON
      {:jason, "~> 1.4"},

      # Telemetry
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},

      # IP Processing
      {:inet_cidr, "~> 1.0"},

      # Testing
      {:ex_machina, "~> 2.7", only: :test},
      {:mox, "~> 1.1", only: :test},
      {:bypass, "~> 2.1", only: :test},
      {:stream_data, "~> 1.1", only: [:dev, :test]},
      {:wallaby, "~> 0.30", only: :test, runtime: false},
      {:cowboy, "~> 2.10", only: [:test, :dev]},

      # Benchmarking
      {:benchee, "~> 1.3", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]}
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

  defp docs do
    [
      main: "readme",
      extras: ["README.md", "CLAUDE.md"]
    ]
  end
end
