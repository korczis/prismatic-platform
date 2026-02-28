defmodule PrismaticReleaseManagement.ReleaseCoordinator do
  @moduledoc """
  Central coordinator for end-to-end release operations.

  Orchestrates the entire release process including version management,
  quality gate enforcement, changelog generation, Git operations, and
  final release coordination. Implements the NO MERCY, NO DOUBTS doctrine.

  ## State

  The coordinator maintains state about:
  * Current release operations
  * Quality gate results
  * Release history and metrics
  * System configuration

  ## Architecture

  This GenServer coordinates multiple subsystems:
  * VersionManager - Semantic version management
  * QualityGates - Comprehensive quality enforcement
  * ChangelogGenerator - Automated changelog creation
  * GitOperations - Safe Git operations with rollback
  * MetricsCollector - Release metrics and telemetry

  """
  use GenServer

  require Logger

  alias PrismaticReleaseManagement.{
    VersionManager,
    QualityGates,
    ChangelogGenerator,
    GitOperations,
    MetricsCollector,
    Telemetry
  }

  @typedoc "Release coordination state"
  @type state :: %{
          current_releases: map(),
          release_history: [map()],
          system_config: map(),
          metrics: map()
        }

  @typedoc "Release operation identifier"
  @type release_id :: String.t()

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the release coordinator GenServer.

  ## Examples

      iex> {:ok, pid} = PrismaticReleaseManagement.ReleaseCoordinator.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new release with comprehensive coordination.

  This function orchestrates the entire release process:
  1. Validates environment and prerequisites
  2. Runs quality gates (NO MERCY enforcement)
  3. Bumps version according to semantic versioning
  4. Generates comprehensive changelog
  5. Creates Git commit and tag
  6. Collects release metrics
  7. Emits telemetry events

  ## Parameters

  * `version_type` - Type of version bump
  * `options` - Release configuration options

  ## Returns

  * `{:ok, release_result}` - Successful release with complete metadata
  * `{:error, reason}` - Release failed with detailed reason

  """
  @spec create_release(atom(), map()) :: {:ok, map()} | {:error, term()}
  def create_release(version_type, options) do
    GenServer.call(__MODULE__, {:create_release, version_type, options}, 300_000)
  end

  @doc """
  Get comprehensive system status including all subsystems.

  ## Returns

  * `{:ok, status}` - Complete system status
  * `{:error, reason}` - Status collection failed

  """
  @spec system_status() :: {:ok, map()} | {:error, term()}
  def system_status do
    GenServer.call(__MODULE__, :system_status)
  end

  @doc """
  Get recent releases from the release history.

  ## Parameters

  * `limit` - Maximum number of releases to return

  ## Returns

  * `{:ok, releases}` - List of recent releases
  * `{:error, reason}` - Failed to retrieve releases

  """
  @spec recent_releases(non_neg_integer()) :: {:ok, [map()]} | {:error, term()}
  def recent_releases(limit \\ 10) do
    GenServer.call(__MODULE__, {:recent_releases, limit})
  end

  @doc """
  Collect release metrics for a specified time period.

  ## Parameters

  * `period` - Time period for metrics
  * `options` - Metrics collection options

  ## Returns

  * `{:ok, metrics}` - Collected metrics data
  * `{:error, reason}` - Metrics collection failed

  """
  @spec collect_metrics(atom(), map()) :: {:ok, map()} | {:error, term()}
  def collect_metrics(period, options) do
    GenServer.call(__MODULE__, {:collect_metrics, period, options})
  end

  @doc """
  Get current configuration for release management.

  ## Returns

  * `{:ok, config}` - Current configuration
  * `{:error, reason}` - Configuration access failed

  """
  @spec get_config() :: {:ok, map()} | {:error, term()}
  def get_config do
    GenServer.call(__MODULE__, :get_config)
  end

  @doc """
  Validate the environment for release operations.

  ## Returns

  * `{:ok, validation}` - Environment validation results
  * `{:error, issues}` - Environment issues found

  """
  @spec validate_environment() :: {:ok, map()} | {:error, [map()]}
  def validate_environment do
    GenServer.call(__MODULE__, :validate_environment)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("Starting PrismaticReleaseManagement.ReleaseCoordinator")

    state = %{
      current_releases: %{},
      release_history: [],
      system_config: load_system_config(),
      metrics: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_release, version_type, options}, _from, state) do
    Logger.info("Creating release: #{version_type} with options: #{inspect(options)}")

    release_id = generate_release_id()

    try do
      # Execute the comprehensive release process
      result = execute_release_process(release_id, version_type, options, state)

      # Update state with successful release
      updated_state = record_successful_release(state, release_id, result)

      {:reply, {:ok, result}, updated_state}
    catch
      kind, reason ->
        Logger.error("Release #{release_id} failed: #{inspect({kind, reason})}")

        # Update state with failed release
        updated_state = record_failed_release(state, release_id, {kind, reason})

        {:reply, {:error, {:release_failed, reason}}, updated_state}
    end
  end

  @impl true
  def handle_call(:system_status, _from, state) do
    status = collect_system_status(state)
    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:collect_metrics, period, options}, _from, state) do
    case MetricsCollector.collect_metrics(period, options) do
      {:ok, metrics} ->
        updated_state = %{state | metrics: Map.merge(state.metrics, metrics)}
        {:reply, {:ok, metrics}, updated_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, {:ok, state.system_config}, state}
  end

  @impl true
  def handle_call({:recent_releases, limit}, _from, state) do
    releases = Enum.take(state.release_history, limit)
    {:reply, {:ok, releases}, state}
  end

  @impl true
  def handle_call(:validate_environment, _from, state) do
    validation = perform_environment_validation()
    {:reply, validation, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec execute_release_process(release_id(), atom(), map(), state()) :: map()
  defp execute_release_process(release_id, version_type, options, _state) do
    start_time = System.monotonic_time()

    # Step 1: Environment validation
    validate_environment_or_fail()

    # Step 2: Quality gates (NO MERCY enforcement)
    unless Map.get(options, :force, false) do
      enforce_quality_gates_or_fail(options)
    end

    # Step 3: Version management
    {:ok, new_version} = VersionManager.bump_version(version_type, options)
    Logger.info("Version bumped to: #{new_version}")

    # Step 4: Changelog generation
    {:ok, changelog} = generate_release_changelog(new_version, options)
    Logger.info("Changelog generated: #{byte_size(changelog)} bytes")

    # Step 5: Git operations
    {:ok, git_result} = perform_git_operations(new_version, changelog, options)
    Logger.info("Git operations completed: #{inspect(git_result)}")

    # Step 6: Metrics collection
    metrics = collect_release_metrics(release_id, start_time)

    # Step 7: Build comprehensive result
    %{
      release_id: release_id,
      version: new_version,
      tag: git_result.tag,
      commit_sha: git_result.commit_sha,
      changelog: changelog,
      quality_score: metrics.quality_score,
      duration_ms: metrics.duration_ms,
      timestamp: DateTime.utc_now(),
      options: options,
      git_operations: git_result
    }
  end

  @spec validate_environment_or_fail() :: :ok | no_return()
  defp validate_environment_or_fail do
    case perform_environment_validation() do
      {:ok, %{valid: true}} ->
        :ok

      {:error, reason} ->
        raise "Environment validation failed: #{inspect(reason)}"
    end
  end

  @spec enforce_quality_gates_or_fail(map()) :: :ok | no_return()
  defp enforce_quality_gates_or_fail(options) do
    Logger.info("Enforcing quality gates (NO MERCY mode)")

    case QualityGates.run_all_gates(options) do
      {:ok, %{passed: true, score: score}} ->
        Logger.info("Quality gates passed with score: #{score}")
        Telemetry.emit([:release, :quality, :gate, :passed], %{score: score})
        :ok

      {:ok, %{passed: false, failures: failures, score: score}} ->
        Logger.error("Quality gates failed with score: #{score}, failures: #{inspect(failures)}")
        Telemetry.emit([:release, :quality, :gate, :failed], %{score: score, failure_count: length(failures)})
        raise "Quality gates failed (NO MERCY): #{inspect(failures)}"

      {:error, reason} ->
        Logger.error("Quality gates error: #{inspect(reason)}")
        raise "Quality gates system error: #{inspect(reason)}"
    end
  end

  @spec generate_release_changelog(String.t(), map()) :: {:ok, String.t()} | no_return()
  defp generate_release_changelog(_version, options) do
    case VersionManager.previous_version() do
      {:ok, previous_version} ->
        changelog_options = Map.get(options, :changelog_options, %{})
        ChangelogGenerator.generate_changelog(previous_version, "HEAD", changelog_options)

      {:error, :no_previous_version} ->
        ChangelogGenerator.generate_changelog("", "HEAD", %{initial_release: true})

      {:error, reason} ->
        raise "Failed to determine previous version: #{inspect(reason)}"
    end
  end

  @spec perform_git_operations(String.t(), String.t(), map()) :: {:ok, map()} | no_return()
  defp perform_git_operations(version, changelog, options) do
    dry_run = Map.get(options, :dry_run, false)
    message = Map.get(options, :message, "Release #{version}")

    case GitOperations.create_release_commit(version, changelog, message, dry_run) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> raise "Git operations failed: #{inspect(reason)}"
    end
  end

  @spec collect_release_metrics(release_id(), integer()) :: map()
  defp collect_release_metrics(release_id, start_time) do
    duration_ms = (System.monotonic_time() - start_time) |> System.convert_time_unit(:native, :millisecond)

    # Collect quality score from recent quality gates
    quality_score = case QualityGates.last_quality_score() do
      {:ok, score} -> score
      _ -> 0.0
    end

    metrics = %{
      release_id: release_id,
      duration_ms: duration_ms,
      quality_score: quality_score,
      timestamp: DateTime.utc_now()
    }

    # Emit telemetry
    Telemetry.gauge([:release, :duration], duration_ms, %{release_id: release_id})
    Telemetry.gauge([:release, :quality_score], quality_score, %{release_id: release_id})
    Telemetry.counter([:release, :count], 1, %{release_id: release_id})

    metrics
  end

  @spec record_successful_release(state(), release_id(), map()) :: state()
  defp record_successful_release(state, release_id, result) do
    # Remove from current releases
    current_releases = Map.delete(state.current_releases, release_id)

    # Add to release history
    release_history = [result | state.release_history] |> Enum.take(100)

    %{state | current_releases: current_releases, release_history: release_history}
  end

  @spec record_failed_release(state(), release_id(), term()) :: state()
  defp record_failed_release(state, release_id, error) do
    # Remove from current releases
    current_releases = Map.delete(state.current_releases, release_id)

    # Add failure to history
    failure_record = %{
      release_id: release_id,
      status: :failed,
      error: error,
      timestamp: DateTime.utc_now()
    }

    release_history = [failure_record | state.release_history] |> Enum.take(100)

    %{state | current_releases: current_releases, release_history: release_history}
  end

  @spec collect_system_status(state()) :: map()
  defp collect_system_status(state) do
    %{
      overall: :healthy,
      coordinator: %{
        status: :running,
        current_releases: map_size(state.current_releases),
        release_history_count: length(state.release_history)
      },
      subsystems: collect_subsystem_status(),
      environment: perform_environment_validation(),
      last_release: List.first(state.release_history),
      uptime: get_uptime()
    }
  end

  @spec collect_subsystem_status() :: map()
  defp collect_subsystem_status do
    %{
      version_manager: check_process_status(VersionManager),
      quality_gates: check_process_status(QualityGates),
      changelog_generator: check_process_status(ChangelogGenerator),
      git_operations: check_process_status(GitOperations),
      metrics_collector: check_process_status(MetricsCollector)
    }
  end

  @spec check_process_status(module()) :: :running | :stopped | :unknown
  defp check_process_status(module) do
    case GenServer.whereis(module) do
      pid when is_pid(pid) ->
        if Process.alive?(pid), do: :running, else: :stopped
      _ ->
        :unknown
    end
  end

  @spec perform_environment_validation() :: {:ok, map()} | {:error, [map()]}
  defp perform_environment_validation do
    validations = [
      validate_git_availability(),
      validate_working_directory(),
      validate_git_repository(),
      validate_git_configuration(),
      validate_quality_tools(),
      validate_dependencies()
    ]

    issues = Enum.filter(validations, fn {status, _} -> status == :error end)

    if Enum.empty?(issues) do
      {:ok, %{valid: true, checks: validations}}
    else
      {:error, issues}
    end
  end

  @spec validate_git_availability() :: {:ok, String.t()} | {:error, String.t()}
  defp validate_git_availability do
    case System.cmd("git", ["--version"]) do
      {version, 0} ->
        {:ok, String.trim(version)}
      _ ->
        {:error, "Git is not available"}
    end
  end

  @spec validate_working_directory() :: {:ok, String.t()} | {:error, String.t()}
  defp validate_working_directory do
    case File.cwd() do
      {:ok, path} -> {:ok, path}
      {:error, reason} -> {:error, "Cannot determine working directory: #{inspect(reason)}"}
    end
  end

  @spec validate_git_repository() :: {:ok, String.t()} | {:error, String.t()}
  defp validate_git_repository do
    case System.cmd("git", ["rev-parse", "--git-dir"]) do
      {git_dir, 0} ->
        {:ok, String.trim(git_dir)}
      _ ->
        {:error, "Not a Git repository"}
    end
  end

  @spec validate_git_configuration() :: {:ok, map()} | {:error, String.t()}
  defp validate_git_configuration do
    with {:ok, name} <- get_git_config("user.name"),
         {:ok, email} <- get_git_config("user.email") do
      {:ok, %{name: name, email: email}}
    else
      _ -> {:error, "Git user configuration missing"}
    end
  end

  @spec get_git_config(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp get_git_config(key) do
    case System.cmd("git", ["config", key]) do
      {value, 0} -> {:ok, String.trim(value)}
      _ -> {:error, "Missing git config: #{key}"}
    end
  end

  @spec validate_quality_tools() :: {:ok, [String.t()]} | {:error, String.t()}
  defp validate_quality_tools do
    tools = ["mix", "elixir"]

    available_tools =
      Enum.filter(tools, fn tool ->
        case System.cmd(tool, ["--version"]) do
          {_, 0} -> true
          _ -> false
        end
      end)

    if length(available_tools) == length(tools) do
      {:ok, available_tools}
    else
      missing = tools -- available_tools
      {:error, "Missing quality tools: #{Enum.join(missing, ", ")}"}
    end
  end

  @spec validate_dependencies() :: {:ok, String.t()} | {:error, String.t()}
  defp validate_dependencies do
    case System.cmd("mix", ["deps.check"]) do
      {_, 0} -> {:ok, "Dependencies satisfied"}
      _ -> {:error, "Dependency issues detected"}
    end
  end

  @spec load_system_config() :: map()
  defp load_system_config do
    %{
      quality_gates: %{
        strict_mode: true,
        required_coverage: 80.0,
        max_warnings: 0
      },
      git_operations: %{
        require_clean_working_tree: true,
        push_after_tag: true,
        sign_tags: false
      },
      changelog: %{
        format: :markdown,
        include_authors: true,
        include_links: true
      },
      versioning: %{
        scheme: :semantic,
        prefix: "v"
      }
    }
  end

  @spec generate_release_id() :: String.t()
  defp generate_release_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "release_#{timestamp}_#{random}"
  end

  @spec get_uptime() :: non_neg_integer()
  defp get_uptime do
    :erlang.statistics(:wall_clock) |> elem(0) |> div(1000)
  end
end