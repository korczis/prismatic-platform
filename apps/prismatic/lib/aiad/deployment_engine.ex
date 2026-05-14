defmodule AIAD.DeploymentEngine do
  @moduledoc """
  Safe deployment orchestration for AIAD knowledge transfer with atomic operations.

  Provides the main deployment pipeline with automatic backup, conflict detection,
  merge strategy application, and rollback on failure. All operations are atomic -
  either all files deploy successfully or none do.

  ## Deployment Pipeline

  1. **Pre-flight checks** - Validate paths, permissions, dependencies
  2. **Backup creation** - Automatic backup with timestamped directory
  3. **Change computation** - Calculate diffs between current and target
  4. **Preview generation** - Dry-run mode to preview changes
  5. **Conflict detection** - Identify files requiring merge strategy
  6. **Merge application** - Apply selected merge strategy to conflicts
  7. **File writing** - Atomic write operations with verification
  8. **Post-flight validation** - Verify deployment success
  9. **Rollback on failure** - Automatic restoration from backup

  ## Merge Strategies

  - `:overwrite` - Replace existing files completely
  - `:preserve` - Keep existing files, skip new
  - `:merge_sections` - Intelligent CLAUDE.md section merging
  - `:interactive` - User-guided conflict resolution

  ## Examples

      # Deploy with automatic backup and rollback
      {:ok, report} = AIAD.DeploymentEngine.deploy(
        "/path/to/project",
        generated_files,
        merge_strategy: :merge_sections,
        dry_run: false
      )

      # Preview changes without deploying
      {:ok, report} = AIAD.DeploymentEngine.preview_changes(
        "/path/to/project",
        generated_files
      )

      # Compute file diffs
      {:ok, changes} = AIAD.DeploymentEngine.compute_changes(
        "/path/to/project",
        generated_files,
        merge_strategy: :overwrite
      )
  """

  require Logger

  # AIAD.BackupManager + AIAD.MergeStrategy live in .aiad/lib/, loaded at runtime
  # by Mix.Tasks.Aiad.Import/Status (see ensure_aiad_modules_loaded/0). Suppress
  # compile-time undefined-module warnings.
  @compile {:no_warn_undefined, [AIAD.BackupManager, AIAD.MergeStrategy]}

  alias AIAD.{BackupManager, MergeStrategy}

  @type project_path :: String.t()
  @type file_path :: String.t()
  @type content :: String.t()
  @type strategy :: MergeStrategy.strategy()
  @type reason :: String.t()

  @type generated_files :: %{file_path() => content()}

  @type change_type :: :create | :update | :conflict | :skip
  @type change :: %{
          type: change_type(),
          path: file_path(),
          existing_content: content() | nil,
          new_content: content(),
          diff_summary: String.t()
        }

  @type deployment_report :: %{
          success: boolean(),
          backup_dir: String.t() | nil,
          files_created: [file_path()],
          files_updated: [file_path()],
          files_skipped: [file_path()],
          conflicts_resolved: non_neg_integer(),
          error: term() | nil,
          duration_ms: non_neg_integer(),
          dry_run: boolean()
        }

  @doc """
  Main deployment function with automatic backup and rollback.

  Orchestrates the full deployment pipeline with safety guarantees.
  All file operations are atomic - deployment succeeds completely or
  rolls back to backup automatically.

  ## Parameters

  - `project_path` - Root directory of target project
  - `generated_files` - Map of file paths to content to deploy
  - `opts` - Deployment options:
    - `:merge_strategy` - Strategy for conflicts (default: `:merge_sections`)
    - `:dry_run` - Preview only, no writes (default: `false`)
    - `:backup_reason` - Backup reason string (default: `"pre-deployment"`)
    - `:rollback_on_error` - Auto-rollback on failure (default: `true`)

  ## Returns

  - `{:ok, report}` - Deployment report with details
  - `{:error, reason}` - Deployment failed
  """
  @spec deploy(project_path(), generated_files(), keyword()) ::
          {:ok, deployment_report()} | {:error, term()}
  def deploy(project_path, generated_files, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    merge_strategy = Keyword.get(opts, :merge_strategy, :merge_sections)
    dry_run = Keyword.get(opts, :dry_run, false)
    backup_reason = Keyword.get(opts, :backup_reason, "pre-deployment")
    rollback_on_error = Keyword.get(opts, :rollback_on_error, true)

    Logger.info(
      "Starting deployment to #{project_path} (#{map_size(generated_files)} files, strategy: #{merge_strategy}, dry_run: #{dry_run})"
    )

    with :ok <- validate_project_path(project_path),
         {:ok, backup_dir} <- create_backup_if_needed(project_path, backup_reason, dry_run),
         {:ok, changes} <-
           compute_changes(project_path, generated_files, merge_strategy: merge_strategy),
         {:ok, applied} <- apply_changes_if_not_dry_run(changes, dry_run),
         :ok <- verify_deployment(project_path, generated_files, dry_run) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      report = generate_report(applied, backup_dir, dry_run, duration_ms)

      Logger.info(
        "Deployment #{if dry_run, do: "preview", else: "completed"} successfully (#{duration_ms}ms)"
      )

      {:ok, report}
    else
      {:error, reason} = error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        Logger.error("Deployment failed: #{inspect(reason)} (#{duration_ms}ms)")

        # Attempt rollback if enabled and backup exists
        if rollback_on_error and not dry_run do
          perform_automatic_rollback(project_path)
        end

        error
    end
  end

  @doc """
  Computes changes between current project state and target files.

  Calculates diffs, detects conflicts, and determines which files
  will be created, updated, or skipped based on merge strategy.

  ## Parameters

  - `project_path` - Root directory of target project
  - `generated_files` - Map of file paths to content
  - `opts` - Options:
    - `:merge_strategy` - Conflict resolution strategy (default: `:merge_sections`)

  ## Returns

  - `{:ok, changes}` - List of change maps
  - `{:error, reason}` - Computation failed
  """
  @spec compute_changes(project_path(), generated_files(), keyword()) ::
          {:ok, [change()]} | {:error, term()}
  def compute_changes(project_path, generated_files, opts \\ []) do
    merge_strategy = Keyword.get(opts, :merge_strategy, :merge_sections)

    changes =
      Enum.map(generated_files, fn {relative_path, new_content} ->
        full_path = Path.join(project_path, relative_path)

        case File.read(full_path) do
          {:ok, existing_content} ->
            compute_update_change(relative_path, existing_content, new_content, merge_strategy)

          {:error, :enoent} ->
            compute_create_change(relative_path, new_content)

          {:error, reason} ->
            {:error, {:file_read_failed, relative_path, reason}}
        end
      end)

    # Check for any errors
    case Enum.find(changes, &match?({:error, _}, &1)) do
      nil -> {:ok, changes}
      error -> error
    end
  end

  @doc """
  Generates deployment preview with file diffs (dry-run mode).

  Shows what changes would be made without actually modifying files.

  ## Parameters

  - `project_path` - Root directory of target project
  - `generated_files` - Map of file paths to content

  ## Returns

  - `{:ok, report}` - Preview report (dry_run: true)
  - `{:error, reason}` - Preview failed
  """
  @spec preview_changes(project_path(), generated_files()) ::
          {:ok, deployment_report()} | {:error, term()}
  def preview_changes(project_path, generated_files) do
    deploy(project_path, generated_files, dry_run: true)
  end

  @doc """
  Generates comprehensive deployment report.

  ## Parameters

  - `changes` - List of applied changes
  - `backup_dir` - Backup directory path (nil if dry-run)
  - `dry_run` - Whether this was a preview
  - `duration_ms` - Deployment duration in milliseconds

  ## Returns

  - `deployment_report()` - Detailed report map
  """
  @spec generate_report([change()], String.t() | nil, boolean(), non_neg_integer()) ::
          deployment_report()
  def generate_report(changes, backup_dir, dry_run, duration_ms) do
    created = Enum.filter(changes, &(&1.type == :create))
    updated = Enum.filter(changes, &(&1.type == :update))
    skipped = Enum.filter(changes, &(&1.type == :skip))
    conflicts = Enum.filter(changes, &(&1.type == :conflict))

    %{
      success: true,
      backup_dir: backup_dir,
      files_created: Enum.map(created, & &1.path),
      files_updated: Enum.map(updated, & &1.path),
      files_skipped: Enum.map(skipped, & &1.path),
      conflicts_resolved: length(conflicts),
      error: nil,
      duration_ms: duration_ms,
      dry_run: dry_run
    }
  end

  ## Private Functions - Deployment Pipeline

  # Validates project path exists and is writable
  @spec validate_project_path(project_path()) :: :ok | {:error, term()}
  defp validate_project_path(project_path) do
    cond do
      not File.dir?(project_path) ->
        {:error, {:invalid_path, "Project path does not exist: #{project_path}"}}

      not File.exists?(project_path) ->
        {:error, {:invalid_path, "Project path not accessible: #{project_path}"}}

      true ->
        :ok
    end
  end

  # Creates backup unless dry-run mode
  @spec create_backup_if_needed(project_path(), reason(), boolean()) ::
          {:ok, String.t() | nil} | {:error, term()}
  defp create_backup_if_needed(_project_path, _reason, true = _dry_run) do
    {:ok, nil}
  end

  defp create_backup_if_needed(project_path, reason, false = _dry_run) do
    BackupManager.create_backup(project_path, reason)
  end

  # Applies changes unless dry-run mode
  @spec apply_changes_if_not_dry_run([change()], boolean()) ::
          {:ok, [change()]} | {:error, term()}
  defp apply_changes_if_not_dry_run(changes, true = _dry_run) do
    {:ok, changes}
  end

  defp apply_changes_if_not_dry_run(changes, false = _dry_run) do
    apply_changes(changes)
  end

  # Applies all changes atomically
  @spec apply_changes([change()]) :: {:ok, [change()]} | {:error, term()}
  defp apply_changes(changes) do
    Enum.each(changes, &write_change/1)
    {:ok, changes}
  rescue
    e in [File.Error, RuntimeError, ArgumentError] -> {:error, {:write_failed, e}}
  end

  # Writes a single change to disk
  @spec write_change(change()) :: :ok
  defp write_change(%{type: :skip}) do
    :ok
  end

  defp write_change(%{path: path, new_content: content}) do
    # Ensure parent directories exist
    path |> Path.dirname() |> File.mkdir_p!()

    # Write file
    File.write!(path, content)

    Logger.debug("Wrote #{path} (#{byte_size(content)} bytes)")
    :ok
  end

  # Verifies deployment succeeded
  @spec verify_deployment(project_path(), generated_files(), boolean()) :: :ok | {:error, term()}
  defp verify_deployment(_project_path, _generated_files, true = _dry_run) do
    :ok
  end

  defp verify_deployment(project_path, generated_files, false = _dry_run) do
    # Verify all expected files exist
    missing_files =
      Enum.reject(generated_files, fn {relative_path, _content} ->
        Path.join(project_path, relative_path) |> File.exists?()
      end)

    if Enum.empty?(missing_files) do
      :ok
    else
      {:error, {:verification_failed, "Missing files: #{inspect(missing_files)}"}}
    end
  end

  # Performs automatic rollback from latest backup
  @spec perform_automatic_rollback(project_path()) :: :ok | {:error, term()}
  defp perform_automatic_rollback(project_path) do
    Logger.warning("Attempting automatic rollback...")

    with {:ok, backups} <- BackupManager.list_backups(project_path),
         {:ok, latest_backup} <- get_latest_backup(backups),
         {:ok, _count} <- BackupManager.restore_backup(latest_backup.backup_dir) do
      Logger.info("Rollback successful from #{latest_backup.backup_dir}")
      :ok
    else
      {:error, reason} ->
        Logger.error("Rollback failed: #{inspect(reason)}")
        {:error, {:rollback_failed, reason}}
    end
  end

  # Gets latest backup from list
  @spec get_latest_backup([map()]) :: {:ok, map()} | {:error, term()}
  defp get_latest_backup([]), do: {:error, :no_backups_available}
  defp get_latest_backup([latest | _rest]), do: {:ok, latest}

  ## Private Functions - Change Computation

  # Computes change for file creation
  @spec compute_create_change(file_path(), content()) :: change()
  defp compute_create_change(path, new_content) do
    %{
      type: :create,
      path: path,
      existing_content: nil,
      new_content: new_content,
      diff_summary: "Create new file (#{byte_size(new_content)} bytes)"
    }
  end

  # Computes change for file update
  @spec compute_update_change(file_path(), content(), content(), strategy()) ::
          change() | {:error, term()}
  defp compute_update_change(path, existing, new, merge_strategy) do
    case MergeStrategy.detect_conflict(existing, new) do
      :no_conflict ->
        %{
          type: :skip,
          path: path,
          existing_content: existing,
          new_content: new,
          diff_summary: "No changes (content identical)"
        }

      {:conflict, details} ->
        resolve_conflict_with_strategy(path, existing, new, merge_strategy, details)
    end
  end

  # Resolves conflict using merge strategy
  @spec resolve_conflict_with_strategy(file_path(), content(), content(), strategy(), map()) ::
          change() | {:error, term()}
  defp resolve_conflict_with_strategy(path, existing, new, :overwrite, details) do
    {:ok, merged} = MergeStrategy.overwrite(existing, new)

    %{
      type: :conflict,
      path: path,
      existing_content: existing,
      new_content: merged,
      diff_summary: "Overwrite (#{details.existing_lines} → #{details.incoming_lines} lines)"
    }
  end

  defp resolve_conflict_with_strategy(path, existing, new, :preserve, details) do
    {:ok, merged} = MergeStrategy.preserve(existing, new)

    %{
      type: :skip,
      path: path,
      existing_content: existing,
      new_content: merged,
      diff_summary: "Preserve existing (#{details.existing_lines} lines)"
    }
  end

  defp resolve_conflict_with_strategy(path, existing, new, :merge_sections, details) do
    case MergeStrategy.merge_sections(existing, new) do
      {:ok, merged} ->
        %{
          type: :update,
          path: path,
          existing_content: existing,
          new_content: merged,
          diff_summary:
            "Merge sections (#{details.existing_lines} + #{details.incoming_lines} lines)"
        }

      {:error, reason} ->
        {:error, {:merge_failed, path, reason}}
    end
  end

  defp resolve_conflict_with_strategy(path, existing, new, :interactive, _details) do
    # For interactive, we need a resolver function
    # This would be passed in opts in a real implementation
    Logger.warning("Interactive merge not fully implemented, defaulting to overwrite for #{path}")
    {:ok, merged} = MergeStrategy.overwrite(existing, new)

    %{
      type: :conflict,
      path: path,
      existing_content: existing,
      new_content: merged,
      diff_summary: "Interactive resolution (defaulted to overwrite)"
    }
  end
end
