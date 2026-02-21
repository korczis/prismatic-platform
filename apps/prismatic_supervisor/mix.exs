defmodule PrismaticSupervisor.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_supervisor,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Quality
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],

      # Documentation
      name: "PrismaticSupervisor",
      source_url: "https://github.com/korczis/prismatic-platform",
      docs: [
        main: "PrismaticSupervisor",
        extras: ["README.md", "CLAUDE.md"]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticSupervisor.Application, []}
    ]
  end

  defp deps do
    [
      # Internal dependencies
      {:prismatic_core, in_umbrella: true},

      # External dependencies - Registry backends
      {:horde, "~> 0.9.0"},
      {:libcluster, "~> 3.3"},

      # Development and testing
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:mox, "~> 1.1", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"],
      quality: ["format", "credo --strict", "dialyzer"],
      "quality.ci": ["format --check-formatted", "credo --strict", "dialyzer"]
    ]
  end

  defp dialyzer do
    [
      plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
      plt_add_apps: [:mix, :ex_unit],
      flags: [
        :error_handling,
        :unknown,
        :unmatched_returns,
        :underspecs
      ]
    ]
  end
end
