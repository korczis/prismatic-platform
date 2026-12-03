defmodule AppIde.MixProject do
  use Mix.Project

  @version "0.1.0"
  @description "Browser-based Claude Code IDE - Secure job-based interface for AI-assisted development"

  def project do
    [
      app: :app_ide,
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
        plt_add_apps: [:mix, :ex_unit],
        plt_file: {:no_warn, "priv/plts/dialyzer.plt"}
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {AppIde.Application, []}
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

  defp deps do
    [
      # Core umbrella dependencies
      {:prismatic_kernel, in_umbrella: true},
      {:prismatic_core, in_umbrella: true},
      {:prismatic_telemetry, in_umbrella: true},

      # Phoenix framework
      {:phoenix, "~> 1.8.3"},
      {:phoenix_live_view, "~> 1.1.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_html_helpers, "~> 1.0"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_dashboard, "~> 0.8.3"},

      # Frontend
      {:heroicons, "~> 0.5.7"},

      # HTTP server
      {:bandit, "~> 1.5"},

      # JSON
      {:jason, "~> 1.2"},

      # PubSub
      {:phoenix_pubsub, "~> 2.1"},

      # Telemetry
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},

      # Internationalization
      {:gettext, "~> 0.26"},

      # Testing and quality
      {:excoveralls, "~> 0.14", only: :test},
      {:credo, "~> 1.6", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.2", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.11", only: [:dev, :test], runtime: false},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:lazy_html, ">= 0.1.0", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "assets.setup", "assets.build"],
      "assets.setup": ["cmd --cd assets npm ci --no-audit --no-fund"],
      "assets.build": ["cmd --cd assets npm run build"],
      "assets.deploy": ["cmd --cd assets npm run deploy", "phx.digest"],
      test: ["test"],
      quality: [
        "compile --warnings-as-errors",
        "credo --strict",
        "test"
      ]
    ]
  end
end
