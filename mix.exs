defmodule Prismatic.Umbrella.MixProject do
  use Mix.Project

  # Load shared helpers for configuration consistency
  Code.require_file("escript/build/mix_helpers.exs", __DIR__)

  def project do
    [
      apps_path: "apps",
      version: "0.3.0",
      elixir: ">= 1.17.0",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      listeners: [Phoenix.CodeReloader],
      releases: releases(),

      # ✨ NEW: Compiler options for maximum strictness and developer experience
      elixirc_options: elixirc_options(Mix.env()),

      # ✨ NEW: Consolidate protocols for production performance
      # Disabled for dev AND test to avoid protocol consolidation race conditions in large umbrella
      consolidate_protocols: Mix.env() == :prod,

      # ✨ NEW: Enable SASL reports for better error tracking
      extra_applications: [:logger, :sasl],

      # 🎯 ARCHER SUPREME: Universal Dialyzer Configuration
      dialyzer: dialyzer_config(),

      # Enhanced test coverage configuration
      test_coverage: [
        tool: ExCoveralls,
        summary: [threshold: 80],
        ignore_modules: [
          ~r/\.Repo$/,
          ~r/\.Endpoint$/,
          ~r/\.Application$/,
          ~r/\.Migrations\./
        ]
      ],
      preferred_cli_env: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "coveralls.json": :test,
        "coveralls.xml": :test,
        "coveralls.github": :test,
        "coveralls.lcov": :test,
        "test.all": :test,
        "test.unit": :test,
        "test.integration": :test,
        "test.e2e": :test,
        "test.property": :test,
        "test.contract": :test,
        "test.performance": :test,
        "test.watch": :test,
        "quick.check": :dev,
        "quick.fix": :dev,
        ci: :test,
        "ci.full": :test
      ],

      # ✨ NEW: Dialyzer configuration for static analysis
      dialyzer: dialyzer_config(),

      # ✨ NEW: Documentation generation
      docs: docs_config()
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Dependencies can be Hex packages:
  #
  #   {:mydep, "~> 0.3.0"}
  #
  # Or git/path repositories:
  #
  #   {:mydep, git: "https://github.com/elixir-lang/mydep.git", tag: "0.1.0"}
  #
  # Type "mix help deps" for more examples and options.
  #
  # Dependencies listed here are available only for this project
  # and cannot be accessed from applications inside the apps/ folder.
  defp deps do
    [
      # Required to run "mix format" on ~H/.heex files from the umbrella root
      {:phoenix_live_view, ">= 0.0.0"},

      # HTTP client for LLM provider integrations
      {:req, "~> 0.5"},

      # CSV processing for data export
      {:csv, "~> 3.2"},

      # Fault tolerance libraries
      {:retry, "~> 0.19"},
      # Exponential backoff for retries
      {:fuse, "~> 2.5"},
      # Circuit breakers for fault isolation

      # Development and quality tools
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:styler, "~> 1.0", only: [:dev, :test], runtime: false},
      {:bunt, "~> 1.0", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},

      # Test coverage
      {:excoveralls, "~> 0.18", only: :test},

      # Property-based testing
      {:stream_data, "~> 1.1", only: [:test, :dev], override: true},
      {:propcheck, "~> 1.4", only: [:test, :dev]},

      # Mocking for tests
      {:mock, "~> 0.3.8", only: :test},

      # ✨ NEW: Real backend integration testing (ARCHER SUPREME)
      # Docker containers for real backends
      {:testcontainers, "~> 1.8", only: :test},
      # Temporary files
      {:briefly, "~> 0.4", only: :test},
      # Realistic test data
      {:faker, "~> 0.17", only: :test},

      # YAML fixture loading for E2E tests (no :only - used by umbrella apps)
      {:yaml_elixir, "~> 2.11"},

      # Security audit
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.13", only: [:dev, :test], runtime: false},

      # ✨ NEW: Performance monitoring and profiling
      {:benchee, "~> 1.3", only: [:dev, :test], runtime: false},
      {:benchee_html, "~> 1.0", only: [:dev, :test], runtime: false},
      {:benchee_json, "~> 1.0", only: [:dev, :test], runtime: false},

      # ✨ NEW: Profiling tools
      {:eflame, "~> 1.0", only: [:dev, :test]},
      {:exprof, "~> 0.2", only: [:dev, :test]},

      # ✨ NEW: Memory profiling and debugging
      {:recon, "~> 2.5", only: [:dev, :test]},

      # ✨ NEW: Test watching and notifications
      {:mix_test_watch, "~> 1.1", only: [:dev, :test], runtime: false},
      {:ex_unit_notifier, "~> 1.3", only: :test, runtime: false}
    ]
  end

  # ✨ NEW: Environment-specific compiler options
  defp elixirc_options(:dev) do
    [
      # Maximum warnings - catch everything early
      # Don't block compilation
      warnings_as_errors: false,
      all_warnings: true,
      ignore_module_conflict: false,
      debug_info: true,

      # Long deprecation warnings for better context
      no_warn_undefined: [],

      # Parser options
      columns: true,
      relative_paths: true
    ]
  end

  defp elixirc_options(:test) do
    [
      # Strict warnings but allow compilation
      warnings_as_errors: false,
      all_warnings: true,
      debug_info: true,
      columns: true,
      relative_paths: true
    ]
  end

  defp elixirc_options(:prod) do
    [
      # Production - warnings as errors
      warnings_as_errors: true,
      all_warnings: true,
      # Smaller releases
      debug_info: false,
      columns: true,
      relative_paths: false
    ]
  end

  defp elixirc_options(_), do: elixirc_options(:dev)

  # ✨ NEW: Dialyzer configuration
  defp dialyzer_config do
    [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      plt_add_apps: [:mix, :ex_unit],
      plt_core_path: "priv/plts",
      plt_local_path: "priv/plts",

      # Dialyzer flags for strict typespec enforcement
      flags: [
        # Warn for functions that only return by exception
        :error_handling,
        # Warn about functions without @spec or with incorrect specs
        :underspecs,
        # Warn about ignored return values
        :unmatched_returns,
        # Warn about unknown functions/types
        :unknown
      ],

      # Ignore warnings from dependencies
      ignore_warnings: ".dialyzer_ignore.exs"
    ]
  end

  # ✨ NEW: Documentation configuration
  defp docs_config do
    [
      main: "readme",
      name: "Prismatic Platform",
      source_url: "https://github.com/your-org/prismatic-platform",
      homepage_url: "https://github.com/your-org/prismatic-platform",
      extras: [
        "README.md",
        "CLAUDE.md",
        "CHANGELOG.md"
      ],
      groups_for_modules: [
        "Storage Core": ~r/PrismaticStorageCore/,
        "Storage Adapters": ~r/PrismaticStorage(Ets|Ecto|Meilisearch|Redis|KuzuDB)/,
        "LLM & Agents": ~r/Prismatic(Agents|LLM)/,
        "OSINT Intelligence": ~r/Prismatic.*OSINT/,
        "Web Interface": ~r/PrismaticWeb/,
        "Czech Legal": ~r/Prismatic.*Czech/,
        "Property Intelligence": ~r/PrismaticProperty/
      ]
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  #
  # Aliases listed here are available only for this project
  # and cannot be accessed from applications inside the apps/ folder.
  defp aliases do
    [
      # run `mix setup` in all child apps
      setup: ["cmd mix setup"],

      # ✨ Enhanced precommit with stricter checks
      precommit: [
        "compile --warnings-as-errors",
        "deps.unlock --unused",
        "format",
        "credo --strict",
        "dialyzer --quiet",
        "test"
      ],
      docs: ["docs", "cmd mix docs"],
      quality: ["format", "credo --strict", "dialyzer"],

      # 🎯 ARCHER SUPREME: Brutal One-Liner Archive + Claude Deployment
      archive: ["prismatic.archive"],
      "archive.claude": ["prismatic.archive --claude"],
      "archive.brutal": ["prismatic.archive --brutal"],
      "archive.s3": ["prismatic.archive --upload s3"],
      "deploy.claude": ["prismatic.archive --claude"],
      backup: ["prismatic.archive --upload s3"],

      # Static Hygiene Gates (Memory Safety + Performance)
      "hygiene.scan": ["cmd bash $PWD/scripts/hygiene-check.sh"],
      "hygiene.strict": ["cmd bash $PWD/scripts/hygiene-check.sh --strict"],
      "pre.commit": [
        "format --check-formatted",
        "compile --warnings-as-errors",
        "credo --strict",
        "hygiene.strict"
      ],
      "docs.serve": ["docs", "cmd --app prismatic_web mix phx.server"],

      # ✨ NEW: Dependency management
      "deps.clean": ["deps.clean --unused --unlock"],
      "deps.update": ["deps.update --all"],
      "deps.audit": ["hex.audit", "deps.unlock --check-unused", "deps.tree"],
      "deps.outdated": ["hex.outdated"],
      "deps.update.check": ["deps.outdated", "deps.audit"],

      # ✨ NEW: Release management
      "release.check": ["quality", "test.all", "dialyzer"],
      "release.build": ["release.check", "release"],

      # ✨ NEW: Documentation
      "docs.local": ["docs", "cmd open doc/index.html"],
      "docs.all": ["docs", "cmd --app prismatic_web mix docs"],

      # Enhanced testing aliases
      "test.all": ["test --cover"],
      "test.unit": ["test --only unit --trace"],
      "test.integration": ["test --only integration --timeout 120000"],
      "test.e2e": ["test --only e2e --timeout 300000 --max-cases 1"],
      "test.e2e.smoke": ["test --only e2e --only smoke --timeout 300000 --max-cases 1"],
      "test.e2e.slow": ["test --only e2e --only slow --timeout 600000 --max-cases 1"],
      "test.e2e.watch": ["test --only e2e --stale --listen-on-stdin --timeout 300000 --max-cases 1"],
      "test.property": ["test test/**/property_test.exs --max-failures 1"],
      "test.contract": ["test test/**/contract_test.exs"],
      "test.performance": ["test test/**/performance/ --timeout 600000"],
      "test.fast": ["test --only fast"],
      "test.slow": ["test --only slow --timeout 300000"],
      "test.failed": ["test --failed"],
      "test.stale": ["test --stale"],

      # Coverage aliases
      coverage: ["coveralls"],
      "coverage.detail": ["coveralls.detail"],
      "coverage.html": ["coveralls.html"],
      "coverage.json": ["coveralls.json"],
      "coverage.xml": ["coveralls.xml"],
      "coverage.github": ["coveralls.github"],

      # Security aliases
      audit: ["deps.audit", "hex.audit", "sobelow --config"],

      # CI/CD aliases
      ci: ["quality", "test.all", "coverage.json", "audit"],
      "ci.full": [
        "quality",
        "test.unit",
        "test.integration",
        "test.contract",
        "test.property",
        "coverage.json",
        "audit"
      ]
    ]
  end

  # Release configuration for production deployment
  defp releases do
    [
      prismatic: [
        include_executables_for: [:unix],
        applications: [
          prismatic: :permanent,
          prismatic_web: :permanent,
          prismatic_crawler: :permanent,
          prismatic_agents: :permanent,
          prismatic_kernel: :permanent
        ],
        version: "0.3.0",
        steps: [:assemble, :tar],

        # Runtime configuration
        include_erts: true,
        strip_beams: Mix.env() == :prod,

        # Cookie for distributed Erlang (should be set via env var in production)
        cookie: "${RELEASE_COOKIE}",

        # Pre/post start hooks
        config_providers: [
          {Config.Reader, {:system, "RELEASE_ROOT", "/releases/0.3.0/runtime.exs"}}
        ],

        # Overlay directory for custom scripts (migrate, server)
        overlays: "rel/overlays"
      ]
    ]
  end
end
