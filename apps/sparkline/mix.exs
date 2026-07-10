defmodule Sparkline.MixProject do
  use Mix.Project

  def project do
    [
      app: :sparkline,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      elixirc_options: [
        warnings_as_errors: Mix.env() == :prod,
        ignore_module_conflict: Mix.env() == :test
      ],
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
      compilers: Mix.compilers(),
      releases: releases()
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {Sparkline.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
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
      # Umbrella Dependencies
      {:prismatic_core, in_umbrella: true},
      {:prismatic_kernel, in_umbrella: true},
      {:phoenix, "~> 1.8.3"},
      {:phoenix_ecto, "~> 4.5"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, ">= 0.0.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.1.0"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:phoenix_live_dashboard, "~> 0.8.3"},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:heroicons, "~> 0.5.7"},
      {:swoosh, "~> 1.16"},
      {:req, "~> 0.5"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, ">= 0.20.0"},
      {:jason, "~> 1.2"},
      {:dns_cluster, "~> 0.2.0"},
      {:bandit, "~> 1.5"},

      # Authentication & Security
      {:argon2_elixir, "~> 4.0"},
      {:guardian, "~> 2.3"},
      {:redix, "~> 1.5"},
      {:cors_plug, "~> 3.0"},

      # HTTP Client for secure image fetching
      {:finch, "~> 0.18"},

      # Payment Providers
      {:stripity_stripe, "~> 3.2"},

      # JSON Schema Validation
      {:ex_json_schema, "~> 0.10"},

      # Network types for Ecto
      {:ecto_network, "~> 1.6"},

      # Caching
      {:nebulex, "~> 2.6"},
      {:decorator, "~> 1.4"},

      # Serialization for Evidence Chain
      {:msgpax, "~> 2.4"},

      # Background Jobs
      {:oban, "~> 2.17"},

      # Testing & Benchmarking
      {:ex_machina, "~> 2.7", only: :test},
      {:faker, "~> 0.18", only: :test},
      {:mox, "~> 1.1", only: :test},
      {:stream_data, "~> 1.1", only: [:test, :dev]},
      {:excoveralls, "~> 0.18", only: :test},
      {:bypass, "~> 2.1", only: :test},
      {:assertions, "~> 0.20", only: :test},
      {:wallaby, "~> 0.30", only: :test, runtime: false},

      # Benchmarking & Profiling
      {:benchee, "~> 1.3", only: [:dev, :test]},
      {:benchee_html, "~> 1.0", only: [:dev, :test]},
      {:benchee_json, "~> 1.0", only: [:dev, :test]},

      # Code Quality
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.13", only: [:dev, :test]},
      {:doctor, "~> 0.21", only: :dev},

      # Deployment & Monitoring
      # {:distillery, "~> 2.1", runtime: false},  # Switched to Mix Release
      # NOTE: prometheus_ex/plugs/ecto replaced by telemetry_metrics (prometheus 4.x retired)
      # Telemetry-based metrics are already available via :telemetry_metrics_prometheus_core
      # in prismatic_osint_monitoring. Sparkline uses Phoenix.Telemetry natively.

      # OpenAPI Documentation
      {:open_api_spex, "~> 3.12"},

      # Image Processing with libvips
      {:vix, "~> 0.26", optional: true}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup", "assets.setup", "assets.build"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "test.all": [
        "test.unit",
        "test.integration",
        "test.performance"
      ],
      "test.unit": ["test --only unit"],
      "test.integration": ["test --only integration"],
      "test.performance": ["test --only performance"],
      "test.coverage": ["test --cover"],
      "test.watch": ["test.watch --stale"],

      # Benchmarking aliases
      benchmark: ["run benchmarks/run_all.exs"],
      "benchmark.api": ["run benchmarks/api_benchmark.exs"],
      "benchmark.analysis": ["run benchmarks/analysis_benchmark.exs"],
      "benchmark.db": ["run benchmarks/db_benchmark.exs"],
      "benchmark.compare": ["run benchmarks/compare.exs"],

      # Load testing
      "load.test": ["run load_tests/run_all.exs"],
      "load.api": ["run load_tests/api_load_test.exs"],
      "load.analysis": ["run load_tests/analysis_load_test.exs"],

      # Quality checks
      quality: [
        "format --check-formatted",
        "credo --strict",
        "dialyzer",
        "sobelow --config"
      ],
      "quality.full": [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "dialyzer",
        "sobelow --config",
        "doctor",
        "test.coverage"
      ],

      # Deployment
      "docker.build": ["cmd docker build -t sparkline:latest ."],
      "docker.run": ["cmd docker run -p 4000:4000 sparkline:latest"],
      # release: ["compile", "assets.deploy", "phx.digest"], # Use `mix release` directly (Mix Release built-in)

      # Assets
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["compile", "tailwind sparkline", "esbuild sparkline"],
      "assets.deploy": [
        "tailwind sparkline --minify",
        "esbuild sparkline --minify",
        "phx.digest"
      ],

      # Development
      precommit: ["quality", "test.all"]
    ]
  end

  defp releases do
    [
      sparkline: [
        include_executables_for: [:unix],
        applications: [runtime_tools: :permanent],
        steps: [:assemble, :tar]
      ]
    ]
  end
end
