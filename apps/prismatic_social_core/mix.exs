defmodule PrismaticSocialCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_social_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticSocialCore.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Database
      {:ecto_sql, "~> 3.12"},

      # State machine for orchestrator FSM
      {:gen_state_machine, "~> 3.0"},

      # Telemetry for observability
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.1"},

      # Event bus via Phoenix PubSub
      {:phoenix_pubsub, "~> 2.1"},

      # JSON encoding/decoding
      {:jason, "~> 1.4"},

      # Testing
      {:mox, "~> 1.0", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end
end
