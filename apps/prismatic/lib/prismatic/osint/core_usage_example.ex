# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Usage-example module — stdout output to CLI is intentional.
defmodule Prismatic.OSINT.CoreUsageExample do
  @moduledoc """
  Usage examples for the OSINT Core orchestrator.

  Demonstrates how to use the canonical E2E OSINT investigation workflow
  for various investigation types and configurations.
  """

  alias Prismatic.OSINT.Core
  alias Prismatic.SessionContext

  @doc """
  Example 1: Basic email investigation with detection.

  Simple email investigation with breach detection and reputation analysis.
  Completes in ~3-5 seconds.

  ## Returns

  - `{:ok, session_context}` - Completed investigation
  """
  def basic_email_investigation do
    Core.run_investigation(:email, "suspect@example.com",
      tags: ["phishing-investigation"],
      enable_detection: true,
      enable_ir_reasoning: false
    )
  end

  @doc """
  Example 2: Comprehensive domain investigation with full analysis.

  Complete domain investigation including OSINT collection, detection,
  and IR/PVM reasoning for advanced threat analysis.
  Completes in ~8-12 seconds.

  ## Returns

  - `{:ok, session_context}` - Completed investigation
  """
  def comprehensive_domain_investigation do
    Core.run_investigation(:domain, "suspicious-site.com",
      tags: ["malware-analysis", "threat-intel"],
      metadata: %{
        analyst: "john.doe",
        priority: "high",
        ticket_id: "SEC-12345"
      },
      enable_detection: true,
      enable_ir_reasoning: true,
      operation_profile: :comprehensive
    )
  end

  @doc """
  Example 3: Fast stealth investigation.

  Minimal-footprint investigation using stealth profile for sensitive targets.
  Completes in ~2-3 seconds.

  ## Returns

  - `{:ok, session_context}` - Completed investigation
  """
  def stealth_investigation do
    Core.run_investigation(:email, "high-value-target@example.com",
      tags: ["stealth", "high-value"],
      operation_profile: :stealth,
      enable_detection: true,
      enable_ir_reasoning: false
    )
  end

  @doc """
  Example 4: Investigation with real-time status monitoring.

  Demonstrates how to monitor investigation progress in real-time
  using status query API.

  ## Returns

  - `{:ok, final_status}` - Final investigation status
  """
  def monitored_investigation do
    # Start investigation asynchronously
    task =
      Task.async(fn ->
        Core.run_investigation(:email, "monitored@example.com",
          tags: ["monitoring-demo"],
          enable_detection: true
        )
      end)

    # Monitor progress every 500ms
    monitor_progress(task)
  end

  @doc """
  Example 5: Investigation with result export.

  Complete workflow including investigation execution and results export
  for reporting purposes.

  ## Returns

  - `{:ok, export_data}` - Exported investigation data
  """
  def investigation_with_export do
    # Execute investigation
    {:ok, ctx} =
      Core.run_investigation(:domain, "export-test.com",
        tags: ["export-demo"],
        enable_detection: true,
        enable_ir_reasoning: false
      )

    # Export results
    Core.synthesize_results(ctx)
  end

  @doc """
  Example 6: Batch investigation workflow.

  Execute multiple investigations in parallel with result aggregation.

  ## Parameters

  - `targets` - List of investigation targets

  ## Returns

  - `{:ok, results}` - Map of target to investigation results
  """
  def batch_investigations(targets) do
    targets
    |> Task.async_stream(
      fn {type, identifier} ->
        {identifier,
         Core.run_investigation(type, identifier,
           tags: ["batch"],
           enable_detection: true,
           enable_ir_reasoning: false
         )}
      end,
      max_concurrency: 5,
      timeout: 10_000
    )
    |> Enum.reduce(%{}, fn {:ok, {identifier, result}}, acc ->
      Map.put(acc, identifier, result)
    end)
    |> then(&{:ok, &1})
  end

  @doc """
  Example 7: Investigation with error handling.

  Demonstrates graceful error handling and investigation state preservation.

  ## Returns

  - `{:ok, session_context}` or `{:error, details}` - Investigation result
  """
  def investigation_with_error_handling do
    case Core.run_investigation(:email, "test@example.com",
           tags: ["error-demo"],
           timeout: 5_000
         ) do
      {:ok, ctx} ->
        # Success path
        IO.puts("Investigation completed successfully")
        IO.puts("Duration: #{ctx.duration_ms}ms")
        IO.puts("Signal count: #{length(SessionContext.get_signals(ctx))}")
        {:ok, ctx}

      {:error, reason} ->
        # Error path
        IO.puts("Investigation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Example 8: Custom investigation configuration.

  Advanced configuration demonstrating all available options.

  ## Returns

  - `{:ok, session_context}` - Completed investigation
  """
  def custom_investigation_config do
    Core.run_investigation(:email, "custom@example.com",
      # Investigation metadata
      tags: ["custom", "advanced"],
      metadata: %{
        analyst: "alice.smith",
        department: "threat-intel",
        priority: "critical",
        case_number: "TI-2025-001"
      },
      # Feature flags
      enable_detection: true,
      enable_ir_reasoning: true,
      # Performance tuning
      operation_profile: :balanced,
      timeout: 15_000
    )
  end

  ## ============================================================================
  ## HELPER FUNCTIONS
  ## ============================================================================

  # Monitor investigation progress in real-time
  defp monitor_progress(task) do
    # Wait for task to complete, checking periodically
    case Task.yield(task, 500) do
      {:ok, {:ok, ctx}} ->
        # Investigation completed
        status = Core.get_investigation_status(ctx)
        IO.puts("Investigation completed: #{status.progress_percentage}%")
        {:ok, status}

      {:ok, {:error, reason}} ->
        # Investigation failed
        IO.puts("Investigation failed: #{inspect(reason)}")
        {:error, reason}

      nil ->
        # Still running - this would require access to SessionContext
        # In practice, you'd poll using session_id
        IO.puts("Investigation in progress...")
        monitor_progress(task)
    end
  end

  @doc """
  Example 9: Investigation lifecycle demonstration.

  Step-by-step investigation execution showing all phases.

  ## Returns

  - `{:ok, results}` - Investigation results with phase timings
  """
  def lifecycle_demonstration do
    IO.puts("=== OSINT Investigation Lifecycle Demo ===\n")

    # Phase 1: Initialization
    IO.puts("Phase 1: Initializing investigation...")
    start_time = System.monotonic_time(:millisecond)

    {:ok, ctx} =
      Core.initialize_investigation(:email, "lifecycle@example.com",
        tags: ["lifecycle-demo"],
        enable_detection: true,
        enable_ir_reasoning: true
      )

    init_duration = System.monotonic_time(:millisecond) - start_time
    IO.puts("  ✓ Initialization complete (#{init_duration}ms)")
    IO.puts("  Session ID: #{ctx.id}\n")

    # Phase 2: OSINT Collection
    IO.puts("Phase 2: Collecting OSINT data...")
    osint_start = System.monotonic_time(:millisecond)

    {:ok, ctx} =
      Core.execute_osint_phase(ctx,
        operation_profile: :balanced,
        timeout: 10_000
      )

    osint_duration = System.monotonic_time(:millisecond) - osint_start
    artifact_count = length(Map.get(ctx.detection_state, "artifacts", []))
    IO.puts("  ✓ OSINT collection complete (#{osint_duration}ms)")
    IO.puts("  Artifacts collected: #{artifact_count}\n")

    # Phase 3: Detection
    IO.puts("Phase 3: Running detection engines...")
    detection_start = System.monotonic_time(:millisecond)

    {:ok, ctx} =
      Core.execute_detection_phase(ctx,
        enable_detection: true
      )

    detection_duration = System.monotonic_time(:millisecond) - detection_start
    signal_count = length(SessionContext.get_signals(ctx))
    IO.puts("  ✓ Detection complete (#{detection_duration}ms)")
    IO.puts("  Signals generated: #{signal_count}\n")

    # Phase 4: IR/PVM Reasoning
    IO.puts("Phase 4: IR/PVM reasoning...")
    reasoning_start = System.monotonic_time(:millisecond)

    {:ok, ctx} =
      Core.execute_reasoning_phase(ctx,
        enable_ir_reasoning: true
      )

    reasoning_duration = System.monotonic_time(:millisecond) - reasoning_start
    ir_state = SessionContext.get_ir_state(ctx)
    IO.puts("  ✓ Reasoning complete (#{reasoning_duration}ms)")
    IO.puts("  IR status: #{ir_state["status"]}\n")

    # Phase 5: Completion
    IO.puts("Phase 5: Finalizing investigation...")
    completion_start = System.monotonic_time(:millisecond)

    {:ok, ctx} = Core.complete_investigation(ctx)

    completion_duration = System.monotonic_time(:millisecond) - completion_start
    IO.puts("  ✓ Investigation finalized (#{completion_duration}ms)\n")

    # Summary
    total_duration = ctx.duration_ms
    IO.puts("=== Investigation Summary ===")
    IO.puts("Total duration: #{total_duration}ms")
    IO.puts("Status: #{ctx.status}")
    IO.puts("Artifacts: #{artifact_count}")
    IO.puts("Signals: #{signal_count}")
    IO.puts("Progress: #{ctx.progress_percentage}%\n")

    # Export results
    {:ok, export} = Core.synthesize_results(ctx)

    {:ok,
     %{
       session_context: ctx,
       export: export,
       timings: %{
         initialization: init_duration,
         osint_collection: osint_duration,
         detection: detection_duration,
         reasoning: reasoning_duration,
         completion: completion_duration,
         total: total_duration
       }
     }}
  end
end
