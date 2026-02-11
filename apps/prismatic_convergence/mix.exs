defmodule PrismaticConvergence.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_convergence,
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
      description: "Cross-domain convergence pipelines for Prismatic Platform",
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix, :ex_unit]
      ],
      docs: [
        main: "PrismaticConvergence",
        extras: ["README.md"]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticConvergence.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Umbrella dependencies
      {:prismatic_perimeter, in_umbrella: true},
      {:prismatic_dd, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      {:prismatic_api, in_umbrella: true},

      # Telemetry
      {:telemetry, "~> 1.2"},

      # JSON encoding
      {:jason, "~> 1.4"},

      # Testing
      {:stream_data, "~> 1.0", only: [:test, :dev]}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      quality: [
        "compile --warnings-as-errors --force",
        "credo --strict",
        "test"
      ]
    ]
  end
end
