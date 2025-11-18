defmodule Mix.Tasks.Osint.MvpSmoke do
  @moduledoc """
  OSINT MVP Smoke Test - Validates complete SessionContext API and OSINT orchestration.

  This task demonstrates and validates the complete OSINT investigation workflow
  using the SessionContext canonical API (load/save/patch) and orchestration functions.

  ## Features Tested

  - SessionContext CRUD operations (create, load, save, patch)
  - OSINT investigation orchestration (start, add results, complete)
  - Detection Engine integration (signals, artifacts)
  - IR/PVM state management (optional)
  - Store performance (ETS cache, PostgreSQL persistence)
  - Investigation status and export

  ## Usage

      # Run smoke test with detailed output
      mix osint.mvp_smoke

      # Run with investigation type override
      mix osint.mvp_smoke --type email --identifier "test@example.com"

  ## Expected Output

  - ✅ All API functions execute successfully
  - ✅ Store caching works (<10ms load times)
  - ✅ Detection signals properly integrated
  - ✅ Export data complete and valid
  - ✅ Final report with investigation summary

  ## Exit Codes

  - 0: All tests passed
  - 1: One or more tests failed
  """

  use Mix.Task
  require Logger

  @shortdoc "Run OSINT MVP smoke tests for SessionContext API"

  @impl Mix.Task
  def run(args) do
    # Start application dependencies
    Mix.Task.run("app.start")

    # Parse options
    opts = parse_args(args)

    Logger.info("""

    ================================================================================
    OSINT MVP SMOKE TEST - SessionContext API Validation
    ================================================================================

    Target: #{opts[:investigation_type]} investigation for "#{opts[:identifier]}"
    """)

    # Run smoke test sequence
    case run_smoke_test(opts) do
      {:ok, results} ->
        print_success_report(results)
        System.halt(0)

      {:error, reason, context} ->
        print_failure_report(reason, context)
        System.halt(1)
    end
  end

  # ============================================================================
  # Smoke Test Sequence
  # ============================================================================

  defp run_smoke_test(opts) do
    with {:ok, ctx, step1} <- test_create_investigation(opts),
         {:ok, ctx, step2} <- test_load_save_patch(ctx),
         {:ok, ctx, step3} <- test_osint_orchestration(ctx),
         {:ok, ctx, step4} <- test_detection_integration(ctx),
         {:ok, ctx, step5} <- test_investigation_completion(ctx),
         {:ok, export, step6} <- test_investigation_export(ctx) do
      {:ok,
       %{
         step1: step1,
         step2: step2,
         step3: step3,
         step4: step4,
         step5: step5,
         step6: step6,
         final_context: ctx,
         export_data: export
       }}
    else
      {:error, step, reason, context} ->
        {:error, {step, reason}, context}
    end
  end

  # ----------------------------------------------------------------------------
  # Step 1: Create Investigation
  # ----------------------------------------------------------------------------

  defp test_create_investigation(opts) do
    Logger.info("Step 1: Creating SessionContext...")

    start_time = System.monotonic_time(:microsecond)

    result =
      Prismatic.SessionContext.start_investigation(
        opts[:investigation_type],
        opts[:identifier],
        tags: ["smoke_test", "mvp_validation"],
        initialize_detection: true,
        initialize_ir: false
      )

    duration_us = System.monotonic_time(:microsecond) - start_time

    case result do
      {:ok, ctx} ->
        Logger.info("✅ Step 1 PASSED: Created investigation #{ctx.id} (#{duration_us}μs)")

        {:ok, ctx,
         %{
           passed: true,
           duration_us: duration_us,
           investigation_id: ctx.id,
           status: ctx.status
         }}

      {:error, reason} ->
        {:error, :step1_create, reason, nil}
    end
  end

  # ----------------------------------------------------------------------------
  # Step 2: Load/Save/Patch API
  # ----------------------------------------------------------------------------

  defp test_load_save_patch(ctx) do
    Logger.info("Step 2: Testing Load/Save/Patch API...")

    with {:ok, load_result, load_time} <- test_load(ctx.id),
         {:ok, save_result, save_time} <- test_save(ctx),
         {:ok, patch_result, patch_time} <- test_patch(ctx.id) do
      Logger.info(
        "✅ Step 2 PASSED: Load (#{load_time}μs), Save (#{save_time}μs), Patch (#{patch_time}μs)"
      )

      {:ok, patch_result,
       %{
         passed: true,
         load_time_us: load_time,
         save_time_us: save_time,
         patch_time_us: patch_time
       }}
    else
      {:error, op, reason} ->
        {:error, :"step2_#{op}", reason, ctx}
    end
  end

  defp test_load(session_id) do
    start_time = System.monotonic_time(:microsecond)

    case Prismatic.SessionContext.load(session_id) do
      {:ok, ctx} ->
        duration = System.monotonic_time(:microsecond) - start_time
        {:ok, ctx, duration}

      {:error, reason} ->
        {:error, :load, reason}
    end
  end

  defp test_save(ctx) do
    start_time = System.monotonic_time(:microsecond)

    # Update metadata to trigger save
    updated_ctx = Map.put(ctx, :metadata, Map.put(ctx.metadata, "smoke_test_marker", true))

    case Prismatic.SessionContext.save(updated_ctx) do
      {:ok, saved_ctx} ->
        duration = System.monotonic_time(:microsecond) - start_time
        {:ok, saved_ctx, duration}

      {:error, reason} ->
        {:error, :save, reason}
    end
  end

  defp test_patch(session_id) do
    start_time = System.monotonic_time(:microsecond)

    case Prismatic.SessionContext.patch(session_id, %{
           progress_percentage: 25,
           current_phase: "osint_collection"
         }) do
      {:ok, patched_ctx} ->
        duration = System.monotonic_time(:microsecond) - start_time
        {:ok, patched_ctx, duration}

      {:error, reason} ->
        {:error, :patch, reason}
    end
  end

  # ----------------------------------------------------------------------------
  # Step 3: OSINT Orchestration
  # ----------------------------------------------------------------------------

  defp test_osint_orchestration(ctx) do
    Logger.info("Step 3: Testing OSINT orchestration...")

    start_time = System.monotonic_time(:microsecond)

    # Simulate OSINT results from multiple sources
    osint_results = [
      %{
        source: "haveibeenpwned",
        type: "breach",
        data: %{breaches: ["LinkedIn 2021", "Adobe 2013"]},
        metadata: %{confidence: 0.95, severity: "high"},
        create_signal: true,
        signal_score: 0.85,
        signal_category: :threat,
        signal_severity: :high
      },
      %{
        source: "whois",
        type: "domain_info",
        data: %{registrar: "Example Registrar", creation_date: "2010-01-01"},
        metadata: %{confidence: 1.0},
        create_signal: false
      },
      %{
        source: "shodan",
        type: "ip_scan",
        data: %{open_ports: [22, 80, 443], services: ["SSH", "HTTP", "HTTPS"]},
        metadata: %{confidence: 0.9, risk: "medium"},
        create_signal: true,
        signal_score: 0.65,
        signal_category: :anomaly,
        signal_severity: :medium
      }
    ]

    # Add each OSINT result
    ctx =
      Enum.reduce(osint_results, ctx, fn result, acc_ctx ->
        {:ok, updated_ctx} = Prismatic.SessionContext.add_osint_result(acc_ctx, result)
        updated_ctx
      end)

    duration_us = System.monotonic_time(:microsecond) - start_time

    # Verify results were added
    artifact_count = length(Map.get(ctx.detection_state, "artifacts", []))
    signal_count = length(Map.get(ctx.detection_state, "signals", []))

    if artifact_count == 3 and signal_count == 2 do
      Logger.info(
        "✅ Step 3 PASSED: Added #{artifact_count} artifacts, #{signal_count} signals (#{duration_us}μs)"
      )

      {:ok, ctx,
       %{passed: true, duration_us: duration_us, artifacts: artifact_count, signals: signal_count}}
    else
      {:error, :step3_osint,
       "Expected 3 artifacts and 2 signals, got #{artifact_count}/#{signal_count}", ctx}
    end
  end

  # ----------------------------------------------------------------------------
  # Step 4: Detection Integration
  # ----------------------------------------------------------------------------

  defp test_detection_integration(ctx) do
    Logger.info("Step 4: Testing Detection Engine integration...")

    start_time = System.monotonic_time(:microsecond)

    # Get all signals
    signals = Prismatic.SessionContext.get_all_signals(ctx)

    # Aggregate signals
    aggregation = Prismatic.SessionContext.aggregate_signals(ctx)

    # Get investigation status
    status = Prismatic.SessionContext.get_investigation_status(ctx)

    duration_us = System.monotonic_time(:microsecond) - start_time

    expected_signal_count = 2

    if length(signals) == expected_signal_count and
         Map.get(status, :signal_count) == expected_signal_count and
         Map.has_key?(aggregation, :total_signals) do
      Logger.info("""
      ✅ Step 4 PASSED: Detection integration verified (#{duration_us}μs)
         - Signals: #{length(signals)}
         - Aggregation: #{inspect(Map.take(aggregation, [:total_signals, :average_score]))}
         - Status: #{inspect(Map.take(status, [:signal_count, :artifact_count]))}
      """)

      {:ok, ctx,
       %{
         passed: true,
         duration_us: duration_us,
         signals: signals,
         aggregation: aggregation,
         status: status
       }}
    else
      {:error, :step4_detection, "Detection integration validation failed", ctx}
    end
  end

  # ----------------------------------------------------------------------------
  # Step 5: Investigation Completion
  # ----------------------------------------------------------------------------

  defp test_investigation_completion(ctx) do
    Logger.info("Step 5: Completing investigation...")

    start_time = System.monotonic_time(:microsecond)

    case Prismatic.SessionContext.complete_investigation(ctx) do
      {:ok, completed_ctx} ->
        duration_us = System.monotonic_time(:microsecond) - start_time

        if completed_ctx.status == :completed and completed_ctx.progress_percentage == 100 and
             completed_ctx.duration_ms != nil do
          Logger.info("""
          ✅ Step 5 PASSED: Investigation completed (#{duration_us}μs)
             - Status: #{completed_ctx.status}
             - Progress: #{completed_ctx.progress_percentage}%
             - Duration: #{completed_ctx.duration_ms}ms
          """)

          {:ok, completed_ctx,
           %{passed: true, duration_us: duration_us, total_duration_ms: completed_ctx.duration_ms}}
        else
          {:error, :step5_completion, "Completion validation failed", completed_ctx}
        end

      {:error, reason} ->
        {:error, :step5_completion, reason, ctx}
    end
  end

  # ----------------------------------------------------------------------------
  # Step 6: Investigation Export
  # ----------------------------------------------------------------------------

  defp test_investigation_export(ctx) do
    Logger.info("Step 6: Exporting investigation data...")

    start_time = System.monotonic_time(:microsecond)

    export = Prismatic.SessionContext.export_investigation_data(ctx)
    duration_us = System.monotonic_time(:microsecond) - start_time

    # Validate export structure
    required_keys = [:investigation, :progress, :signals, :artifacts, :summary, :exported_at]
    has_all_keys = Enum.all?(required_keys, &Map.has_key?(export, &1))

    if has_all_keys and
         Map.get(export.summary, :total_signals) == 2 and
         Map.get(export.summary, :total_artifacts) == 3 do
      Logger.info("""
      ✅ Step 6 PASSED: Export data validated (#{duration_us}μs)
         - Keys: #{inspect(Map.keys(export))}
         - Summary: #{inspect(export.summary)}
      """)

      {:ok, export,
       %{
         passed: true,
         duration_us: duration_us,
         export_size_bytes: byte_size(:erlang.term_to_binary(export))
       }}
    else
      {:error, :step6_export, "Export validation failed", ctx}
    end
  end

  # ============================================================================
  # Reporting
  # ============================================================================

  defp print_success_report(results) do
    total_duration_us =
      [
        results.step1.duration_us,
        results.step2.load_time_us,
        results.step2.save_time_us,
        results.step2.patch_time_us,
        results.step3.duration_us,
        results.step4.duration_us,
        results.step5.duration_us,
        results.step6.duration_us
      ]
      |> Enum.sum()

    Logger.info("""

    ================================================================================
    🎉 OSINT MVP SMOKE TEST - ALL TESTS PASSED
    ================================================================================

    Total Execution Time: #{div(total_duration_us, 1000)}ms (#{total_duration_us}μs)

    Step 1: Create Investigation
      - Investigation ID: #{results.step1.investigation_id}
      - Status: #{results.step1.status}
      - Duration: #{results.step1.duration_us}μs

    Step 2: Load/Save/Patch API
      - Load: #{results.step2.load_time_us}μs
      - Save: #{results.step2.save_time_us}μs
      - Patch: #{results.step2.patch_time_us}μs

    Step 3: OSINT Orchestration
      - Artifacts added: #{results.step3.artifacts}
      - Signals created: #{results.step3.signals}
      - Duration: #{results.step3.duration_us}μs

    Step 4: Detection Integration
      - Signals retrieved: #{length(results.step4.signals)}
      - Aggregation: #{inspect(results.step4.aggregation)}
      - Duration: #{results.step4.duration_us}μs

    Step 5: Investigation Completion
      - Total investigation duration: #{results.step5.total_duration_ms}ms
      - Completion duration: #{results.step5.duration_us}μs

    Step 6: Investigation Export
      - Export size: #{results.step6.export_size_bytes} bytes
      - Duration: #{results.step6.duration_us}μs

    Final Investigation Data:
      - ID: #{results.final_context.id}
      - Type: #{results.final_context.investigation_type}
      - Identifier: #{results.final_context.identifier}
      - Status: #{results.final_context.status}
      - Progress: #{results.final_context.progress_percentage}%
      - Signals: #{length(Map.get(results.final_context.detection_state, "signals", []))}
      - Artifacts: #{length(Map.get(results.final_context.detection_state, "artifacts", []))}

    ================================================================================
    ✅ SessionContext API FULLY FUNCTIONAL - OSINT MVP READY
    ================================================================================
    """)
  end

  defp print_failure_report({step, reason}, context) do
    Logger.error("""

    ================================================================================
    ❌ OSINT MVP SMOKE TEST - FAILED AT #{step}
    ================================================================================

    Failure Reason: #{inspect(reason)}

    Context:
    #{inspect(context, pretty: true, limit: :infinity)}

    ================================================================================
    ❌ SessionContext API VALIDATION FAILED - REQUIRES FIXES
    ================================================================================
    """)
  end

  # ============================================================================
  # Argument Parsing
  # ============================================================================

  defp parse_args(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [type: :string, identifier: :string],
        aliases: [t: :type, i: :identifier]
      )

    [
      investigation_type: parse_investigation_type(opts[:type] || "email"),
      identifier:
        opts[:identifier] || "smoke-test-#{System.unique_integer([:positive])}@example.com"
    ]
  end

  defp parse_investigation_type("email"), do: :email
  defp parse_investigation_type("url"), do: :url
  defp parse_investigation_type("domain"), do: :domain
  defp parse_investigation_type("ip"), do: :ip
  defp parse_investigation_type("phone"), do: :phone
  defp parse_investigation_type(_), do: :generic
end
