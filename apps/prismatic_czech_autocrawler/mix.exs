defmodule PrismaticCzechAutocrawler.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_czech_autocrawler,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
      test_coverage: [
        tool: ExCoveralls,
        minimum_coverage: 100,
        output: "cover",
        html_output: "cover",
        export: "none",
        fail_on_minimum: true
      ]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {PrismaticCzechAutocrawler.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # Core dependencies
      {:jason, "~> 1.4"},
      {:req, "~> 0.4"},
      {:floki, "~> 0.35"},
      {:nimble_csv, "~> 1.2"},

      # OTP and streaming
      {:broadway, "~> 1.1"},
      {:gen_stage, "~> 1.2"},
      {:flow, "~> 1.2"},

      # Database and search
      {:ecto, "~> 3.11"},
      # Note: meilisearch package removed - use prismatic_storage_meilisearch umbrella adapter instead

      # Testing and benchmarking
      {:benchee, "~> 1.3", only: [:dev, :test]},
      {:stream_data, "~> 1.0", only: [:test]},
      {:excoveralls, "~> 0.18", only: :test},
      {:bypass, "~> 2.1", only: [:test]},

      # Umbrella dependencies
      {:prismatic, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_meilisearch, in_umbrella: true}
    ]
  end
end
