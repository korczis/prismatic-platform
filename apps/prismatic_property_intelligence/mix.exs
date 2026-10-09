defmodule PrismaticPropertyIntelligence.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/yourusername/prismatic-platform"

  def project do
    [
      app: :prismatic_property_intelligence,
      version: @version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      # NMND: NO MERCY test coverage enforcement
      test_coverage: [
        tool: ExCoveralls,
        minimum_coverage: 100,
        output: "cover",
        html_output: "cover",
        export: "none",
        fail_on_minimum: true
      ],
      docs: docs(),
      description: description(),
      package: package()
    ]
  end

  def application do
    [
      mod: {PrismaticPropertyIntelligence.Application, []},
      extra_applications: [:logger, :runtime_tools, :ssl, :crypto]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:prismatic_core, in_umbrella: true},
      # HTTP client
      {:tesla, "~> 1.8"},
      {:hackney, "~> 1.18"},
      {:jason, "~> 1.4"},

      # HTML parsing
      {:floki, "~> 0.38.0"},

      # Caching and rate limiting
      {:cachex, "~> 3.6"},

      # Machine Learning
      {:nx, "~> 0.7"},
      {:exla, "~> 0.7", optional: true},
      {:axon, "~> 0.6"},
      {:scholar, "~> 0.3"},
      {:explorer, "~> 0.13"},
      {:polaris, "~> 0.1"},

      # Storage (will use PrismaticStorage once available)
      # {:prismatic_storage, in_umbrella: true},

      # Testing
      {:ex_machina, "~> 2.7", only: :test},
      {:faker, "~> 0.17", only: :test},
      {:bypass, "~> 2.1", only: :test},

      # Documentation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},

      # Code quality
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      # NMND: Coverage enforcement aliases
      "test.coverage": ["coveralls.html --warnings-as-errors"],
      "test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
      "test.enforce": ["test --cover --warnings-as-errors", "coveralls"],
      setup: ["deps.get"],
      test: ["test"],
      "test.watch": ["test.watch"],
      quality: ["format --check-formatted", "credo --strict", "dialyzer"]
    ]
  end

  defp docs do
    [
      main: "PrismaticPropertyIntelligence",
      source_url: @source_url,
      source_ref: "v#{@version}",
      extras: ["README.md"],
      groups_for_modules: [
        "Core API": [
          PrismaticPropertyIntelligence
        ],
        Clients: [
          PrismaticPropertyIntelligence.CUZKClient
        ],
        Crawlers: [
          PrismaticPropertyIntelligence.PropertyCrawler
        ],
        Agents: [
          PrismaticPropertyIntelligence.ValuationAgent
        ],
        "Data Services": [
          PrismaticPropertyIntelligence.MarketData,
          PrismaticPropertyIntelligence.Storage
        ],
        Infrastructure: [
          PrismaticPropertyIntelligence.RateLimiter,
          PrismaticPropertyIntelligence.Application
        ]
      ]
    ]
  end

  defp description do
    """
    Czech Property Intelligence System for automated real estate data collection,
    cadastral registry access, and property valuation.
    """
  end

  defp package do
    [
      name: "prismatic_property_intelligence",
      maintainers: ["Prismatic Team"],
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url
      }
    ]
  end
end
