defmodule AppAiDrift.MixProject do
  use Mix.Project

  @version "0.1.0"
  @description "AI Drift Detection and Monitoring Platform - Detects and tracks drift in AI system behavior"

  def project do
    [
      app: :app_ai_drift,
      version: @version,
      description: @description,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_add_apps: [:mix],
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"}
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :runtime_tools, :os_mon],
      mod: {AppAiDrift.Application, []}
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core umbrella dependencies
      {:prismatic_kernel, in_umbrella: true},
      {:prismatic_core, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ecto, in_umbrella: true},
      {:prismatic_telemetry, in_umbrella: true},

      # Database and storage
      {:ecto_sql, "~> 3.9"},
      {:postgrex, "~> 0.16"},
      {:jason, "~> 1.2"},
      {:phoenix_pubsub, "~> 2.1"},

      # HTTP client for webhooks
      {:req, "~> 0.5"},

      # Data processing
      {:nimble_csv, "~> 1.2"},
      {:timex, "~> 3.7"},
      {:decimal, "~> 2.0"},

      # Background job processing
      {:oban, "~> 2.18"},

      # Statistical libraries for drift detection
      {:libgraph, "~> 0.16"},

      # Testing and quality
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:ex_machina, "~> 2.7", only: :test},
      {:excoveralls, "~> 0.14", only: :test},
      {:credo, "~> 1.6", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.2", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.11", only: [:dev, :test], runtime: false}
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
