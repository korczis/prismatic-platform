defmodule Prismatic.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic,
      version: "0.6.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      test_coverage: [tool: ExCoveralls],
      aliases: aliases(),
      deps: deps(),
      cli: cli()
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {Prismatic.Application, []},
      extra_applications: [:logger, :runtime_tools, :tools]
    ]
  end

  # Specifies which paths to compile per environment.
  # NOTE: "lib" is walked recursively by the compiler, so "lib/dev" is already
  # included when "lib" is listed. Listing both caused double-compilation of
  # lib/dev/ files, which triggered cascading "redefining module" warnings
  # (e.g., Prismatic.Evidence.Node, Prismatic.DataSources.Connectors.CzechAres).
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(:dev), do: ["lib"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      # Core shared functionality
      {:prismatic_core, in_umbrella: true},

      # NABLA epistemic framework
      {:prismatic_nabla, in_umbrella: true},

      # Intelligence decision engine (Bayesian, Monte Carlo, Competing Hypotheses)
      {:prismatic_intelligence, in_umbrella: true},

      # Decision Integrity Layer (14-invariant sealed envelopes)
      {:prismatic_bifurcation, in_umbrella: true},

      # Kernel and Web dependencies (required for EventStore, ValidationSession, etc.)
      {:prismatic_kernel, in_umbrella: true},

      # Storage system - 6-ADAPTER POLYGLOT ECOSYSTEM (ARCHER SUPREME)
      {:prismatic_storage, in_umbrella: true},
      {:prismatic_storage_core, in_umbrella: true},
      {:prismatic_storage_ets, in_umbrella: true},
      {:prismatic_storage_duckdb, in_umbrella: true},
      {:prismatic_storage_ecto, in_umbrella: true},
      {:prismatic_storage_meilisearch, in_umbrella: true},
      {:prismatic_storage_kuzudb, in_umbrella: true},
      {:prismatic_storage_redis, in_umbrella: true},

      # Agent system
      {:prismatic_agents, in_umbrella: true},

      # MCP system
      {:prismatic_mcp, in_umbrella: true},

      # IR/PVM system for reasoning
      {:prismatic_ir_pvm, in_umbrella: true},

      # Quality Intelligence system
      {:prismatic_quality_intelligence, in_umbrella: true},

      # OSINT sources (Czech registries, etc.)
      {:prismatic_osint_sources, in_umbrella: true},

      # ADR-028 provenance spine (artifacts/assertions custody chain) — used
      # directly by Agents.Osint.CzechBusiness to persist raw ARES responses.
      {:prismatic_osint_core, in_umbrella: true},

      # Due diligence bulk processing (mix dd.seed.* tasks)
      {:prismatic_dd, in_umbrella: true},

      # Power graph analysis (for crisis intelligence integration)
      {:prismatic_power_graph, in_umbrella: true},

      # Database and messaging
      {:dns_cluster, "~> 0.2.0"},
      # NOTE: this app deliberately does NOT depend on :phoenix. It is the domain
      # core; web concerns belong in apps/prismatic_web. Error/pattern events are
      # published as plain domain tuples over :phoenix_pubsub — see
      # error_ledger/logger_backend.ex — rather than through PrismaticWeb.Endpoint.
      {:phoenix_pubsub, "~> 2.1"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, ">= 0.0.0"},
      {:geo_postgis, "~> 3.4"},

      # Serialization and HTTP
      {:jason, "~> 1.2"},
      {:msgpax, "~> 2.3"},
      {:swoosh, "~> 1.16"},
      {:req, "~> 0.5"},
      {:httpoison, "~> 2.0"},
      {:floki, ">= 0.36.0"},
      {:yaml_elixir, "~> 2.9"},

      # Streaming and parallel processing
      {:flow, "~> 1.2"},
      {:gen_stage, "~> 1.2"},
      {:broadway, "~> 1.1"},

      # Caching
      {:ets, "~> 0.9.0"},
      {:cachex, "~> 3.6"},
      {:redix, "~> 1.5"},
      {:castore, "~> 1.0"},

      # Pagination
      {:scrivener_ecto, "~> 2.7"},

      # CSV parsing
      {:nimble_csv, "~> 1.2"},

      # Network types
      {:ecto_network, "~> 1.5"},

      # LLM Provider Libraries
      {:openai, "~> 0.6.2"},
      {:anthropix, "~> 0.6.2"},

      # Date/Time handling
      {:timex, "~> 3.7"},

      # Authentication
      {:bcrypt_elixir, "~> 3.0"},

      # Background job processing
      {:oban, "~> 2.18"},

      # Distributed systems support
      {:horde, "~> 0.10"},
      {:libcluster, "~> 3.4"},

      # ML dependencies
      {:nx, "~> 0.7"},
      {:axon, "~> 0.6"},

      # PDF generation (optional - ChromicPDF for high-quality PDF export)
      {:chromic_pdf, "~> 1.17", optional: true},

      # MaxMind GeoIP2 / GeoLite2 for IP geolocation (HAWKEYE enrichment)
      {:geolix, "~> 2.0"},
      {:geolix_adapter_mmdb2, "~> 0.6.0"},

      # Development and testing
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.16", only: :test},

      # Performance benchmarking (NO MERCY MODE)
      {:benchee, "~> 1.3", only: [:test, :dev]},
      {:benchee_html, "~> 1.0", only: [:test, :dev]}
    ]
  end

  # CLI configuration for preferred environments
  defp cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "coveralls.json": :test
      ]
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run #{__DIR__}/priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end
end
