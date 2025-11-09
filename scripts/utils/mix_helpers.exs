# mix_helpers.exs
# Shared Mix configuration helpers for all Prismatic Platform child apps.
# This file provides standardized configurations for compiler options, logging,
# testing, and development workflows across the umbrella project.

defmodule Prismatic.MixHelpers do
  @moduledoc """
  Shared Mix configuration helpers for all child apps in the Prismatic Platform.

  This module provides standardized configurations for:
  - Compiler options with environment-specific settings
  - Test coverage configuration
  - CLI environment preferences
  - Standard application dependencies
  - Development aliases and workflows

  ## Usage

  In any child app's `mix.exs`:

      # Load shared helpers
      Code.require_file("../../mix_helpers.exs", __DIR__)
      alias Prismatic.MixHelpers

      def project do
        [
          # ... basic config
          elixirc_options: MixHelpers.elixirc_options(Mix.env()),
          test_coverage: MixHelpers.test_coverage_config(),
          preferred_cli_env: MixHelpers.preferred_cli_env(),
          # ...
        ]
      end

      def application do
        [
          extra_applications: MixHelpers.extra_applications(),
          # ...
        ]
      end

  ## Developer Experience Features

  - **Strict compiler warnings** - Catch bugs early in development
  - **Comprehensive test coverage** - 80% minimum threshold
  - **Enhanced logging** - Better debugging in development
  - **Quality gates** - Automated checks before commit
  - **Performance profiling** - Built-in benchmarking support
  """

  @doc """
  Environment-specific compiler options for maximum developer experience.

  ## Features by Environment

  ### Development (`:dev`)
  - All warnings enabled for early bug detection
  - Debug info included for better error messages
  - Warnings don't block compilation (dev-friendly)
  - Relative paths for cleaner output

  ### Test (`:test`)
  - All warnings enabled
  - Debug info for test debugging
  - Warnings don't fail tests (but are visible)

  ### Production (`:prod`)
  - Warnings as errors (strict quality gate)
  - No debug info (smaller releases)
  - Optimized for deployment

  ## Examples

      # In child app mix.exs
      elixirc_options: MixHelpers.elixirc_options(Mix.env())
  """
  def elixirc_options(env) do
    base_options = [
      # Maximum warnings for early bug detection
      all_warnings: true,

      # Column information for better error messages
      columns: true,

      # Don't ignore module conflicts (catch naming issues)
      ignore_module_conflict: false
    ]

    case env do
      :dev ->
        base_options ++
          [
            # Don't block compilation on warnings (dev-friendly)
            warnings_as_errors: false,

            # Include debug info for better stack traces
            debug_info: true,

            # Relative paths for cleaner output
            relative_paths: true,

            # Long compilation threshold warning (10 seconds)
            long_compilation_threshold: 10
          ]

      :test ->
        base_options ++
          [
            # Don't fail tests on warnings (but show them)
            warnings_as_errors: false,

            # Debug info for test debugging
            debug_info: true,

            # Relative paths for test output
            relative_paths: true
          ]

      :prod ->
        base_options ++
          [
            # Strict: warnings become errors
            warnings_as_errors: true,

            # No debug info for smaller releases
            debug_info: false,

            # Absolute paths for production logs
            relative_paths: false
          ]

      _ ->
        # Fallback for other environments
        base_options ++
          [
            warnings_as_errors: false,
            debug_info: true,
            relative_paths: true
          ]
    end
  end

  @doc """
  Standard extra applications for OTP runtime.

  Includes essential applications for monitoring, logging, and debugging:
  - `:logger` - Logging infrastructure
  - `:runtime_tools` - Runtime debugging and profiling
  - `:os_mon` - Operating system monitoring
  - `:sasl` - System Architecture Support Libraries (error reports)

  ## Examples

      def application do
        [
          extra_applications: MixHelpers.extra_applications(),
          # ...
        ]
      end
  """
  def extra_applications do
    [
      :logger,        # Logging infrastructure
      :runtime_tools, # Runtime debugging (:observer, :debugger, etc.)
      :os_mon,        # OS monitoring (memory, CPU, disk)
      :sasl          # System error reports
    ]
  end

  @doc """
  Comprehensive test coverage configuration with quality gates.

  Features:
  - ExCoveralls for coverage reporting
  - 80% minimum coverage threshold
  - HTML and JSON output formats
  - Excludes common modules that don't need coverage

  ## Coverage Exclusions

  Automatically excludes:
  - Repository modules (Ecto boilerplate)
  - Phoenix endpoints (framework code)
  - Application modules (OTP boilerplate)
  - Migration files
  - Test support modules

  ## Examples

      test_coverage: MixHelpers.test_coverage_config()
  """
  def test_coverage_config do
    [
      tool: ExCoveralls,
      summary: [threshold: 80],
      ignore_modules: [
        # Repository modules (Ecto boilerplate)
        ~r/\.Repo$/,

        # Phoenix endpoints (framework code)
        ~r/\.Endpoint$/,

        # Application modules (OTP boilerplate)
        ~r/\.Application$/,

        # Migration files
        ~r/\.Migrations\./,

        # Test support modules
        ~r/Test\.Support\./,
        ~r/\.Factory$/,
        ~r/\.DataCase$/,
        ~r/\.ConnCase$/
      ]
    ]
  end

  @doc """
  CLI environment preferences for testing and coverage tools.

  Ensures coverage tools run in the test environment and provides
  multiple output formats for different use cases.

  ## Coverage Commands

  - `coveralls` - Basic coverage report
  - `coveralls.detail` - Detailed line-by-line coverage
  - `coveralls.html` - HTML report for browser viewing
  - `coveralls.json` - JSON format for CI integration
  - `coveralls.lcov` - LCOV format for editor integration

  ## Examples

      preferred_cli_env: MixHelpers.preferred_cli_env()
  """
  def preferred_cli_env do
    [
      # Coverage tools run in test environment
      coveralls: :test,
      "coveralls.detail": :test,
      "coveralls.post": :test,
      "coveralls.html": :test,
      "coveralls.json": :test,
      "coveralls.lcov": :test,

      # Testing variations
      "test.unit": :test,
      "test.integration": :test,
      "test.e2e": :test,
      "test.watch": :test
    ]
  end

  @doc """
  Standard development aliases for consistent workflows.

  Provides common aliases that can be extended by individual apps:
  - Quality checks (formatting, linting)
  - Test organization (unit, integration, e2e)
  - Coverage reporting
  - Quick development workflows

  ## Alias Categories

  ### Quality Assurance
  - `quality` - Check formatting and run Credo
  - `quality.fix` - Fix formatting and auto-fix Credo issues

  ### Testing
  - `test.unit` - Run only unit tests (fast feedback)
  - `test.integration` - Run integration tests
  - `test.coverage` - Generate HTML coverage report
  - `test.watch` - Watch mode for continuous testing

  ### Development
  - `quick.check` - Fast compilation and formatting check
  - `quick.fix` - Quick formatting fix

  ## Examples

      defp aliases do
        MixHelpers.standard_aliases() ++
          [
            # App-specific aliases
            setup: ["deps.get", "ecto.setup"]
          ]
      end
  """
  def standard_aliases do
    [
      # Quality assurance
      quality: ["format --check-formatted", "credo --strict"],
      "quality.fix": ["format", "credo --strict --fix"],

      # Test organization
      "test.unit": ["test --only unit --trace"],
      "test.integration": ["test --only integration --timeout 120000"],
      "test.e2e": ["test --only e2e --timeout 300000 --max-cases 1"],
      "test.coverage": ["coveralls.html"],
      "test.watch": ["test.watch --stale"],

      # Quick development workflows
      "quick.check": ["compile --warnings-as-errors", "format --check-formatted"],
      "quick.fix": ["format"]
    ]
  end

  @doc """
  Dialyzer configuration for static analysis.

  Provides sensible defaults for Dialyzer type checking:
  - PLT files stored in `priv/plts/` directory
  - Common flags for comprehensive analysis
  - Excludes warnings from dependencies

  ## Features

  - **Error handling** - Catches exception handling issues
  - **Underspecs** - Finds overly broad type specifications
  - **Unmatched returns** - Catches ignored return values
  - **Unknown functions** - Catches calls to undefined functions

  ## Examples

      dialyzer: MixHelpers.dialyzer_config()
  """
  def dialyzer_config do
    [
      # PLT file configuration
      plt_file: {:no_warn, "priv/plts/dialyzer.plt"},
      plt_add_apps: [:mix, :ex_unit],
      plt_core_path: "priv/plts",
      plt_local_path: "priv/plts",

      # Analysis flags
      flags: [
        :error_handling,     # Exception handling issues
        :underspecs,         # Overly broad specs
        :unmatched_returns,  # Ignored return values
        :unknown            # Calls to undefined functions
      ],

      # Ignore warnings from dependencies
      ignore_warnings: ".dialyzer_ignore.exs"
    ]
  end

  @doc """
  Documentation configuration for ExDoc.

  Provides standard documentation settings for consistent API docs
  across all apps in the umbrella project.

  ## Features

  - README as main page
  - Logo and branding
  - Extra documentation files
  - Grouped modules by domain

  ## Examples

      docs: MixHelpers.docs_config(
        app_name: "Prismatic Storage Core",
        extras: ["README.md", "CLAUDE.md"]
      )
  """
  def docs_config(opts \\ []) do
    app_name = Keyword.get(opts, :app_name, "Prismatic Platform")
    extras = Keyword.get(opts, :extras, ["README.md"])

    [
      main: "readme",
      name: app_name,
      source_url: "https://github.com/your-org/prismatic-platform",
      homepage_url: "https://github.com/your-org/prismatic-platform",
      extras: extras,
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

  @doc """
  Development dependencies commonly needed across apps.

  Returns a list of development and testing dependencies that most
  apps in the umbrella will need.

  ## Included Dependencies

  ### Documentation
  - `ex_doc` - API documentation generation

  ### Code Quality
  - `credo` - Static code analysis
  - `dialyxir` - Dialyzer integration
  - `sobelow` - Security analysis (Phoenix apps)

  ### Testing
  - `excoveralls` - Test coverage
  - `stream_data` - Property-based testing
  - `ex_machina` - Test data factories
  - `mox` - Mocking library

  ### Development
  - `mix_test_watch` - Continuous testing
  - `ex_unit_notifier` - Desktop notifications

  ## Examples

      defp deps do
        [
          # App-specific deps
          {:my_dep, "~> 1.0"}
        ] ++ MixHelpers.development_deps()
      end
  """
  def development_deps do
    [
      # Documentation
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},

      # Code quality
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},

      # Testing
      {:excoveralls, "~> 0.18", only: :test},
      {:stream_data, "~> 1.0", only: :test},
      {:ex_machina, "~> 2.8", only: :test},
      {:mox, "~> 1.1", only: :test},

      # Development workflow
      {:mix_test_watch, "~> 1.1", only: [:dev, :test], runtime: false},
      {:ex_unit_notifier, "~> 1.3", only: :test, runtime: false}
    ]
  end

  @doc """
  Performance and profiling dependencies for development.

  Returns a list of dependencies for performance monitoring,
  profiling, and benchmarking.

  ## Included Dependencies

  ### Benchmarking
  - `benchee` - Comprehensive benchmarking
  - `benchee_html` - HTML benchmark reports
  - `benchee_json` - JSON benchmark output

  ### Profiling
  - `eflame` - Flame graph generation
  - `exprof` - Function profiling
  - `recon` - Production debugging

  ## Examples

      defp deps do
        base_deps() ++
        MixHelpers.development_deps() ++
        MixHelpers.profiling_deps()
      end
  """
  def profiling_deps do
    [
      # Benchmarking
      {:benchee, "~> 1.3", only: :dev, runtime: false},
      {:benchee_html, "~> 1.0", only: :dev, runtime: false},
      {:benchee_json, "~> 1.0", only: :dev, runtime: false},

      # Profiling
      {:eflame, "~> 1.0", only: [:dev, :test]},
      {:exprof, "~> 0.2", only: [:dev, :test]},
      {:recon, "~> 2.5", only: [:dev, :test]}
    ]
  end

  @doc """
  Complete project configuration for a typical child app.

  Combines all the helper functions into a complete project configuration
  that can be used as a template for new apps.

  ## Options

  - `:app` - Application name (required)
  - `:version` - Version string (default: "0.1.0")
  - `:elixir` - Elixir version requirement (default: "~> 1.15")
  - `:with_ecto` - Include Ecto paths (default: false)
  - `:with_phoenix` - Include Phoenix compiler (default: false)

  ## Examples

      def project do
        MixHelpers.child_app_config(
          app: :my_app,
          version: "0.1.0",
          with_ecto: true
        )
      end
  """
  def child_app_config(opts) do
    app = Keyword.fetch!(opts, :app)
    version = Keyword.get(opts, :version, "0.1.0")
    elixir_version = Keyword.get(opts, :elixir, "~> 1.15")
    with_ecto = Keyword.get(opts, :with_ecto, false)
    with_phoenix = Keyword.get(opts, :with_phoenix, false)

    base_config = [
      app: app,
      version: version,
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: elixir_version,

      # Compiler options
      elixirc_options: elixirc_options(Mix.env()),
      elixirc_paths: elixirc_paths(Mix.env(), with_ecto),

      start_permanent: Mix.env() == :prod,

      # Test coverage
      test_coverage: test_coverage_config(),
      preferred_cli_env: preferred_cli_env(),

      # Documentation
      docs: docs_config(app_name: "#{app}"),

      # Dialyzer
      dialyzer: dialyzer_config()
    ]

    if with_phoenix do
      base_config ++ [compilers: Mix.compilers() ++ [:phoenix]]
    else
      base_config
    end
  end

  # Private helper for elixirc_paths
  defp elixirc_paths(:test, true), do: ["lib", "test/support"]
  defp elixirc_paths(:test, false), do: ["lib"]
  defp elixirc_paths(_, true), do: ["lib"]
  defp elixirc_paths(_, false), do: ["lib"]
end