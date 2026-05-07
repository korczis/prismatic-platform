# Mix.Tasks.Trinity.Delta - Trinity Bridge Delta Validation
#
# ARCHER SUPREME PERFORMANCE OPTIMIZATION: Incremental validation for 80%+ speedup
# Classification: COSMIC SUPREME AUTHORITY
# Doctrine: NO MERCY, NO DOUBTS

defmodule Mix.Tasks.Trinity.Delta do
  @shortdoc "Run Trinity Bridge delta validation (incremental)"

  @moduledoc """
  Trinity Bridge Delta Validation - Incremental Entity Validation

  Provides efficient delta validation by tracking entity changes and only
  revalidating entities that have been modified since the last validation run.

  ## Performance

  - **Full validation**: ~12 seconds for 627 entities
  - **Delta validation**: <500ms for typical changes (5-20 entities)
  - **Expected improvement**: 80% reduction in validation time

  ## Usage

      # Run delta validation (default - validates only changed entities)
      mix trinity.delta

      # Force full validation
      mix trinity.delta --full

      # Show cache status
      mix trinity.delta --status

      # Invalidate cache (forces next run to be full)
      mix trinity.delta --invalidate

      # Verbose output with detailed logging
      mix trinity.delta --verbose

      # Output as JSON
      mix trinity.delta --json

  ## How It Works

  1. **Cache Loading**: Loads checksums of previously validated entities
  2. **Change Detection**: Compares current file checksums against cached values
  3. **Selective Validation**: Only validates entities that have changed
  4. **Cache Update**: Updates cache with new checksums and validation results
  5. **Metrics Reporting**: Reports delta vs full validation statistics

  ## Cache Location

  The validation cache is stored at `.aiad/trinity-bridge-cache.json` and contains:
  - Entity file checksums (SHA-256)
  - Last validation timestamps
  - Validation status per entity
  - Statistics for delta vs full validations

  ## Examples

      # Normal development workflow
      $ mix trinity.delta
      Delta Validation Complete
      - Changed entities: 3
      - Validated: 3
      - Duration: 145ms
      - Performance improvement: 98.8%

      # After major changes, force full validation
      $ mix trinity.delta --full
      Full Validation Complete
      - Total entities: 627
      - Duration: 11,542ms
      - Cache updated

      # Check cache status before validation
      $ mix trinity.delta --status
      Trinity Bridge Cache Status
      - Version: 1.0.0
      - Entities: 627
      - Last full: 2025-12-28T03:00:00Z
      - Last delta: 2025-12-28T04:15:00Z
      - Cache stale: false

  ## Exit Codes

  - 0: Validation successful (no violations)
  - 1: Validation completed with violations
  - 2: Validation failed (system error)
  """

  use Mix.Task

  alias Prismatic.CLI.UI
  alias Prismatic.TrinityBridge.{DeltaValidator, ValidationCache}

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          full: :boolean,
          status: :boolean,
          invalidate: :boolean,
          verbose: :boolean,
          json: :boolean,
          help: :boolean
        ],
        aliases: [
          f: :full,
          s: :status,
          i: :invalidate,
          v: :verbose,
          j: :json,
          h: :help
        ]
      )

    # Start required applications
    Application.ensure_all_started(:logger)
    Application.ensure_all_started(:jason)

    cond do
      Keyword.get(opts, :help) ->
        Mix.shell().info(@moduledoc)

      Keyword.get(opts, :status) ->
        show_status(opts)

      Keyword.get(opts, :invalidate) ->
        invalidate_cache(opts)

      true ->
        run_validation(opts)
    end
  end

  # ============================================================================
  # STATUS COMMAND
  # ============================================================================

  defp show_status(opts) do
    json_output = Keyword.get(opts, :json, false)

    status = DeltaValidator.cache_status()

    if json_output do
      Mix.shell().info(Jason.encode!(status, pretty: true))
    else
      UI.header("TRINITY BRIDGE CACHE STATUS", :trinity)
      Mix.shell().info("")

      UI.panel("Cache Information", [
        {"Version", status.version},
        {"Entities Cached", "#{status.entities}"},
        {"Cache Stale", "#{status.stale}"}
      ])

      UI.panel("Validation History", [
        {"Last Full Validation", format_timestamp(status.last_full_validation)},
        {"Last Delta Validation", format_timestamp(status.last_delta_validation)}
      ])

      if is_map(status.statistics) do
        stats = status.statistics

        UI.panel("Statistics", [
          {"Total Entities", "#{Map.get(stats, :total_entities, 0)}"},
          {"Delta Validations", "#{Map.get(stats, :delta_validations, 0)}"},
          {"Full Validations", "#{Map.get(stats, :full_validations, 0)}"},
          {"Avg Delta Time", "#{Map.get(stats, :average_delta_time_ms, 0)}ms"},
          {"Avg Full Time", "#{Map.get(stats, :average_full_time_ms, 0)}ms"}
        ])
      end

      Mix.shell().info("")

      if status.stale do
        UI.warning("Cache is stale. Next validation will be a full validation.")
      else
        UI.success("Cache is valid. Delta validation available.")
      end

      Mix.shell().info("")
    end
  end

  # ============================================================================
  # INVALIDATE COMMAND
  # ============================================================================

  defp invalidate_cache(opts) do
    json_output = Keyword.get(opts, :json, false)

    case ValidationCache.invalidate() do
      :ok ->
        if json_output do
          Mix.shell().info(
            Jason.encode!(%{status: "invalidated", message: "Cache cleared successfully"})
          )
        else
          UI.header("TRINITY BRIDGE CACHE", :trinity)
          Mix.shell().info("")
          UI.success("Cache invalidated successfully.")
          Mix.shell().info("")
          Mix.shell().info("  Next validation will perform a full revalidation of all entities.")
          Mix.shell().info("")
        end
    end
  end

  # ============================================================================
  # VALIDATION COMMAND
  # ============================================================================

  defp run_validation(opts) do
    force_full = Keyword.get(opts, :full, false)
    verbose = Keyword.get(opts, :verbose, false)
    json_output = Keyword.get(opts, :json, false)

    unless json_output do
      UI.header("TRINITY BRIDGE DELTA VALIDATION", :trinity)
      Mix.shell().info("")

      if force_full do
        Mix.shell().info("  Mode: FULL (forced)")
      else
        Mix.shell().info("  Mode: DELTA (incremental)")
      end

      Mix.shell().info("")
    end

    # Run validation
    result =
      DeltaValidator.validate_delta(
        force_full: force_full,
        verbose: verbose,
        save_cache: true
      )

    # validate_delta always returns {:ok, result} - extract it
    {:ok, validation_result} = result
    display_result(validation_result, opts)
    determine_exit_code(validation_result)
  end

  defp display_result(result, opts) do
    json_output = Keyword.get(opts, :json, false)

    if json_output do
      # Convert atoms to strings for JSON serialization
      json_result = %{
        status: to_string(result.status),
        validation_type: to_string(result.validation_type),
        entities_validated: result.entities_validated,
        entities_changed: result.entities_changed,
        entities_total: result.entities_total,
        violations_count: length(result.violations),
        violations: Enum.map(result.violations, &stringify_violation/1),
        duration_ms: result.duration_ms,
        performance_improvement: result.performance_improvement
      }

      Mix.shell().info(Jason.encode!(json_result, pretty: true))
    else
      display_text_result(result)
    end
  end

  defp display_text_result(result) do
    validation_type_label =
      case result.validation_type do
        :delta -> "DELTA (incremental)"
        :full -> "FULL (complete)"
        :targeted -> "TARGETED (specific entities)"
      end

    UI.panel("Validation Summary", [
      {"Type", validation_type_label},
      {"Status", format_status(result.status)},
      {"Duration", "#{result.duration_ms}ms"}
    ])

    UI.panel("Entity Statistics", [
      {"Total Entities", "#{result.entities_total}"},
      {"Changed Entities", "#{result.entities_changed}"},
      {"Validated Entities", "#{result.entities_validated}"}
    ])

    if result.validation_type == :delta and result.performance_improvement > 0 do
      UI.panel("Performance", [
        {"Improvement", "#{result.performance_improvement}%"},
        {"Time Saved", "~#{calculate_time_saved(result)}ms"}
      ])
    end

    # Display violations if any
    if not Enum.empty?(result.violations) do
      UI.section_header("VIOLATIONS")

      result.violations
      |> Enum.group_by(& &1.severity)
      |> Enum.sort_by(fn {severity, _} -> severity_order(severity) end)
      |> Enum.each(fn {severity, violations} ->
        Mix.shell().info("")

        Mix.shell().info(
          "  #{severity_icon(severity)} #{String.upcase(to_string(severity))} (#{length(violations)})"
        )

        Enum.each(violations, fn v ->
          Mix.shell().info("    - #{v.entity_id}: #{v.reason}")
        end)
      end)
    end

    Mix.shell().info("")

    case result.status do
      :success ->
        UI.success("Validation passed! All entities compliant.")

      :failure ->
        UI.warning("#{length(result.violations)} violation(s) detected.")

      :partial ->
        UI.warning("Validation partially complete with some issues.")
    end

    Mix.shell().info("")
  end

  defp stringify_violation(v) do
    %{
      entity_id: v.entity_id,
      verification_type: to_string(v.verification_type),
      reason: v.reason,
      severity: to_string(v.severity)
    }
  end

  defp format_status(:success), do: "SUCCESS"
  defp format_status(:failure), do: "FAILURE"
  defp format_status(:partial), do: "PARTIAL"
  defp format_status(other), do: String.upcase(to_string(other))

  defp format_timestamp(nil), do: "Never"
  defp format_timestamp(ts), do: ts

  defp severity_order(:critical), do: 0
  defp severity_order(:high), do: 1
  defp severity_order(:medium), do: 2
  defp severity_order(:basic), do: 3
  defp severity_order(_), do: 4

  defp severity_icon(:critical), do: "!!!"
  defp severity_icon(:high), do: "!!"
  defp severity_icon(:medium), do: "!"
  defp severity_icon(:basic), do: "."
  defp severity_icon(_), do: "?"

  defp calculate_time_saved(result) do
    # Estimate based on average full time and improvement percentage
    if result.performance_improvement > 0 do
      estimated_full_time = result.duration_ms / (1 - result.performance_improvement / 100)
      round(estimated_full_time - result.duration_ms)
    else
      0
    end
  end

  defp determine_exit_code(result) do
    case result.status do
      :success -> System.halt(0)
      :failure -> System.halt(1)
      :partial -> System.halt(1)
    end
  end
end
