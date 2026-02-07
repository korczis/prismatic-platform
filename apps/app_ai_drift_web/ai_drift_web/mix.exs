defmodule AppAiDriftWeb.MixProject do
  use Mix.Project

  @version "0.1.0"
  @description "AI Drift Web Interface - Phoenix LiveView dashboards and API endpoints"

  def project do
    [
      app: :app_ai_drift_web,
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
      test_coverage: [tool: ExCoveralls]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {AppAiDriftWeb.Application, []}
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
      # Core dependency
      {:app_ai_drift, in_umbrella: true},
      {:prismatic_web, in_umbrella: true},

      # Phoenix framework
      {:phoenix, "~> 1.8.3"},
      {:phoenix_live_view, "~> 1.1.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_html_helpers, "~> 1.0"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_dashboard, "~> 0.8.3"},
      {:phoenix_ecto, "~> 4.5"},

      # Frontend
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1,
       override: true},

      # JSON API
      {:cors_plug, "~> 3.0"},
      {:plug_cowboy, "~> 2.6"},
      {:open_api_spex, "~> 3.22"},

      # Telemetry
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},

      # Testing and quality
      {:floki, ">= 0.36.0"},
      # {:phoenix_test, "~> 0.2", only: :test}, # DISABLED: incompatible with Phoenix 1.8.3 + Elixir 1.19
      {:wallaby, "~> 0.30", only: :test, runtime: false},
      {:excoveralls, "~> 0.14", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "assets.setup", "assets.build"],
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["tailwind ai_drift_web", "esbuild ai_drift_web"],
      "assets.deploy": [
        "tailwind ai_drift_web --minify",
        "esbuild ai_drift_web --minify",
        "phx.digest"
      ]
    ]
  end
end
