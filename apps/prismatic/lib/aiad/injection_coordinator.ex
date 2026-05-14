defmodule AIAD.InjectionCoordinator do
  @moduledoc """
  Orchestrates the complete AIAD knowledge transfer pipeline with progress reporting.

  This is the top-level coordinator that integrates all AIAD knowledge transfer phases:
  1. **Validation** - Validate target path and parameters
  2. **Analysis** - Deep project analysis (language, framework, structure)
  3. **Selection** - Choose relevant components (agents, commands, workflows)
  4. **Adaptation** - Remove Prismatic references, adapt to target stack
  5. **Generation** - Generate tailored templates and configurations
  6. **Backup** - Create safety backup before modifications
  7. **Deployment** - Atomic file deployment with merge strategies
  8. **Verification** - Comprehensive health checks
  9. **Reporting** - Generate detailed installation report

  ## Progress Callbacks

  Supports real-time progress reporting with callbacks for UI integration:

      progress_fn = fn stage, progress, metadata ->
        IO.puts("Stage: \#{stage}, Progress: \#{progress}%, Metadata: \#{inspect(metadata)}")
      end

      AIAD.InjectionCoordinator.inject("/path/to/project", progress: progress_fn)

  ## Error Handling

  All errors trigger automatic rollback unless `rollback_on_error: false`:
  - Validation errors → No changes made
  - Analysis errors → No changes made
  - Deployment errors → Automatic rollback to backup
  - Verification errors → Automatic rollback to backup

  ## Examples

      # Basic injection (auto-detect everything)
      {:ok, report} = AIAD.InjectionCoordinator.inject("/path/to/project")

      # Dry run (preview changes)
      {:ok, report} = AIAD.InjectionCoordinator.inject("/path/to/project", dry_run: true)

      # Custom merge strategy
      {:ok, report} = AIAD.InjectionCoordinator.inject("/path/to/project",
        merge_strategy: :preserve
      )

      # Selective components
      {:ok, report} = AIAD.InjectionCoordinator.inject("/path/to/project",
        components: [:agents, :commands]
      )

      # With progress callback
      {:ok, report} = AIAD.InjectionCoordinator.inject("/path/to/project",
        progress: fn stage, pct, meta -> Logger.info("[\#{stage}] \#{pct}%") end
      )
  """

  require Logger

  # AIAD.BackupManager lives in .aiad/lib/, loaded at runtime by
  # Mix.Tasks.Aiad.Import/Status (see ensure_aiad_modules_loaded/0).
  # Suppress compile-time undefined-module warnings.
  @compile {:no_warn_undefined, [AIAD.BackupManager]}

  alias AIAD.{
    AdaptationEngine,
    BackupManager,
    DeploymentEngine,
    IntelligenceSelector,
    ProjectAnalyzer,
    TemplateGenerator,
    VerificationEngine
  }

  @type project_path :: String.t()
  @type progress_callback :: (atom(), non_neg_integer(), map() -> any())

  @type injection_report :: %{
          success: boolean(),
          project_path: project_path(),
          timestamp: DateTime.t(),
          analysis: map(),
          selection: map(),
          deployment: map(),
          verification: map() | nil,
          backup_location: String.t() | nil,
          total_duration_ms: non_neg_integer(),
          error: term() | nil,
          dry_run: boolean()
        }

  # 9 pipeline stages with weights for progress calculation (reserved for future use)
  # @pipeline_stages [
  #   {:validation, 5},
  #   {:analysis, 15},
  #   {:selection, 10},
  #   {:adaptation, 20},
  #   {:generation, 15},
  #   {:backup, 5},
  #   {:deployment, 20},
  #   {:verification, 10}
  # ]

  @doc """
  Main injection function orchestrating the complete AIAD knowledge transfer pipeline.

  ## Options

  - `:dry_run` - Preview only, no file modifications (default: `false`)
  - `:merge_strategy` - Conflict resolution strategy (default: `:merge_sections`)
    - `:overwrite` - Replace existing files completely
    - `:preserve` - Keep existing files, skip new
    - `:merge_sections` - Intelligent section merging (CLAUDE.md)
    - `:interactive` - User-guided resolution (future)
  - `:components` - List of components to inject (default: `[:all]`)
    - `:agents`, `:commands`, `:workflows`, `:protocols`, `:all`
  - `:language` - Override language detection (atom)
  - `:framework` - Override framework detection (atom)
  - `:rollback_on_error` - Auto-rollback on failure (default: `true`)
  - `:progress` - Progress callback function `(stage, pct, meta -> any())`
  - `:backup_reason` - Custom backup reason string

  ## Returns

  - `{:ok, injection_report()}` - Successful injection with detailed report
  - `{:error, {stage, reason}}` - Injection failed at specific stage

  ## Examples

      # Basic injection
      {:ok, report} = inject("/path/to/project")

      # Dry run preview
      {:ok, report} = inject("/path/to/project", dry_run: true)

      # Custom options
      {:ok, report} = inject("/path/to/project",
        merge_strategy: :overwrite,
        components: [:agents, :commands],
        progress: &MyModule.handle_progress/3
      )
  """
  @spec inject(project_path(), keyword()) ::
          {:ok, injection_report()} | {:error, {atom(), term()}}
  def inject(target_path, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    dry_run = Keyword.get(opts, :dry_run, false)
    progress_fn = Keyword.get(opts, :progress, &default_progress/3)

    Logger.info("Starting AIAD injection to #{target_path} (dry_run: #{dry_run})")

    with :ok <- step_validation(target_path, opts, progress_fn),
         {:ok, analysis} <- step_analysis(target_path, opts, progress_fn),
         {:ok, selection} <- step_selection(analysis, opts, progress_fn),
         {:ok, adapted} <- step_adaptation(selection, analysis, opts, progress_fn),
         {:ok, generated} <- step_generation(adapted, analysis, opts, progress_fn),
         {:ok, backup_dir} <- step_backup(target_path, opts, dry_run, progress_fn),
         {:ok, deployment} <-
           step_deployment(target_path, generated, backup_dir, opts, dry_run, progress_fn),
         {:ok, verification} <- step_verification(target_path, opts, dry_run, progress_fn) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      report = %{
        success: true,
        project_path: target_path,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        analysis: analysis,
        selection: selection,
        deployment: deployment,
        verification: verification,
        backup_location: backup_dir,
        total_duration_ms: duration_ms,
        error: nil,
        dry_run: dry_run
      }

      progress_fn.(:complete, 100, %{duration_ms: duration_ms})

      Logger.info(
        "AIAD injection #{if dry_run, do: "preview", else: "completed"} successfully (#{duration_ms}ms)"
      )

      {:ok, report}
    else
      {:error, {stage, reason}} = error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error(
          "AIAD injection failed at stage #{stage}: #{inspect(reason)} (#{duration_ms}ms)"
        )

        # Attempt rollback if needed for late-stage failures
        rollback_on_error = Keyword.get(opts, :rollback_on_error, true)

        if rollback_on_error and not dry_run do
          case stage do
            :deployment -> handle_rollback(target_path, stage)
            :verification -> handle_rollback(target_path, stage)
            # Early stages don't need rollback
            _ -> :ok
          end
        end

        error
    end
  end

  ## Pipeline Steps

  # Step 1: Validation (5%)
  defp step_validation(target_path, _opts, progress_fn) do
    progress_fn.(:validation, 0, %{stage: "Validating target path"})

    result =
      cond do
        not File.exists?(target_path) ->
          {:error, {:validation, "Path does not exist: #{target_path}"}}

        not File.dir?(target_path) ->
          {:error, {:validation, "Path is not a directory: #{target_path}"}}

        true ->
          :ok
      end

    progress_fn.(:validation, 100, %{})
    result
  end

  # Step 2: Analysis (15%)
  defp step_analysis(target_path, opts, progress_fn) do
    progress_fn.(:analysis, 0, %{stage: "Analyzing project structure"})

    analyzer_opts = [
      language: Map.get(opts, :language),
      framework: Map.get(opts, :framework)
    ]

    case ProjectAnalyzer.analyze(target_path, analyzer_opts) do
      {:ok, analysis} ->
        progress_fn.(:analysis, 100, %{
          language: analysis.language,
          framework: analysis.framework,
          project_type: analysis.project_type
        })

        {:ok, analysis}

      {:error, reason} ->
        {:error, {:analysis, reason}}
    end
  end

  # Step 3: Selection (10%)
  defp step_selection(analysis, opts, progress_fn) do
    progress_fn.(:selection, 0, %{stage: "Selecting relevant components"})

    selector_opts = [
      components: Map.get(opts, :components),
      threshold: Map.get(opts, :threshold),
      max_agents: Map.get(opts, :max_agents)
    ]

    case IntelligenceSelector.select_components(analysis, selector_opts) do
      {:ok, selection} ->
        progress_fn.(:selection, 100, %{
          agents: length(selection.agents),
          commands: length(selection.commands),
          workflows: length(selection.workflows)
        })

        {:ok, selection}

      {:error, reason} ->
        {:error, {:selection, reason}}
    end
  end

  # Step 4: Adaptation (20%)
  defp step_adaptation(selection, analysis, _opts, progress_fn) do
    progress_fn.(:adaptation, 0, %{stage: "Adapting components for target stack"})

    {:ok, adapted} = AdaptationEngine.adapt_components(selection, analysis)

    progress_fn.(:adaptation, 100, %{
      references_removed: adapted.total_references_removed,
      quality_score: adapted.average_quality_score
    })

    {:ok, adapted}
  end

  # Step 5: Generation (15%)
  defp step_generation(adapted, analysis, _opts, progress_fn) do
    progress_fn.(:generation, 0, %{stage: "Generating templates and configurations"})

    case TemplateGenerator.generate_all_files(analysis, adapted) do
      {:ok, generated} ->
        progress_fn.(:generation, 100, %{
          files_generated: map_size(generated.files)
        })

        {:ok, generated}

      {:error, reason} ->
        {:error, {:generation, reason}}
    end
  end

  # Step 6: Backup (5%)
  defp step_backup(_target_path, _opts, true = _dry_run, progress_fn) do
    progress_fn.(:backup, 100, %{skipped: "dry-run mode"})
    {:ok, nil}
  end

  defp step_backup(target_path, opts, false = _dry_run, progress_fn) do
    progress_fn.(:backup, 0, %{stage: "Creating safety backup"})

    reason = Keyword.get(opts, :backup_reason, "pre-aiad-injection")

    # Note: BackupManager stub currently always returns {:ok, _}
    # Error handling will be needed when full implementation is added
    {:ok, backup_dir} = BackupManager.create_backup(target_path, reason)
    progress_fn.(:backup, 100, %{backup_dir: backup_dir})
    {:ok, backup_dir}
  end

  # Step 7: Deployment (20%)
  defp step_deployment(target_path, generated, _backup_dir, opts, dry_run, progress_fn) do
    progress_fn.(:deployment, 0, %{stage: "Deploying files"})

    deployment_opts = [
      merge_strategy: Keyword.get(opts, :merge_strategy, :merge_sections),
      dry_run: dry_run,
      # We handle rollback at coordinator level
      rollback_on_error: false
    ]

    case DeploymentEngine.deploy(target_path, generated.files, deployment_opts) do
      {:ok, deployment_report} ->
        progress_fn.(:deployment, 100, %{
          files_created: length(deployment_report.files_created),
          files_updated: length(deployment_report.files_updated),
          conflicts_resolved: deployment_report.conflicts_resolved
        })

        {:ok, deployment_report}

      {:error, reason} ->
        {:error, {:deployment, reason}}
    end
  end

  # Step 8: Verification (10%)
  defp step_verification(_target_path, _opts, true = _dry_run, progress_fn) do
    progress_fn.(:verification, 100, %{skipped: "dry-run mode"})
    {:ok, nil}
  end

  defp step_verification(target_path, _opts, false = _dry_run, progress_fn) do
    progress_fn.(:verification, 0, %{stage: "Verifying installation"})

    {:ok, verification_report} = VerificationEngine.verify_installation(target_path)

    progress_fn.(:verification, 100, %{
      health_score: verification_report.health_score,
      all_checks_passed: verification_report.all_checks_passed
    })

    if verification_report.all_checks_passed do
      {:ok, verification_report}
    else
      {:error, {:verification, {:checks_failed, verification_report.failures}}}
    end
  end

  ## Private Helpers

  # Default progress callback (logs to Logger)
  @spec default_progress(atom(), non_neg_integer(), map()) :: :ok
  defp default_progress(stage, percentage, metadata) do
    Logger.info(
      "[AIAD] #{stage}: #{percentage}% #{if map_size(metadata) > 0, do: inspect(metadata), else: ""}"
    )

    :ok
  end

  # Handle rollback after deployment/verification failure
  @spec handle_rollback(project_path(), atom()) :: :ok | {:error, term()}
  defp handle_rollback(target_path, stage) do
    Logger.warning("Attempting automatic rollback after #{stage} failure...")

    with {:ok, backups} <- BackupManager.list_backups(target_path),
         {:ok, latest} <- get_latest_backup(backups),
         {:ok, count} <- BackupManager.restore_backup(latest.backup_dir) do
      Logger.info("Rollback successful: restored #{count} files from #{latest.backup_dir}")
      :ok
    else
      {:error, reason} ->
        Logger.error("Rollback failed: #{inspect(reason)}")
        {:error, {:rollback_failed, reason}}
    end
  end

  # Get latest backup from list
  @spec get_latest_backup([map()]) :: {:ok, map()} | {:error, term()}
  defp get_latest_backup([]), do: {:error, :no_backups_available}
  defp get_latest_backup([latest | _rest]), do: {:ok, latest}

  @doc """
  Generates a human-readable summary report from injection result.

  ## Parameters

  - `injection_report` - Report from `inject/2`

  ## Returns

  - Formatted string with deployment summary

  ## Examples

      {:ok, report} = inject("/path/to/project")
      summary = format_report(report)
      IO.puts(summary)
  """
  @spec format_report(injection_report()) :: String.t()
  def format_report(report) do
    """
    ============================================================
    AIAD KNOWLEDGE TRANSFER #{if report.dry_run, do: "PREVIEW", else: "REPORT"}
    ============================================================

    Project: #{report.project_path}
    Status: #{if report.success, do: "✅ SUCCESS", else: "❌ FAILED"}
    Timestamp: #{report.timestamp}
    Duration: #{report.total_duration_ms}ms
    #{if report.dry_run, do: "Mode: DRY RUN (preview only)", else: ""}

    📊 Project Analysis:
      Language: #{report.analysis.language} (#{trunc(report.analysis.language_confidence * 100)}% confidence)
      Framework: #{report.analysis.framework} (#{trunc(report.analysis.framework_confidence * 100)}% confidence)
      Project Type: #{report.analysis.project_type}
      Existing AIAD: #{if report.analysis.existing_aiad.present, do: "Yes (v#{report.analysis.existing_aiad.version})", else: "No"}

    📦 Components Selected:
      Agents: #{length(report.selection.agents)}
      Commands: #{length(report.selection.commands)}
      Workflows: #{length(report.selection.workflows)}
      Protocols: #{length(report.selection.protocols)}

    🚀 Deployment:
      Files Created: #{length(report.deployment.files_created)}
      Files Updated: #{length(report.deployment.files_updated)}
      Files Skipped: #{length(report.deployment.files_skipped)}
      Conflicts Resolved: #{report.deployment.conflicts_resolved}
      #{if report.deployment.backup_dir, do: "Backup: #{report.deployment.backup_dir}", else: ""}

    #{if report.verification do
      """
      ✅ Verification:
        Health Score: #{report.verification.health_score}/100
        Checks Passed: #{length(Enum.filter(report.verification.checks, &(&1.result == :pass)))}/#{length(report.verification.checks)}
        #{if report.verification.all_checks_passed do
        "All checks passed!"
      else
        "Failures: #{Enum.map(report.verification.failures, & &1.name) |> Enum.join(", ")}"
      end}
      """
    else
      ""
    end}

    #{if report.error do
      "❌ Error: #{inspect(report.error)}"
    else
      "🎉 AIAD knowledge transfer #{if report.dry_run, do: "preview", else: "completed"} successfully!"
    end}

    #{unless report.dry_run do
      """
      Next Steps:
        1. Review CLAUDE.md for project-specific customization
        2. Run AIAD indexer: ./.aiad/bin/aiad index
        3. Enable git hooks: chmod +x .githooks/pre-commit && git config core.hooksPath .githooks
        4. Start using Claude Code with /code, /fix, /test commands
      """
    else
      """
      To apply these changes:
        Run without --dry-run flag
      """
    end}
    ============================================================
    """
  end
end
