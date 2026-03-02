defmodule PrismaticResilience.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_resilience,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      dialyzer: [plt_add_apps: [:ex_unit]],
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.html": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticResilience.Application, []}
    ]
  end

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      {:telemetry, "~> 1.2"},
      {:jason, "~> 1.4"}
    ]
  end
end
