defmodule PrismaticUiComponents.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_ui_components,
      version: "0.6.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],
      dialyzer: [
        plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
        plt_add_apps: [:mix]
      ],
      aliases: aliases(),
      docs: [
        main: "PrismaticUiComponents",
        source_url: "https://github.com/prismatic-platform/prismatic-platform",
        extras: ["README.md"]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticUiComponents.Application, []}
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:phoenix, "~> 1.7"},
      {:phoenix_live_view, "~> 1.0"},
      {:floki, "~> 0.36", only: :test},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp aliases do
    [
      test: ["test --warnings-as-errors"],
      quality: [
        "format --check-formatted --dry-run",
        "deps.unlock --check-unused",
        "compile --warnings-as-errors --force",
        "credo --strict",
        "dialyzer",
        "test --warnings-as-errors"
      ]
    ]
  end
end