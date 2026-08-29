defmodule PrismaticTelemetry.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_telemetry,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Documentation
      docs: [
        main: "PrismaticTelemetry",
        extras: ["README.md"]
      ],

      # Testing
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticTelemetry.Application, []}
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

  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.0"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      # PubSub, not the web framework. crash_loop_detector.ex and
      # platform_health_aggregator.ex publish/subscribe domain events on
      # Prismatic.PubSub. This app previously reached :phoenix_pubsub only
      # TRANSITIVELY through :phoenix_live_view; dropping that (see note below) removed
      # the path and produced 9 "Phoenix.PubSub.* is undefined" warnings that
      # `mix compile --warnings-as-errors` did NOT surface because the app was already
      # built. Declared explicitly because the code genuinely uses it.
      {:phoenix_pubsub, "~> 2.1"},
      # NOTE: no :phoenix_live_view here on purpose. This is a domain app; its three
      # *_dashboard_live.ex modules were unrouted duplicates of routed LiveViews that
      # already exist in apps/prismatic_web (MonitoringLive, ObservabilityLive,
      # TelemetryDashboardLive) and have been deleted. Web code belongs in a *_web app.

      # Enhanced monitoring dependencies (conditional for compatibility)
      {:telemetry_metrics_prometheus_core, "~> 1.2"},
      # {:phoenix_live_dashboard, "~> 0.8"},
      # {:plug_cowboy, "~> 2.7"},

      # Development and testing
      {:ex_doc, "~> 0.35", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    []
  end
end
