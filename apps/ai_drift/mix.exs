defmodule AiDrift.MixProject do
  use Mix.Project

  def project do
    [
      app: :ai_drift,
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
      mod: {AiDrift.Application, []}
    ]
  end

  defp deps do
    [
      {:prismatic_algorithms, in_umbrella: true},
      {:app_ai_evo_monitor, in_umbrella: true},
      {:ecto_sql, "~> 3.11"},
      {:postgrex, "~> 0.17"},
      {:jason, "~> 1.4"},
      {:stream_data, "~> 1.1", only: [:test, :dev]}
    ]
  end
end
