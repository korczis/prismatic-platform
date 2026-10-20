defmodule PrismaticWeb.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_web,
      version: "0.6.0",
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
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      # Dev only, as at the umbrella root (#2077).
      listeners: if(Mix.env() == :dev, do: [Phoenix.CodeReloader], else: []),
      priv_paths: ["priv/llm", "priv/static", "priv/content"]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {PrismaticWeb.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:tidewave, "~> 0.5", only: [:dev]},
      {:phoenix, "~> 1.8.1"},
      {:phoenix_ecto, "~> 4.5"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.1.0"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:phoenix_live_dashboard, "~> 0.8.3"},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:heroicons, "~> 0.5.7"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:telemetry_ui, "~> 4.0"},
      {:recon, "~> 2.5", only: [:dev, :test]},
      {:gettext, "~> 0.26"},
      {:prismatic_core, in_umbrella: true},
      {:prismatic_patterns, in_umbrella: true},
      {:prismatic_system, in_umbrella: true},
      {:prismatic, in_umbrella: true},
      {:prismatic_dd, in_umbrella: true},
      {:prismatic_osint_core, in_umbrella: true},
      {:prismatic_osint_sources, in_umbrella: true},
      {:prismatic_power_graph, in_umbrella: true},
      {:prismatic_perimeter_web, in_umbrella: true},
      {:prismatic_perimeter, in_umbrella: true},
      {:prismatic_claude, in_umbrella: true},
      {:prismatic_mcp, in_umbrella: true},
      # NOTE: prismatic_audio requires Rust toolchain (rustler) - disabled for Fly.io deployment
      # {:prismatic_audio, in_umbrella: true},
      {:prismatic_crawler, in_umbrella: true},
      {:prismatic_agents, in_umbrella: true},
      {:prismatic_kernel, in_umbrella: true},
      # Called directly by PrismaticWeb.DevTools.TestRunner's file watcher (#2087); declared
      # here because a transitive dependency trips the compile-time xref check.
      {:file_system, "~> 1.0"},
      {:prismatic_storage_duckdb, in_umbrella: true},
      {:prismatic_browser_orchestrator, in_umbrella: true},
      {:prismatic_cer, in_umbrella: true},
      {:prismatic_tracking, in_umbrella: true},
      {:prismatic_visitor_intelligence, in_umbrella: true},
      {:prismatic_nabla, in_umbrella: true},
      {:prismatic_hawkeye, in_umbrella: true},
      {:prismatic_manipulation, in_umbrella: true},
      {:prismatic_safety, in_umbrella: true},
      {:prismatic_health, in_umbrella: true},
      {:prismatic_telemetry, in_umbrella: true},
      {:prismatic_labs, in_umbrella: true},
      {:prismatic_academy, in_umbrella: true},
      {:prismatic_meta_registry, in_umbrella: true},
      {:prismatic_transcendence, in_umbrella: true},
      # {:prismatic_storage_ecto, in_umbrella: true},  # Temporarily disabled
      {:jason, "~> 1.2"},
      {:bandit, "~> 1.5"},
      {:error_tracker, "~> 0.4.0"},
      {:timex, "~> 3.7"},
      {:req, "~> 0.6.1"},
      {:finch, "~> 0.18"},
      {:floki, "~> 0.38.0"},
      {:mdex, "~> 0.10"},
      {:makeup, "~> 1.2"},
      {:makeup_elixir, "~> 1.0"},
      {:yaml_elixir, "~> 2.9"},

      # Authentication and JWT
      {:joken, "~> 2.6"},
      # Guardian is used by auth/guardian.ex, auth/enterprise_guardian.ex,
      # plugs/enterprise_auth.ex and the GraphQL intelligence stack. It was never
      # declared by any app — it arrived transitively via the retired :sparkline
      # umbrella app. Declared here because this is the web app that actually uses it.
      {:guardian, "~> 2.5"},
      {:bcrypt_elixir, "~> 3.0"},

      # Multi-Factor Authentication (MFA)
      {:nimble_totp, "~> 1.0"},
      {:eqrcode, "~> 0.1.10"},

      # OAuth/SSO providers
      {:ueberauth, "~> 0.10"},
      {:ueberauth_google, "~> 0.12"},
      {:ueberauth_github, "~> 0.8"},
      {:ueberauth_microsoft, "~> 0.3"},

      # OpenAPI specification and documentation
      {:open_api_spex, "~> 3.18"},

      # JSON Schema validation
      {:ex_json_schema, "~> 0.10"},

      # Background job processing
      {:oban, "~> 2.17"},

      # HTTP server for mocking (test/dev only)
      {:cowboy, "~> 2.10"},

      # Mocking library for tests
      {:mock, "~> 0.3.0", only: :test},
      {:mox, "~> 1.0", only: :test},

      # Faker for realistic test data generation
      {:faker, "~> 0.18", only: :test},

      # Property-based testing
      {:propcheck, "~> 1.4", only: :test},

      # E2E browser automation testing
      {:wallaby, "~> 0.30", only: :test, runtime: false},

      # Payment processing
      {:stripity_stripe, "~> 3.0"},
      {:money, "~> 1.12"},

      # Redis client for caching and session storage (PLAT-2040)
      {:redix, "~> 1.2"}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      # NMND: Coverage enforcement aliases
      "test.coverage": ["coveralls.html --warnings-as-errors"],
      "test.coverage.detail": ["coveralls.detail --warnings-as-errors"],
      "test.enforce": ["test --cover --warnings-as-errors", "coveralls"],
      setup: ["deps.get", "assets.setup", "assets.build"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["compile", "tailwind prismatic_web", "esbuild prismatic_web"],
      "assets.deploy": [
        "tailwind prismatic_web --minify",
        "esbuild prismatic_web --minify",
        "phx.digest"
      ]
    ]
  end
end
