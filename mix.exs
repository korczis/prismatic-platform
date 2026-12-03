defmodule Prismatic.Umbrella.MixProject do
  use Mix.Project

  # Load shared helpers for configuration consistency
  Code.require_file("escript/build/mix_helpers.exs", __DIR__)

  def project do
    [
      apps_path: "apps",
      # ExDoc's `mix docs` task requires :name or :app at the top level of the
      # project config (deps/ex_doc/lib/mix/tasks/docs.ex) - this umbrella root
      # had neither by default (only apps_path), so `mix docs` raised
      # "expected :name or :app to be found in the project definition in
      # mix.exs". docs_config()'s own `name:` (below) is a *different*, nested
      # key read only by ExDoc.generate/4, not by Mix.Tasks.Docs.run/3's own
      # top-level check.
      name: "Prismatic",
      version: "0.6.0",
      elixir: ">= 1.17.0",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      # NOTE: there is deliberately NO `elixirc_paths:` here. An umbrella root
      # (a project with `apps_path:`) compiles no source of its own — Mix's
      # compile task recurses into `apps/*` and never reads the root project's
      # `:elixirc_paths`. A previous revision set `elixirc_paths: ["lib"]` with
      # the comment "Include umbrella-level lib/ for shared mix tasks"; that
      # config was silently inert and every `Mix.Tasks.*` module under the
      # repo-root `lib/mix/tasks/` was therefore never compiled and never
      # dispatchable (`mix help <task>` → "could not be found"), while CI jobs
      # kept invoking them. Shared mix tasks MUST live inside an app —
      # `apps/prismatic/lib/mix/tasks/` is the canonical home. The regression
      # test `apps/prismatic/test/mix/tasks/ci_referenced_tasks_test.exs`
      # asserts that every task referenced by CI/justfile actually resolves.
      #
      # The code reloader listens to compiles only where code reloading
      # exists: dev (#2077). A test build has no use for it, and keeping it
      # out of :test means a test run never depends on dev-only tooling.
      # Guarded by apps/prismatic_dev/test/prismatic_dev/umbrella_listeners_test.exs.
      listeners: if(Mix.env() == :dev, do: [Phoenix.CodeReloader], else: []),
      releases: releases(),

      # ✨ NEW: Compiler options for maximum strictness and developer experience
      elixirc_options: elixirc_options(Mix.env()),

      # ✨ BUILD PERFORMANCE: Consolidate protocols for production performance
      # Disabled for dev AND test to avoid protocol consolidation race conditions in large umbrella
      consolidate_protocols: Mix.env() == :prod,

      # ✨ NEW: Enable SASL reports for better error tracking
      extra_applications: [:logger, :sasl, :tools],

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

      # ✨ NEW: Documentation generation
      docs: docs_config()
    ]
  end

  def cli do
    [
      preferred_envs: [
        precommit: :test,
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
      ]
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
      {:phoenix_live_view, "~> 1.1.0"},

      # HTTP client for LLM provider integrations
      {:req, "~> 0.5"},

      # CSV processing for data export
      {:csv, "~> 3.2"},

      # MaxMind GeoIP2 MMDB database reader for visitor intelligence
      {:geolix, "~> 2.0"},
      {:geolix_adapter_mmdb2, "~> 0.6.0"},

      # Fault tolerance libraries
      {:retry, "~> 0.19"},
      # Exponential backoff for retries
      {:fuse, "~> 2.5"},
      # Circuit breakers for fault isolation

      # Development and quality tools
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:quokka, "~> 2.12", only: [:dev, :test], runtime: false},

      # Mix format plugins
      {:tailwind_formatter, "~> 0.4.2", only: [:dev, :test], runtime: false},
      {:markdown_formatter, "~> 1.0", only: [:dev, :test], runtime: false},
      {:json_formatter, "~> 0.2.0", only: [:dev, :test], runtime: false},
      {:bunt, "~> 1.0", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},

      # Test coverage
      {:excoveralls, "~> 0.18", only: :test},

      # Property-based testing
      # DEPS:OVERRIDE_OK - multiple umbrella apps need unified stream_data version
      {:stream_data, "~> 1.1", only: [:test, :dev], override: true},
      {:propcheck, "~> 1.4", only: [:test, :dev]},

      # Mocking for tests
      {:mock, "~> 0.3.8", only: :test},
      {:exvcr, "~> 0.13.0", only: :test},
      {:httpoison, "~> 2.2"},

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

      # HTML sanitization for XSS prevention (CRITICAL SECURITY FIX)
      {:html_sanitize_ex, "~> 1.4"},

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

  # 🚀 BUILD ACCELERATION: Environment-specific compiler options with performance optimizations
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
      # Suppress all minor warnings in test env (unused aliases, imports, etc.)
      # Individual apps may have warnings_as_errors: true but test partitions
      # should not abort on benign warnings (schema redefinition, etc.)
      all_warnings: false,
      debug_info: true,
      columns: true,
      relative_paths: true,
      ignore_module_conflict: true
    ]
  end

  defp elixirc_options(:prod) do
    [
      # Production - warnings as errors
      warnings_as_errors: true,
      all_warnings: true,
      # Strip debug info for smaller BEAM files (20-30% smaller)
      debug_info: false,
      columns: false,
      relative_paths: false
    ]
  end

  defp elixirc_options(_), do: elixirc_options(:dev)

  # ✨ NEW: Dialyzer configuration
  defp dialyzer_config do
    [
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      plt_add_apps: plt_add_apps(),
      plt_core_path: "priv/plts",
      plt_local_path: "priv/plts",

      # Exclude heavy ML apps from PLT in CI to avoid timeout.
      # dialyxir option is :plt_ignore_apps (NOT :plt_remove_apps, which is
      # silently ignored). See deps/dialyxir/lib/dialyxir/project.ex:58.
      plt_ignore_apps: plt_ignore_apps(),

      # Dialyzer flags for strict typespec enforcement
      flags: dialyzer_flags(),

      # Ignore warnings from dependencies
      ignore_warnings: ".dialyzer_ignore.exs"
    ]
  end

  # PLT apps configuration based on environment
  defp plt_add_apps do
    base_apps = [:mix, :ex_unit, :logger, :crypto]

    # Add more apps in development, minimal in CI
    if System.get_env("CI") == "true" do
      base_apps
    else
      base_apps ++ [:phoenix, :ecto, :jason]
    end
  end

  # Exclude heavy ML apps from PLT in resource-constrained environments.
  # Removed from the full app set via dialyxir's plt_ignore_apps so the PLT
  # build stays within the CI timeout on medium/small runners.
  defp plt_ignore_apps do
    if System.get_env("CI") == "true" and
         System.get_env("CI_RUNNER_DESCRIPTION", "") =~ ~r/(medium|small)/i do
      # Exclude heavy ML dependencies in CI medium/small runners
      [:nx, :axon, :exla, :scholar]
    else
      []
    end
  end

  # Dialyzer flags. Kept identical across environments to avoid silently
  # reducing type-checking coverage in CI (dropping :unknown there would let
  # calls to undefined functions/types slip past PR analysis).
  defp dialyzer_flags do
    [
      # Warn for functions that only return by exception
      :error_handling,
      # Warn about functions without @spec or with incorrect specs
      :underspecs,
      # Warn about ignored return values
      :unmatched_returns,
      # Warn about unknown functions/types
      :unknown
    ]
  end

  # ✨ NEW: Documentation configuration
  defp docs_config do
    [
      main: "readme",
      name: "Prismatic Platform",
      source_url: "https://github.com/korczis/prismatic-platform",
      homepage_url: "https://prismatic-platform.com",
      source_ref: "main",
      # logo removed: priv/static/images not in git (generated by phx.digest)
      output: "doc",
      formatters: ["html"],
      language: "en",
      authors: ["Tomas Korcak"],
      api_reference: true,
      # Dark theme to match platform aesthetic
      before_closing_head_tag: &docs_head_tag/1,
      # Extras organized into groups
      extras: docs_extras(),
      groups_for_extras: docs_extra_groups(),
      groups_for_modules: docs_module_groups(),
      # Nest modules under their app namespace
      nest_modules_by_prefix: [
        PrismaticWeb,
        Prismatic,
        PrismaticDd,
        PrismaticApi,
        PrismaticStorageCore,
        PrismaticStorageEts,
        PrismaticStorageEcto,
        PrismaticOsintCore,
        PrismaticOsintSources,
        PrismaticAgents,
        PrismaticPerimeter,
        PrismaticAcademy,
        PrismaticAuth,
        PrismaticClaude,
        PrismaticTelemetry,
        PrismaticSupervisor
      ],
      # Skip generating docs for internal modules
      filter_modules: fn mod, _meta ->
        mod_name = Atom.to_string(mod)

        not String.contains?(mod_name, ".Migrations.") and
          not String.contains?(mod_name, ".Seeds.") and
          not String.ends_with?(mod_name, ".Repo")
      end
    ]
  end

  # Dark theme CSS injected into ExDoc HTML to match platform aesthetic
  defp docs_head_tag(:html) do
    """
    <style>
      :root {
        --background: #0f172a;
        --text: #e2e8f0;
        --link: #818cf8;
        --sidebar-bg: #1e293b;
        --code-bg: #1e293b;
      }
      /* Dark mode override */
      body { background: var(--background) !important; color: var(--text) !important; }
      .sidebar { background: var(--sidebar-bg) !important; }
      pre code { background: var(--code-bg) !important; }
      a { color: var(--link) !important; }
      .content h1, .content h2, .content h3 { color: #f1f5f9 !important; }
      .top-bar { background: #1e293b !important; border-bottom: 1px solid #334155 !important; }
      .search-bar input { background: #0f172a !important; color: #e2e8f0 !important; border-color: #475569 !important; }
    </style>
    """
  end

  defp docs_head_tag(_), do: ""

  defp docs_extras do
    Enum.filter(
      [
        "README.md",
        "CLAUDE.md",
        "AGENTS.md",
        "docs/guides/api.md",
        "docs/guides/deployment.md",
        "docs/guides/backends.md",
        "docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md",
        "docs/agent_coordination_architecture.md",
        ".aiad/policies/tach-testing-doctrine.policy.md",
        ".aiad/policies/docs-documentation-standard.policy.md"
      ],
      &File.exists?/1
    )

    # Overview
    # Guides
    # Development
    # Architecture
    # Policies
  end

  defp docs_extra_groups do
    [
      Overview: ~r/(README|CLAUDE|AGENTS)/,
      Guides: ~r/docs\/guides\//,
      Development: ~r/docs\/development\//,
      Architecture: ~r/docs\/(agent_|architecture|adr)/,
      Policies: ~r/\.aiad\/policies\//
    ]
  end

  defp docs_module_groups do
    [
      # Core Platform
      "Core Platform": ~r/^Prismatic$/,
      "Core Types & Structs": ~r/^Prismatic\.(Entity|Case|Graph)/,
      # Web & API
      "Web Interface": ~r/^PrismaticWeb\./,
      "REST API": ~r/^PrismaticApi\./,
      # Storage Layer
      "Storage Core": ~r/^PrismaticStorageCore/,
      "Storage ETS": ~r/^PrismaticStorageEts/,
      "Storage Ecto": ~r/^PrismaticStorageEcto/,
      "Storage Meilisearch": ~r/^PrismaticStorageMeilisearch/,
      "Storage KuzuDB": ~r/^PrismaticStorageKuzudb/,
      "Storage DuckDB": ~r/^PrismaticStorageDuckdb/,
      "Storage Redis": ~r/^PrismaticStorageRedis/,
      # Intelligence
      "OSINT Core": ~r/^PrismaticOsintCore/,
      "OSINT Sources": ~r/^PrismaticOsintSources/,
      "OSINT Czech Legal": ~r/^PrismaticOsintCzechLegal/,
      "OSINT Monitoring": ~r/^PrismaticOsintMonitoring/,
      # Due Diligence
      "Due Diligence": ~r/^PrismaticDd/,
      "Power Graph": ~r/^PrismaticPowerGraph/,
      # Security & Compliance
      Authentication: ~r/^PrismaticAuth/,
      Security: ~r/^PrismaticSecurity/,
      "Perimeter (EASM)": ~r/^PrismaticPerimeter/,
      Compliance: ~r/^PrismaticCompliance/,
      # AI & Agents
      "Agent Framework": ~r/^PrismaticAgents/,
      "Claude Integration": ~r/^PrismaticClaude/,
      "MCP Protocol": ~r/^PrismaticMcp/,
      Ollama: ~r/^PrismaticOllama/,
      # Education
      Academy: ~r/^PrismaticAcademy/,
      Labs: ~r/^PrismaticLabs/,
      # Infrastructure
      Supervisor: ~r/^PrismaticSupervisor/,
      Telemetry: ~r/^PrismaticTelemetry/,
      Health: ~r/^PrismaticHealth/,
      Performance: ~r/^PrismaticPerformance/,
      # AI Safety & Evolution
      "AI Safety": ~r/^(AppAiSafety|PrismaticSafety)/,
      "AI Evolution": ~r/^PrismaticAiEvolution/,
      Transcendence: ~r/^PrismaticTranscendence/,
      # Analytics
      Analytics: ~r/^PrismaticAnalytics/,
      "Hawkeye Intelligence": ~r/^PrismaticHawkeye/,
      "Visitor Intelligence": ~r/^PrismaticVisitorIntelligence/
      # Other
    ]
  end

  # ============================================================================
  # ALIASES - Unified Developer Workflow
  # ============================================================================
  #
  # CANONICAL COMMANDS (use these):
  #   mix dev.setup       - Initial project setup after cloning
  #   mix check.fast      - Quick checks while coding (~30s)
  #   mix check.precommit - Run before committing (~2-3min)
  #   mix check.ci        - Full CI-equivalent check (~5-10min)
  #
  # Or use the Justfile wrapper:
  #   just setup          - same as mix dev.setup
  #   just check          - same as mix check.fast
  #   just precommit      - same as mix check.precommit
  #   just ci             - same as mix check.ci
  #
  # See: Justfile for complete command reference
  # ============================================================================
  defp aliases do
    [
      # ========================================================================
      # CANONICAL ALIASES (Primary Entry Points)
      # ========================================================================

      # Initial setup after cloning the repo
      # Usage: mix dev.setup
      "dev.setup": [
        "deps.get",
        "cmd mix setup",
        "cmd echo '✅ Setup complete. Run: just check'"
      ],

      # 🎯 HAWKEYE Snapshot Operations
      snapshot: ["hawkeye.snapshot"],
      "snapshot.verify": ["hawkeye.snapshot.verify"],

      # ========================================================================
      # ASSETS (Umbrella-Level — bypasses auto-recursion)
      # ========================================================================
      # Defined here so `mix assets.*` from umbrella root runs in umbrella
      # context, where the `prismatic_web` tailwind profile from
      # config/config.exs is loaded, rather than recursing into child apps.
      #
      # These aliases originally existed to stop Mix's recur_umbrella_children_alias
      # from entering apps/sparkline/mix.exs, which declared its own Tailwind v4
      # profile that could not be merged with the umbrella's pinned v3.4.13.
      # That application has been retired, so the original motivation is gone —
      # the umbrella-level definition is kept because running assets in umbrella
      # context is the behaviour we want regardless.
      "assets.setup": [
        "tailwind.install --if-missing",
        "esbuild.install --if-missing",
        &app_ide_assets(&1, "ci")
      ],
      "assets.build": [
        "compile",
        "tailwind prismatic_web",
        "esbuild prismatic_web",
        &app_ide_assets(&1, "build")
      ],
      "assets.deploy": [
        "tailwind prismatic_web --minify",
        "esbuild prismatic_web --minify",
        &app_ide_assets(&1, "deploy"),
        "phx.digest"
      ],

      # Quick checks while coding - fast feedback loop (~30s)
      # Usage: mix check.fast
      # Every format check here goes through check.format (format_check_purged/1
      # below), which drops mix format's subdirectory cache before the check
      # and again after it, also when the check fails (#2072, #2131).
      "check.fast": [
        "compile",
        "check.format"
      ],

      # `mix format --check-formatted` between two purges of mix format's
      # subdirectory cache. Usage: mix check.format [format args]
      # Kept multi-line: validation_alias_composition_test.exs parses each
      # alias list up to a closing bracket on its own line.
      "check.format": [
        &format_check_purged/1
      ],

      # Pre-commit checks - what git hooks should run (~30s-1min)
      # Fast checks only - tests are deferred to check.ci
      # This is THE canonical pre-commit command. All other precommit aliases wrap this.
      # Usage: mix check.precommit
      # Note: truth.validate runs LAST because it regenerates quality-dna JSON files.
      # Running it before check.doctrines causes false-positive format failures on
      # the regenerated JSON during subsequent commit attempts.
      # Shared by check.precommit and check.ci. These steps were previously
      # copy-pasted into both, which is how they drifted: the two profiles disagreed
      # on how many doctrine pillars to run while claiming to be the same operation.
      # Profile-specific steps stay in the profile that needs them.
      "check.common": [
        "check.format",
        # Not `compile --warnings-as-errors --force`: at the umbrella root that
        # exits 0 while a child app prints a warning, and --force is inert there
        # too, because deps.loadpaths compiles every child as a dependency with
        # --no-warnings-as-errors first (#2070). compile.strict fails on every
        # warning the compiler recorded for an apps/ project.
        "compile.strict",
        "promo.fix_links --check",
        "promo.check_anchors --check --quiet",
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/validate-promo-broken-refs.sh check\"",
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/validate-fllm-fouc.sh check\"",
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/validate-zero-bare-rescue.sh check\"",
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/validate-tach-missing-tests.sh check\"",
        # `((var++))` under `set -e` aborts at the first zero-valued increment.
        # Four confirmed occurrences, all in enforcement infrastructure.
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/validate-set-e-arithmetic.sh check\"",
        # Instruction-file budget + pointer integrity (CLAUDE.md/AGENTS.md always load;
        # a budget without a failing check is a wish). See docs/adrs/ADR-0113.
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/test-instruction-budget.sh check\"",
        # Decision Pipeline audit ratchet (advisory in Phase 2 — promote to BLOCKING in Phase 3).
        # See docs/architecture/decision_pipeline_enforcement_policy.md.
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/validate-decision-pipeline-audit.sh check || true\"",
        # i18n audit ratchet (advisory in Phase 1 — promote to BLOCKING in Phase 3).
        # See docs/architecture/i18n_enforcement_policy.md.
        "do --app prismatic cmd bash -c \"cd ../.. && bash scripts/validate-i18n-audit.sh check || true\""
      ],
      "check.precommit": [
        "check.common",
        "check.doctrines --changed --pillar zero,seal,perf,hygiene,nmnd,tach,deps,rdme",
        # DD canonical case schema gate — fails if any cases/<slug>/manifest.json
        # diverges from PrismaticDd.CanonicalCase schema (docs/dd/CANONICAL_DD_CASE_TEMPLATE.md).
        # Sub-second per case; reads cases/index.yaml as source of truth.
        "dd.cases.validate --quiet",
        "truth.validate"
      ],

      # Full CI-equivalent local check (~5-10min)
      # Run this before opening a merge request
      # Usage: mix check.ci
      # Note: Using `credo --mute-exit-status` to report issues without blocking
      # Tests run with exclusions for external services (integration, e2e, slow, property, performance)
      "check.ci": [
        "check.common",
        # /backup tooling regression test. The .ai/ protocol aggregator it used to ride on
        # was retired with the protocol (docs/adrs/ADR-0114); Majordomus tests itself.
        "do --app prismatic cmd bash -c \"cd ../.. && sh scripts/test-backup.sh\"",
        # Majordomus hook wiring: advisory doctor, fail-open finish on push (ADR-0114).
        "do --app prismatic cmd bash -c \"cd ../.. && sh scripts/test-majordomus-hooks.sh\"",
        # Every compile gate calls compile.strict, never a root
        # `compile --warnings-as-errors` (#2070).
        "do --app prismatic cmd bash -c \"cd ../.. && bash test/scripts/test_compile_gate_wiring.sh\"",
        "truth.validate --strict",
        "prismatic.stats.validate",
        "check.consistency",
        "check.doctrines --pillar zero,seal,perf,hygiene,nmnd,tach,docs,deps,rdme,nwb,fllm,otel,m5m,nclb,gitl,know,nllb",
        "credo --mute-exit-status",
        "health.score --min 60",
        "test --exclude integration --exclude e2e --exclude slow --exclude property --exclude performance --exclude benchmark --exclude external"
      ],

      # OSINT tool pipeline validation - mandatory for OSINT changes
      # Tests the full card->detail->execution chain
      # Usage: just check-osint (or: MIX_ENV=test mix test apps/prismatic_osint_core/test/...)
      # Note: Cannot use mix alias for test in umbrella - use justfile command instead

      # Stricter check including all environments and dialyzer
      # Usage: mix check.strict
      "check.strict": [
        "check.format",
        &compile_all_envs/1,
        "credo --strict",
        "dialyzer --quiet",
        "test --cover"
      ],

      # ========================================================================
      # SETUP ALIASES
      # ========================================================================

      # Legacy setup - delegates to dev.setup for backwards compatibility
      setup: ["dev.setup"],

      # ========================================================================
      # DEPRECATED ALIASES (kept for backwards compatibility)
      # These wrap the canonical aliases above. Will be removed in future.
      # ========================================================================

      # DEPRECATED: Use check.precommit instead
      # Note: This old alias ran `format` (modifies files!) not `format --check-formatted`
      precommit: ["check.precommit"],

      # DEPRECATED: Use check.precommit instead
      # This was slightly different from `precommit` - now unified
      "pre.commit": ["check.precommit"],

      # DEPRECATED: Use check.fast or check.precommit instead
      # Note: This old alias ran `format` (modifies files!) not `format --check-formatted`
      quality: ["check.fast", "credo"],

      # DEPRECATED: Use check.ci instead
      ci: ["check.ci"],

      # ========================================================================
      # STATIC ANALYSIS (Hygiene Gates)
      # ========================================================================

      # Static analysis scan (memory safety, timing patterns, etc.)
      "hygiene.scan": ["cmd bash $PWD/scripts/hygiene-check.sh"],
      "hygiene.strict": ["cmd bash $PWD/scripts/hygiene-check.sh --strict"],

      # ========================================================================
      # DOCUMENTATION
      # ========================================================================

      docs: ["docs"],
      "docs.serve": ["docs", "do --app prismatic_web cmd mix phx.server"],
      "docs.local": ["docs", "cmd open doc/index.html"],

      # ========================================================================
      # ARCHIVE & DEPLOYMENT
      # ========================================================================

      archive: ["prismatic.archive"],
      "archive.claude": ["prismatic.archive --claude"],
      "archive.brutal": ["prismatic.archive --brutal"],
      "archive.s3": ["prismatic.archive --upload s3"],
      "deploy.claude": ["prismatic.archive --claude"],
      backup: ["prismatic.archive --upload s3"],

      # ========================================================================
      # DEPENDENCY MANAGEMENT
      # ========================================================================

      "deps.clean": ["deps.clean --unused --unlock"],
      "deps.update": ["deps.update --all"],
      # NOTE: no "deps.audit" alias here. An alias of that name shadows the mix_audit task
      # (`mix deps.audit`), and CI flags such as --ignore-package-names then reach no audit tool.
      "deps.hygiene": ["hex.audit", "deps.unlock --check-unused", "deps.tree"],
      "deps.outdated": ["hex.outdated"],
      "deps.update.check": ["deps.outdated", "deps.hygiene"],

      # ========================================================================
      # RELEASE MANAGEMENT
      # ========================================================================

      "release.check": ["check.strict", "test.all"],
      "release.build": ["release.check", "release"],

      # ========================================================================
      # TESTING ALIASES
      # ========================================================================

      # Main test aliases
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

      # ========================================================================
      # COVERAGE ALIASES
      # ========================================================================

      coverage: ["coveralls"],
      "coverage.detail": ["coveralls.detail"],
      "coverage.html": ["coveralls.html"],
      "coverage.json": ["coveralls.json"],
      "coverage.xml": ["coveralls.xml"],
      "coverage.github": ["coveralls.github"],

      # ========================================================================
      # SECURITY ALIASES (ARCHER SUPREME)
      # ========================================================================

      # Legacy audit (kept for backward compatibility)
      # "deps.audit" here is the mix_audit task (vulnerability scan), not an alias.
      audit: ["deps.audit", "hex.audit", "sobelow --config"],

      # ARCHER SUPREME Security Commands
      "security.full": ["security.audit"],
      "security.ci": ["security.scan --ci"],
      "security.check": ["security.quick"],

      # Supply Chain Security (ARCHER SUPREME)
      "supply_chain.full": [
        "supply_chain.audit",
        "supply_chain.sbom",
        "supply_chain.monitor"
      ],
      "supply_chain.ci": [
        "supply_chain.audit --json",
        "supply_chain.sbom --format cyclonedx",
        "supply_chain.monitor --check"
      ],

      # ========================================================================
      # CI/CD ALIASES (Extended)
      # ========================================================================

      # Full CI with all test types
      "ci.full": [
        "check.ci",
        "test.integration",
        "test.contract",
        "test.property"
      ],

      # 🏆 ARCHER SUPREME - ABSOLUTE ROUTE TESTING ENFORCEMENT
      "test.routes.comprehensive": [
        "route.testing.supreme.discover",
        "route.testing.supreme.analyze",
        "route.testing.supreme.generate --missing-tests",
        "route.testing.supreme.verify --comprehensive"
      ],
      "route.testing.supreme.discover": ["run -e RouteTestingSupreme.Discovery.discover()"],
      "route.testing.supreme.analyze": ["run -e RouteTestingSupreme.Analysis.analyze()"],
      "route.testing.supreme.generate": ["run -e RouteTestingSupreme.Generator.generate_missing_tests()"],
      "route.testing.supreme.verify": [
        "test --include=route_testing",
        "test.routes.performance",
        "test.routes.security",
        "test.routes.coverage"
      ],
      "test.routes.performance": ["run -e RouteTestingSupreme.Performance.benchmark_all()"],
      "test.routes.security": ["run -e RouteTestingSupreme.Security.scan_all()"],
      "test.routes.coverage": ["run -e RouteTestingSupreme.Coverage.verify_minimum(95)"],

      # Session-end protocol - MANDATORY before ending any session
      "session.end.verify": [
        "compile.strict",
        "credo --strict",
        "test.routes.comprehensive",
        "route.testing.supreme.session_report"
      ],
      "route.testing.supreme.session_report": ["run -e RouteTestingSupreme.Reporting.session_complete()"],

      # 🛡️ ENFORCEMENT HOOKS - Automatic route testing integration
      "enforce.routes": [
        "session.end.verify"
      ]
    ]
  end

  # Runs `mix compile.strict --force` in dev, test and prod, each in its own
  # `mix` process, and fails when any of them fails. --force keeps the full
  # recompile the old `compile --warnings-as-errors --force` calls asked for.
  #
  # It used to call `System.cmd` for test and prod and discard both results, so
  # check.strict passed whatever those compiles reported (#2070). Every env runs
  # to completion before the verdict, so one failure does not hide another.
  # MIX_BUILD_PATH is unset because it names a single env's build directory and
  # would point the test and prod compiles at the dev build; MIX_BUILD_ROOT
  # (#2077) keeps working per env.
  defp compile_all_envs(_) do
    failed = Enum.reject(~w(dev test prod), &compile_strict_passes?/1)

    if failed != [] do
      Mix.raise("compile.strict failed in MIX_ENV=#{Enum.join(failed, ", ")} (#2070)")
    end

    :ok
  end

  defp compile_strict_passes?(env) do
    Mix.shell().info("compile.strict in MIX_ENV=#{env}...")

    {_output, status} =
      System.cmd("mix", ["compile.strict", "--force"],
        env: [{"MIX_ENV", env}, {"MIX_BUILD_PATH", nil}],
        into: IO.stream(:stdio, :line),
        stderr_to_stdout: true
      )

    status == 0
  end

  # The check.format alias. mix format caches the evaluated apps/* formatters
  # in <build dir>/.mix/cached_dot_formatter with ABSOLUTE paths and reuses
  # the file without comparing the cwd, so a build dir shared with or restored
  # from another checkout made the check judge that checkout's files (#2072).
  # The cache is dropped before the check, and again in `after`: the
  # merge-result gate runs these aliases in a temporary worktree that shares
  # the pushing worktree's build dir, and the cache the check wrote would
  # otherwise stay there for the rest of the 15-25 minute run, so a plain
  # `mix format` in the pushing worktree would read the temporary worktree's
  # paths and exit 0. `after` also covers a failing check, which raises and
  # stops the alias list before any later step (#2131).
  #
  # --purge-only, because of that shared build dir by design; the ownership
  # check runs in the hook, `just` and CI callers instead.
  # app_ide's stylesheet and Flowbite script come from npm scripts in apps/app_ide/assets
  # (`mix cmd` would run in every umbrella child), so the umbrella asset aliases call it here.
  defp app_ide_assets(_args, step) do
    command = if step == "ci", do: "npm ci --no-audit --no-fund", else: "npm run #{step}"
    dir = Path.expand("apps/app_ide/assets", __DIR__)

    case Mix.shell().cmd(command, cd: dir) do
      0 -> :ok
      status -> Mix.raise("app_ide assets: `#{command}` in #{dir} exited with #{status}")
    end
  end

  defp format_check_purged(args) do
    purge_format_cache!()

    try do
      Mix.Task.run("format", ["--check-formatted" | args])
    after
      purge_format_cache!()
    end
  end

  defp purge_format_cache! do
    {_output, status} =
      System.cmd("bash", ["scripts/dev/format-cache-guard.sh", "--purge-only"],
        cd: __DIR__,
        into: IO.stream(:stdio, :line),
        stderr_to_stdout: true
      )

    if status != 0 do
      Mix.raise("scripts/dev/format-cache-guard.sh --purge-only exited with status #{status}")
    end

    :ok
  end

  # Release configuration for production deployment
  defp releases do
    [
      prismatic: [
        include_executables_for: [:unix],
        applications: [
          prismatic: :permanent,
          prismatic_web: :permanent,
          prismatic_api: :permanent,
          prismatic_crawler: :permanent,
          prismatic_agents: :permanent,
          prismatic_kernel: :permanent,
          # MCP Gateway for cross-instance communication and cooperation
          prismatic_mcp: :permanent,
          prismatic_presales: :permanent,
          # Interactive learning platform with metaprogramming architecture
          prismatic_academy: :permanent,
          # Safety monitoring is non-critical for serving requests.
          # :transient prevents QualityFloorGuardian crashes from terminating the entire node.
          prismatic_safety: :transient,
          # Transcendence engine is non-critical for serving web requests.
          # :temporary prevents FitnessEvaluator/child_spec crashes from terminating the node.
          prismatic_transcendence: :temporary,
          # ⚡ GENERATION 21+ QUANTUM SECURITY: Post-quantum cryptographic foundation
          # :permanent ensures quantum security foundation is always available
          prismatic_quantum_security: :permanent,
          # Flat Zone Studio integration for Nový Zeleneč AI sales agents
          prismatic_flatzone: :permanent
          # (prismatic_disaster_recovery, prismatic_quantum_consciousness removed)
          # EXLA/XLA are removed from deps in Dockerfile before compilation.
          # This prevents protocol consolidation from referencing EXLA modules
          # that require libexla.so NIF not available in production.
          # Nx falls back to BinaryBackend automatically.
        ],
        version: "0.6.0",
        steps: [:assemble, :tar],

        # Runtime configuration
        include_erts: true,
        # Strip BEAM files in production for 20-30% smaller release
        strip_beams: [
          keep: ["Docs", "Dbgi"]
        ],

        # Cookie for distributed Erlang (should be set via env var in production)
        cookie: "${RELEASE_COOKIE}",

        # Pre/post start hooks
        config_providers: [
          {Config.Reader, {:system, "RELEASE_ROOT", "/releases/0.6.0/runtime.exs"}}
        ],

        # Overlay directory for custom scripts (migrate, server)
        overlays: "rel/overlays"
      ],
      perimeter: [
        include_executables_for: [:unix],
        applications: [
          prismatic_perimeter_core: :permanent,
          prismatic_perimeter: :permanent
        ],
        version: "0.6.0",
        steps: [:assemble, :tar],

        # Runtime configuration
        include_erts: true,
        strip_beams: Mix.env() == :prod,

        # Cookie for distributed Erlang (should be set via env var in production)
        cookie: "${RELEASE_COOKIE}",

        # Pre/post start hooks
        config_providers: [
          {Config.Reader, {:system, "RELEASE_ROOT", "/releases/0.6.0/runtime.exs"}}
        ]
      ],
      prismatic_api: [
        include_executables_for: [:unix],
        applications: [
          prismatic_api: :permanent
        ],
        version: "0.6.0",
        steps: [:assemble, :tar],

        # Runtime configuration
        include_erts: true,
        strip_beams: Mix.env() == :prod,

        # Cookie for distributed Erlang (should be set via env var in production)
        cookie: "${RELEASE_COOKIE}",

        # Pre/post start hooks
        config_providers: [
          {Config.Reader, {:system, "RELEASE_ROOT", "/releases/0.6.0/runtime.exs"}}
        ]
      ],
      # Worker-only release: Oban workers + crawlers, NO web endpoints.
      # Target runtime for Nomad-scheduled batch/worker workloads
      # (docs/infrastructure/hashicorp/integration/prismatic-fake-worker/03-readiness-gate.md, gate G2).
      # prismatic_web/prismatic_api are intentionally absent — the worker node
      # serves no HTTP traffic; health is exposed by the supervising scheduler.
      prismatic_worker: [
        include_executables_for: [:unix],
        applications: [
          # Core platform app owns the primary Oban instance
          # (queues discovery/extraction/processing, config/config.exs).
          prismatic: :permanent,
          prismatic_kernel: :permanent,
          # Crawler workers (Oban) — main batch surface for Nomad scheduling.
          prismatic_crawler: :permanent,
          prismatic_czech_courts: :permanent,
          # Safety monitoring is non-critical for job processing.
          prismatic_safety: :transient
        ],
        version: "0.6.0",
        steps: [:assemble, :tar],
        include_erts: true,
        strip_beams: Mix.env() == :prod,
        cookie: "${RELEASE_COOKIE}",
        config_providers: [
          {Config.Reader, {:system, "RELEASE_ROOT", "/releases/0.6.0/runtime.exs"}}
        ]
      ]
    ]
  end
end
