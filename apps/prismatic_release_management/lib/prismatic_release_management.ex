defmodule PrismaticReleaseManagement do
  @moduledoc """
  Main facade module for release management operations.

  Provides high-level interface for coordinating releases, managing versions,
  generating changelogs, enforcing quality gates, and handling Git operations.

  This module follows the Prismatic Platform patterns and integrates with the
  NO MERCY, NO DOUBTS quality framework.

  ## Core Capabilities

  * **Version Management** - Semantic versioning with automatic bumping
  * **Changelog Generation** - Automated changelog from Git commits and issues
  * **Quality Gates** - Comprehensive quality checks before releases
  * **Git Operations** - Safe Git operations with rollback capabilities
  * **Release Coordination** - End-to-end release process orchestration

  ## Usage

      # Get current version
      {:ok, version} = PrismaticReleaseManagement.current_version()

      # Create a new release
      {:ok, release} = PrismaticReleaseManagement.create_release(:patch, %{
        message: "Bug fixes and improvements",
        skip_ci: false
      })

      # Generate changelog
      {:ok, changelog} = PrismaticReleaseManagement.generate_changelog("v1.0.0", "v1.1.0")

  """
  alias PrismaticReleaseManagement.{
    ReleaseCoordinator,
    VersionManager,
    ChangelogGenerator,
    QualityGates,
    GitOperations,
    Telemetry
  }

  @type version_type :: :major | :minor | :patch | :pre
  @type release_options :: %{
          optional(:message) => String.t(),
          optional(:skip_ci) => boolean(),
          optional(:dry_run) => boolean(),
          optional(:force) => boolean(),
          optional(:changelog_sections) => [String.t()]
        }

  @type release_result :: %{
          version: String.t(),
          tag: String.t(),
          commit_sha: String.t(),
          changelog: String.t(),
          quality_score: float(),
          duration_ms: non_neg_integer()
        }

  # ============================================================================
  # Public API - Release Operations
  # ============================================================================

  @doc """
  Get the current version of the platform.

  ## Returns

  * `{:ok, version}` - Current semantic version
  * `{:error, reason}` - Error retrieving version

  ## Examples

      iex> {:ok, version} = PrismaticReleaseManagement.current_version()
      iex> version
      "0.3.0"

  """
  @spec current_version() :: {:ok, String.t()} | {:error, term()}
  def current_version do
    Telemetry.span(
      [:release, :version, :current],
      %{operation: :get_current},
      fn -> VersionManager.current_version() end
    )
  end

  @doc """
  Create a new release with automatic version bumping and quality gates.

  This is the main entry point for creating releases. It orchestrates the entire
  release process including version bumping, quality checks, changelog generation,
  Git operations, and final coordination.

  ## Parameters

  * `version_type` - Type of version bump (`:major`, `:minor`, `:patch`, `:pre`)
  * `options` - Release configuration options

  ## Options

  * `:message` - Custom release message (optional)
  * `:skip_ci` - Skip CI/CD pipeline triggers (default: false)
  * `:dry_run` - Perform all operations without actual commits (default: false)
  * `:force` - Force release even if quality gates fail (default: false)
  * `:changelog_sections` - Specific changelog sections to include (optional)

  ## Returns

  * `{:ok, release_result}` - Successful release with metadata
  * `{:error, reason}` - Release failed with reason

  ## Examples

      # Patch release
      {:ok, release} = PrismaticReleaseManagement.create_release(:patch)

      # Minor release with custom message
      {:ok, release} = PrismaticReleaseManagement.create_release(:minor, %{
        message: "New features and improvements",
        changelog_sections: ["features", "fixes"]
      })

      # Dry run to test the release process
      {:ok, release} = PrismaticReleaseManagement.create_release(:patch, %{
        dry_run: true
      })

  """
  @spec create_release(version_type(), release_options()) ::
          {:ok, release_result()} | {:error, term()}
  def create_release(version_type, options \\ %{})
      when version_type in [:major, :minor, :patch, :pre] and is_map(options) do
    Telemetry.span(
      [:release, :coordination, :create],
      %{version_type: version_type, options: options},
      fn -> ReleaseCoordinator.create_release(version_type, options) end
    )
  end

  @doc """
  Generate changelog between two versions or Git references.

  ## Parameters

  * `from` - Starting version or Git reference
  * `to` - Ending version or Git reference (defaults to HEAD)
  * `options` - Changelog generation options

  ## Options

  * `:format` - Output format (`:markdown`, `:json`, `:text`)
  * `:sections` - Specific sections to include
  * `:include_authors` - Include commit authors (default: true)
  * `:include_links` - Include issue/PR links (default: true)

  ## Returns

  * `{:ok, changelog}` - Generated changelog content
  * `{:error, reason}` - Generation failed

  ## Examples

      # Generate changelog for current version
      {:ok, changelog} = PrismaticReleaseManagement.generate_changelog("v1.0.0")

      # Generate changelog between versions
      {:ok, changelog} = PrismaticReleaseManagement.generate_changelog(
        "v1.0.0",
        "v1.1.0",
        %{format: :markdown, sections: ["features", "fixes"]}
      )

  """
  @spec generate_changelog(String.t(), String.t(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def generate_changelog(from, to \\ "HEAD", options \\ %{})
      when is_binary(from) and is_binary(to) and is_map(options) do
    Telemetry.span(
      [:release, :changelog, :generate],
      %{from: from, to: to, options: options},
      fn -> ChangelogGenerator.generate_changelog(from, to, options) end
    )
  end

  @doc """
  Run quality gates for the current state of the codebase.

  ## Parameters

  * `options` - Quality gate options

  ## Options

  * `:strict` - Use strict quality thresholds (default: true)
  * `:categories` - Specific quality categories to check
  * `:fail_fast` - Stop on first failure (default: false)

  ## Returns

  * `{:ok, result}` - Quality gates passed with scores
  * `{:error, failures}` - Quality gates failed with details

  ## Examples

      # Run all quality gates
      {:ok, result} = PrismaticReleaseManagement.run_quality_gates()

      # Run specific categories
      {:ok, result} = PrismaticReleaseManagement.run_quality_gates(%{
        categories: [:compilation, :tests, :static_analysis]
      })

  """
  @spec run_quality_gates(map()) :: {:ok, map()} | {:error, term()}
  def run_quality_gates(options \\ %{}) when is_map(options) do
    Telemetry.span(
      [:release, :quality, :check],
      %{options: options},
      fn -> QualityGates.run_all_gates(options) end
    )
  end

  @doc """
  Get detailed status of the release management system.

  ## Returns

  * `{:ok, status}` - System status information
  * `{:error, reason}` - Status check failed

  ## Examples

      iex> {:ok, status} = PrismaticReleaseManagement.system_status()
      iex> status.overall
      :healthy

  """
  @spec system_status() :: {:ok, map()} | {:error, term()}
  def system_status do
    Telemetry.span(
      [:release, :system, :status],
      %{},
      fn -> ReleaseCoordinator.system_status() end
    )
  end

  # ============================================================================
  # Public API - Git Operations
  # ============================================================================

  @doc """
  Get the current Git status including staged/unstaged changes.

  ## Returns

  * `{:ok, status}` - Git status information
  * `{:error, reason}` - Git status check failed

  ## Examples

      iex> {:ok, status} = PrismaticReleaseManagement.git_status()
      iex> Map.has_key?(status, :staged_files)
      true

  """
  @spec git_status() :: {:ok, map()} | {:error, term()}
  def git_status do
    Telemetry.span(
      [:release, :git, :status],
      %{},
      fn -> GitOperations.git_status() end
    )
  end

  @doc """
  Create a Git tag for a specific version.

  ## Parameters

  * `version` - Version to tag
  * `options` - Tagging options

  ## Options

  * `:annotated` - Create annotated tag (default: true)
  * `:message` - Tag message (optional)
  * `:sign` - Sign the tag with GPG (default: false)

  ## Returns

  * `{:ok, tag}` - Tag created successfully
  * `{:error, reason}` - Tag creation failed

  ## Examples

      # Create annotated tag
      {:ok, tag} = PrismaticReleaseManagement.create_tag("v1.0.0")

      # Create signed tag with message
      {:ok, tag} = PrismaticReleaseManagement.create_tag("v1.0.0", %{
        message: "Release v1.0.0",
        sign: true
      })

  """
  @spec create_tag(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def create_tag(version, options \\ %{}) when is_binary(version) and is_map(options) do
    Telemetry.span(
      [:release, :git, :tag],
      %{version: version, options: options},
      fn -> GitOperations.create_tag(version, options) end
    )
  end

  # ============================================================================
  # Public API - Metrics and Reporting
  # ============================================================================

  @doc """
  Get release metrics and statistics.

  ## Parameters

  * `period` - Time period for metrics (`:day`, `:week`, `:month`, `:year`, `:all`)
  * `options` - Metrics options

  ## Returns

  * `{:ok, metrics}` - Release metrics data
  * `{:error, reason}` - Metrics collection failed

  ## Examples

      # Get weekly metrics
      {:ok, metrics} = PrismaticReleaseManagement.release_metrics(:week)

      # Get all-time metrics
      {:ok, metrics} = PrismaticReleaseManagement.release_metrics(:all)

  """
  @spec release_metrics(atom(), map()) :: {:ok, map()} | {:error, term()}
  def release_metrics(period \\ :month, options \\ %{})
      when period in [:day, :week, :month, :year, :all] and is_map(options) do
    Telemetry.span(
      [:release, :metrics, :collect],
      %{period: period, options: options},
      fn -> ReleaseCoordinator.collect_metrics(period, options) end
    )
  end

  # ============================================================================
  # Public API - Configuration and Utilities
  # ============================================================================

  @doc """
  Get the current configuration for release management.

  ## Returns

  * `{:ok, config}` - Current configuration
  * `{:error, reason}` - Configuration access failed

  ## Examples

      iex> {:ok, config} = PrismaticReleaseManagement.get_config()
      iex> Map.has_key?(config, :quality_gates)
      true

  """
  @spec get_config() :: {:ok, map()} | {:error, term()}
  def get_config do
    ReleaseCoordinator.get_config()
  end

  @doc """
  Validate the current environment for release operations.

  ## Returns

  * `{:ok, validation}` - Environment validation results
  * `{:error, issues}` - Environment validation failed

  ## Examples

      iex> {:ok, validation} = PrismaticReleaseManagement.validate_environment()
      iex> validation.git_available
      true

  """
  @spec validate_environment() :: {:ok, map()} | {:error, [map()]}
  def validate_environment do
    ReleaseCoordinator.validate_environment()
  end
end