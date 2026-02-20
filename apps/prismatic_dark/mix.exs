defmodule PrismaticDark.MixProject do
  use Mix.Project

  @version "0.1.0"
  @description "PrismaticDark Reference - Educational surveillance simulation system with strict ethical constraints"

  def project do
    [
      app: :prismatic_dark,
      version: @version,
      description: @description,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      docs: docs(),
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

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

  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticDark.Application, []}
    ]
  end

  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:telemetry, "~> 1.0"},

      # Phoenix/Plug for web interface
      {:phoenix, "~> 1.7"},
      {:phoenix_html, "~> 4.0"},
      {:phoenix_live_view, "~> 1.0"},
      {:phoenix_html_helpers, "~> 1.0"},
      {:phoenix_live_dashboard, "~> 0.8"},
      {:plug_cowboy, "~> 2.5"},
      {:gettext, "~> 0.20"},

      # Synthetic data generation
      {:faker, "~> 0.17", only: :test},
      {:uuid, "~> 1.1"},

      # Security and isolation
      {:bcrypt_elixir, "~> 3.0"},

      # Documentation and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},

      # Property-based testing
      {:stream_data, "~> 1.0", only: :test},

      # LiveView testing requirement
      {:lazy_html, ">= 0.1.0", only: :test}
    ]
  end

  defp docs do
    [
      name: "PrismaticDark Reference",
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://prismatic-prod.fly.dev",
      main: "readme",
      extras: ["README.md"]
    ]
  end

  defp dialyzer do
    [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      flags: [:error_handling, :race_conditions, :underspecs]
    ]
  end
end
