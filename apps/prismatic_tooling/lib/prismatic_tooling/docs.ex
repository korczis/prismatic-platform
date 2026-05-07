defmodule PrismaticTooling.Docs do
  @moduledoc """
  Documentation enforcement system for Prismatic Platform.

  This module provides comprehensive documentation validation, generation, and
  enforcement capabilities for all 74+ umbrella applications. It ensures complete
  compliance with hierarchical documentation requirements and prevents documentation debt.

  ## Architecture

  The documentation system enforces a hierarchical structure:

  ```
  apps/{app_name}/
  ├── README.md          # User documentation (required)
  ├── CLAUDE.md          # Developer guide (required)
  └── mix.exs            # Project configuration (required)
  ```

  ## Key Features

  - **Validation**: Complete documentation presence and link validation
  - **Generation**: Template-based generation for missing files
  - **Enforcement**: Pre-commit hooks and CI/CD integration
  - **Monitoring**: Coverage metrics and compliance reporting

  ## Usage

      # Validate all documentation
      {:ok, results} = PrismaticTooling.Docs.validate_all()

      # Check specific app
      {:ok, results} = PrismaticTooling.Docs.validate_app("prismatic_core")

      # Get coverage statistics
      {:ok, stats} = PrismaticTooling.Docs.coverage_stats()

      # Generate missing documentation
      {:ok, generated} = PrismaticTooling.Docs.generate_missing()

  ## Configuration

  Documentation requirements are configurable via application environment:

      config :prismatic_tooling, :docs,
        required_files: ~w(README.md CLAUDE.md),
        optional_files: ~w(CHANGELOG.md ARCHITECTURE.md),
        enforce_frontmatter: true,
        enforce_links: true
  """

  alias PrismaticTooling.Docs.{Generator, LinkChecker, Stats, Validator}

  @type validation_result :: %{
          status: :ok | :error | :warning,
          issues: [issue()],
          app: String.t(),
          files_checked: non_neg_integer(),
          files_missing: [String.t()]
        }

  @type issue :: %{
          type: :missing_file | :invalid_frontmatter | :broken_link | :empty_section,
          file: String.t(),
          description: String.t(),
          severity: :critical | :high | :medium | :low
        }

  @type coverage_stats :: %{
          total_apps: non_neg_integer(),
          apps_compliant: non_neg_integer(),
          apps_partial: non_neg_integer(),
          apps_missing: non_neg_integer(),
          coverage_percentage: float(),
          readme_coverage: float(),
          claude_coverage: float()
        }

  # Required documentation files for each app
  @required_files ~w(README.md CLAUDE.md)

  # Optional but recommended files
  @optional_files ~w(CHANGELOG.md)

  # Apps root directory
  @apps_path "apps"

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Validates all documentation across all umbrella applications.

  Checks for:
  - Required files presence (README.md, CLAUDE.md)
  - Markdown syntax validity
  - Required sections in each file
  - Link integrity

  ## Options

  - `:check_links` - Validate internal links (default: true)
  - `:check_frontmatter` - Validate YAML frontmatter (default: true)
  - `:apps` - List of specific apps to check (default: all)

  ## Returns

  - `{:ok, results}` - Validation results for all apps
  - `{:error, reason}` - If validation fails to run
  """
  @spec validate_all(keyword()) :: {:ok, [validation_result()]} | {:error, term()}
  def validate_all(opts \\ []) do
    apps = Keyword.get(opts, :apps, list_apps())

    results =
      apps
      |> Task.async_stream(
        fn app -> {app, validate_app(app, opts)} end,
        max_concurrency: System.schedulers_online(),
        timeout: 30_000
      )
      |> Enum.map(fn
        {:ok, {app, {:ok, result}}} -> Map.put(result, :app, app)
        {:ok, {app, {:error, reason}}} -> %{app: app, status: :error, reason: reason}
        {:error, reason} -> %{status: :error, reason: reason}
      end)

    {:ok, results}
  end

  @doc """
  Validates documentation for a specific application.

  ## Parameters

  - `app_name` - Name of the application to validate

  ## Returns

  - `{:ok, validation_result}` - Validation results
  - `{:error, reason}` - If app doesn't exist
  """
  @spec validate_app(String.t(), keyword()) :: {:ok, validation_result()} | {:error, term()}
  def validate_app(app_name, opts \\ []) do
    app_path = Path.join(@apps_path, app_name)

    if File.dir?(app_path) do
      Validator.validate(app_path, app_name, opts)
    else
      {:error, :app_not_found}
    end
  end

  @doc """
  Validates all documentation links across the platform.

  Checks:
  - Internal markdown links between apps
  - Links to root documentation
  - Links to external resources (HTTP/HTTPS)
  - Anchor references within files

  ## Options

  - `:check_external` - Also validate external URLs (default: false, slow)
  - `:timeout` - HTTP timeout for external links (default: 5000ms)

  ## Returns

  - `{:ok, link_results}` - Link validation results
  """
  @spec validate_links(keyword()) :: {:ok, map()} | {:error, term()}
  def validate_links(opts \\ []) do
    LinkChecker.check_all(opts)
  end

  @doc """
  Generates missing documentation from templates.

  Creates README.md and CLAUDE.md files for apps that are missing them,
  using intelligent templates based on app analysis.

  ## Options

  - `:apps` - Specific apps to generate for (default: all missing)
  - `:dry_run` - Preview what would be generated (default: false)
  - `:overwrite` - Replace existing files (default: false)

  ## Returns

  - `{:ok, generated_files}` - List of generated file paths
  """
  @spec generate_missing(keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def generate_missing(opts \\ []) do
    Generator.generate_missing(opts)
  end

  @doc """
  Returns documentation coverage statistics.

  ## Returns

  - `{:ok, coverage_stats}` - Coverage statistics
  """
  @spec coverage_stats() :: {:ok, coverage_stats()}
  def coverage_stats do
    Stats.calculate_coverage()
  end

  @doc """
  Provides a binary verdict for CI/CD systems.

  Returns `:ok` if all required documentation is present and valid,
  `:error` otherwise. This is the primary decision point for blocking
  builds/deployments.

  ## Returns

  - `:ok` - All documentation requirements met
  - `:error` - Documentation requirements not met
  """
  @spec verdict() :: :ok | :error
  def verdict do
    {:ok, results} = validate_all(check_links: false)
    has_errors = Enum.any?(results, fn r -> r.status == :error end)
    if has_errors, do: :error, else: :ok
  end

  @doc """
  Returns the health status for monitoring systems.

  ## Returns

  - `:healthy` - All docs present and valid
  - `:degraded` - Some docs missing or have warnings
  - `:unhealthy` - Critical docs missing
  - `:critical` - Documentation system failure
  """
  @spec health_status() :: :healthy | :degraded | :unhealthy | :critical
  def health_status do
    {:ok, stats} = coverage_stats()

    cond do
      stats.coverage_percentage >= 95.0 -> :healthy
      stats.coverage_percentage >= 80.0 -> :degraded
      stats.coverage_percentage >= 50.0 -> :unhealthy
      true -> :critical
    end
  end

  @doc """
  Lists all umbrella applications.

  ## Returns

  - List of application names
  """
  @spec list_apps() :: [String.t()]
  def list_apps do
    @apps_path
    |> File.ls!()
    |> Enum.filter(fn name ->
      path = Path.join(@apps_path, name)
      File.dir?(path) and File.exists?(Path.join(path, "mix.exs"))
    end)
    |> Enum.sort()
  end

  @doc """
  Returns the list of required documentation files.
  """
  @spec required_files() :: [String.t()]
  def required_files, do: @required_files

  @doc """
  Returns the list of optional documentation files.
  """
  @spec optional_files() :: [String.t()]
  def optional_files, do: @optional_files
end
