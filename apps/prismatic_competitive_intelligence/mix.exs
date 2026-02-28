defmodule PrismaticCompetitiveIntelligence.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_competitive_intelligence,
      version: "1.0.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      dialyzer: dialyzer(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto, :inets, :ssl, :public_key],
      mod: {PrismaticCompetitiveIntelligence.Application, []}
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
      {:tesla, "~> 1.8"},
      {:hackney, "~> 1.18"},

      # Time and date handling
      {:timex, "~> 3.7"},

      # HTTP client and web scraping
      {:floki, "~> 0.35"},
      {:req, "~> 0.4"},

      # Data processing and analysis
      {:nx, "~> 0.6"},
      {:scholar, "~> 0.2"},

      # Caching and storage
      {:cachex, "~> 3.6"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:excoveralls, "~> 0.18", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test --warnings-as-errors"],
      quality: ["compile --warnings-as-errors", "credo --strict", "dialyzer"],
      "ci.quality": ["quality"],
      "ci.test": ["test --cover"],
      docs: ["docs --formatter html"]
    ]
  end

  defp dialyzer do
    [
      plt_add_apps: [:ex_unit, :mix],
      plt_core_path: "../../priv/plts",
      plt_file: {:no_warn, "../../priv/plts/dialyzer.plt"},
      flags: [
        :error_handling,
        :race_conditions,
        :underspecs,
        :unknown
      ],
      ignore_warnings: "../../dialyzer_ignore.exs"
    ]
  end
end
