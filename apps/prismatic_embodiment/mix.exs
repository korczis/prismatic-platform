defmodule PrismaticEmbodiment.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_embodiment,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      elixirc_options: [warnings_as_errors: Mix.env() == :prod],
      start_permanent: Mix.env() == :prod,
      dialyzer: [plt_file: {:no_warn, "priv/plts/dialyzer.plt"}],
      test_coverage: [tool: ExCoveralls],
      deps: deps()
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticEmbodiment.Application, []}
    ]
  end

  defp deps do
    [
      {:app_ai_evo_monitor, in_umbrella: true},
      {:ai_drift, in_umbrella: true},
      {:prismatic_telemetry, in_umbrella: true},
      {:prismatic_audio, in_umbrella: true},
      {:prismatic_ai_alignment_core, in_umbrella: true},
      {:ecto, "~> 3.13"},
      {:ecto_sql, "~> 3.11"},
      {:phoenix_pubsub, "~> 2.1"},
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.2"},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false}
    ]
  end
end
