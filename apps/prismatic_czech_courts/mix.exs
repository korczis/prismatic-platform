defmodule PrismaticCzechCourts.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_czech_courts,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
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
      mod: {PrismaticCzechCourts.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      # HTTP Clients
      {:req, "~> 0.4"},
      {:tesla, "~> 1.8"},
      {:finch, "~> 0.18"},

      # Parsing
      {:floki, "~> 0.35"},
      {:jason, "~> 1.4"},

      # Job Processing
      {:oban, "~> 2.17"},

      # Database
      {:ecto_sql, "~> 3.10"},
      {:postgrex, ">= 0.0.0"},

      # Telemetry
      {:telemetry, "~> 1.2"},
      {:telemetry_metrics, "~> 1.0"},

      # ML/NLP - Local NER with Bumblebee
      # Bumblebee requires Axon ~> 0.7.0 but platform has 0.8.0 - use umbrella dep when resolved
      # {:bumblebee, "~> 0.6"},
      # For now, use prismatic_property_intelligence for Nx/EXLA access
      # Note: Commented out for production builds - prismatic_property_intelligence is removed
      # from production Docker image due to ML dependencies. Use Code.ensure_loaded?/1 at runtime.
      # {:prismatic_property_intelligence, in_umbrella: true},

      # Streaming
      {:flow, "~> 1.2"},

      # Umbrella deps
      # Required for Prismatic.Repo in Oban config
      {:prismatic, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},

      # Testing
      {:ex_machina, "~> 2.7", only: :test},
      {:mox, "~> 1.1", only: :test}

      # Search dependency disabled due to HTTPoison version conflict
      # The meilisearch library requires HTTPoison ~> 1.8 but the platform uses 2.2.3
      # Reference: PLAT-1224 - HTTPoison conflict with OpenAI dependency
      # {:meilisearch, "~> 0.20.0"}
    ]
  end
end
