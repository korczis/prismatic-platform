defmodule PrismaticPatterns.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_patterns,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      aliases: aliases(),
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        flags: [:unmatched_returns, :error_handling, :underspecs]
      ],
      compilers: Mix.compilers()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticPatterns.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18.0", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:telemetry, "~> 1.3"}
    ]
  end

  defp aliases do
    [
      quality: [
        "compile --warnings-as-errors --force",
        "format --check-formatted",
        "credo --strict",
        "dialyzer"
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [
        test: :test,
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        quality: :test
      ]
    ]
  end
end
