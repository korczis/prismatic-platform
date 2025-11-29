defmodule Prismatic.OSINT.Core do
  @moduledoc """
  Canonical OSINT Investigation Orchestrator.

  Provides E2E OSINT investigation workflow leveraging validated foundation:
  - SessionContext for state management and lifecycle
  - MycelialCoordinator for real-time propagation
  - Detection.Universal for signal processing
  - Existing OSINT infrastructure (74 files)

  ## Architecture

  ```
  SessionContext (investigation state)
       ↓
  OSINT.Core (orchestrator)
       ↓
       ├─→ OSINT Collection (existing 74 files)
       ├─→ Detection Processing (Universal Detector)
       ├─→ IR/PVM Reasoning (optional)
       └─→ Results Synthesis
  ```

  ## Investigation Phases

  1. **Initialization** (0-10%) - Create SessionContext + MycelialCoordinator
  2. **OSINT Collection** (10-50%) - Execute OSINT data gathering
  3. **Detection** (50-75%) - Process artifacts through Detection Engine
  4. **Reasoning** (75-90%) - Optional IR/PVM analysis
  5. **Synthesis** (90-100%) - Export and finalize results

  ## Usage

      # Start investigation
      {:ok, ctx} = OSINT.Core.run_investigation(:email, "target@example.com",
        tags: ["phishing"],
        enable_ir_reasoning: true
      )

      # Get investigation status
      status = OSINT.Core.get_investigation_status(ctx)

      # Export results
      {:ok, report} = OSINT.Core.synthesize_results(ctx)

  ## Performance

  - **Target E2E**: <5s for typical email investigation
  - **Concurrency**: Up to 10 parallel OSINT sources
  - **Real-time**: Progress updates every 500ms via MycelialCoordinator
  - **Fault Tolerance**: Graceful degradation on source failures

  ## Integration Points

  - SessionContext (state + persistence)
  - MycelialCoordinator (real-time sync)
  - Detection.Universal (signal generation)
  - OSINT.InvestigationOrchestrator (existing infrastructure)
  - IR/PVM (optional reasoning)
  """

  require Logger

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.MycelialCoordinator
  alias Prismatic.Detection.Universal
  alias Prismatic.OSINT.{InvestigationOrchestrator, SignalProcessor, Fulltext, Graph}

  @type investigation_type ::
          :email | :url | :domain | :ip | :phone | :generic

  @type investigation_options :: [
          tags: [String.t()],
          metadata: map(),
          enable_ir_reasoning: boolean(),
          enable_detection: boolean(),
          operation_profile: :stealth | :balanced | :comprehensive | :aggressive,
          timeout: pos_integer()
        ]

  ## ============================================================================
  ## PRIMARY API - E2E Investigation Workflow
  ## ============================================================================

  @doc """
  Run complete E2E OSINT investigation.

  Executes full investigation lifecycle from initialization through results synthesis:
  1. Create SessionContext with investigation state
  2. Initialize MycelialCoordinator for real-time updates
  3. Execute OSINT collection phase
  4. Process results through Detection Engine
  5. Optional IR/PVM reasoning
  6. Synthesize and export results

  ## Parameters

  - `investigation_type` - Type of investigation (`:email`, `:url`, `:domain`, `:ip`, `:phone`, `:generic`)
  - `identifier` - Target identifier (email address, URL, domain, IP, phone, etc.)
  - `opts` - Investigation options (see @type investigation_options)

  ## Returns

  - `{:ok, session_context}` - Completed investigation with full results
  - `{:error, term()}` - Investigation failure with error details

  ## Examples

      # Email investigation with detection
      {:ok, ctx} = OSINT.Core.run_investigation(:email, "suspect@example.com",
        tags: ["phishing-investigation"],
        enable_detection: true
      )

      # Domain investigation with IR reasoning
      {:ok, ctx} = OSINT.Core.run_investigation(:domain, "suspicious.com",
        tags: ["malware-analysis"],
        enable_ir_reasoning: true,
        operation_profile: :comprehensive
      )

  ## Performance

  - Typical email investigation: 3-5 seconds
  - Domain investigation: 4-6 seconds
  - Comprehensive with IR: 8-12 seconds
  """
  @spec run_investigation(investigation_type(), String.t(), investigation_options()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def run_investigation(investigation_type, identifier, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[OSINT.Core] Starting E2E investigation",
      type: investigation_type,
      identifier: identifier,
      options: Keyword.take(opts, [:tags, :operation_profile, :enable_ir_reasoning])
    )

    with {:ok, ctx} <- initialize_investigation(investigation_type, identifier, opts),
         {:ok, ctx} <- execute_osint_phase(ctx, opts),
         {:ok, ctx} <- execute_detection_phase(ctx, opts),
         {:ok, ctx} <- execute_reasoning_phase(ctx, opts),
         {:ok, ctx} <- complete_investigation(ctx) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      Logger.info("[OSINT.Core] Investigation completed successfully",
        session_id: ctx.id,
        type: investigation_type,
        duration_ms: duration_ms,
        signal_count: length(Map.get(ctx.detection_state, "signals") || []),
        artifact_count: length(Map.get(ctx.detection_state, "artifacts") || [])
      )

      emit_telemetry([:investigation, :completed], %{duration_ms: duration_ms}, %{
        investigation_type: investigation_type,
        session_id: ctx.id
      })

      {:ok, ctx}
    else
      {:error, reason} = error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error("[OSINT.Core] Investigation failed",
          type: investigation_type,
          identifier: identifier,
          error: inspect(reason),
          duration_ms: duration_ms
        )

        emit_telemetry([:investigation, :failed], %{duration_ms: duration_ms}, %{
          investigation_type: investigation_type,
          error: inspect(reason)
        })

        error
    end
  end

  @doc """
  Get comprehensive investigation status.

  Returns detailed investigation state including progress, signals, artifacts, timing,
  and estimated completion.

  ## Parameters

  - `ctx` - SessionContext instance

  ## Returns

  - Status summary map with complete investigation state

  ## Examples

      status = OSINT.Core.get_investigation_status(ctx)

      # Status includes:
      %{
        investigation_id: "...",
        status: :running,
        progress_percentage: 65,
        current_phase: "detection",
        signal_count: 8,
        artifact_count: 12,
        duration_ms: 3500,
        estimated_completion: ~U[2025-11-19 12:34:56Z]
      }
  """
  @spec get_investigation_status(SessionContext.t()) :: map()
  def get_investigation_status(ctx) do
    SessionContext.get_investigation_status(ctx)
  end

  @doc """
  Export investigation data for reporting with storage integration.

  Aggregates all investigation results into comprehensive export including signals,
  artifacts, IR state, and metadata suitable for reporting or archival.

  **NEW**: Automatically indexes investigation in Meilisearch (fulltext) and
  KuzuDB (graph) for advanced search and analysis capabilities. Indexing runs
  asynchronously to avoid blocking completion.

  ## Parameters

  - `ctx` - Completed SessionContext

  ## Returns

  - `{:ok, export_data}` - Complete investigation export
  - `{:error, term()}` - Export failure

  ## Examples

      {:ok, export} = OSINT.Core.synthesize_results(ctx)

      export
      # => %{
      #   investigation: %{id: "...", type: :email, ...},
      #   signals: [...],
      #   artifacts: [...],
      #   summary: %{total_signals: 8, ...},
      #   storage: %{
      #     fulltext_indexed: true,
      #     graph_stored: true
      #   }
      # }
  """
  @spec synthesize_results(SessionContext.t()) :: {:ok, map()} | {:error, term()}
  def synthesize_results(ctx) do
    if ctx.status in [:completed, :failed] do
      # Export investigation data
      export_data = SessionContext.export_investigation_data(ctx)

      # Trigger async storage integration (non-blocking)
      storage_results = trigger_storage_integration(ctx)

      # Add storage metadata to export
      export_with_storage = Map.put(export_data, :storage, storage_results)

      {:ok, export_with_storage}
    else
      {:error, :investigation_not_complete}
    end
  end

  ## ============================================================================
  ## PHASE IMPLEMENTATIONS
  ## ============================================================================

  @doc """
  Initialize investigation with SessionContext + MycelialCoordinator.

  Creates SessionContext, initializes mycelial coordination, and sets up progress tracking.

  ## Parameters

  - `investigation_type` - Investigation type
  - `identifier` - Target identifier
  - `opts` - Investigation options

  ## Returns

  - `{:ok, session_context}` - Initialized investigation
  - `{:error, term()}` - Initialization failure
  """
  @spec initialize_investigation(investigation_type(), String.t(), investigation_options()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def initialize_investigation(investigation_type, identifier, opts) do
    start_time = System.monotonic_time(:millisecond)

    # Extract options
    tags = Keyword.get(opts, :tags, [])
    metadata = Keyword.get(opts, :metadata, %{})
    enable_ir = Keyword.get(opts, :enable_ir_reasoning, false)
    enable_detection = Keyword.get(opts, :enable_detection, true)

    Logger.info("[OSINT.Core] Initializing investigation",
      type: investigation_type,
      identifier: identifier,
      enable_ir: enable_ir,
      enable_detection: enable_detection
    )

    # Start investigation via SessionContext
    with {:ok, ctx} <-
           SessionContext.start_investigation(
             investigation_type,
             identifier,
             tags: tags,
             metadata: metadata,
             initialize_ir: enable_ir,
             initialize_detection: enable_detection
           ),
         :ok <- MycelialCoordinator.start_investigation(ctx),
         {:ok, ctx} <- track_progress(ctx, "initialization", 10) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      Logger.info("[OSINT.Core] Investigation initialized",
        session_id: ctx.id,
        duration_ms: duration_ms
      )

      emit_telemetry([:investigation, :initialized], %{duration_ms: duration_ms}, %{
        investigation_type: investigation_type,
        session_id: ctx.id
      })

      {:ok, ctx}
    end
  end

  @doc """
  Execute OSINT data collection phase.

  Invokes existing OSINT infrastructure (InvestigationOrchestrator + 74 source files)
  to gather intelligence data from multiple sources in parallel.

  ## Parameters

  - `ctx` - SessionContext instance
  - `opts` - Investigation options

  ## Returns

  - `{:ok, session_context}` - Updated context with OSINT artifacts
  - `{:error, term()}` - Collection failure
  """
  @spec execute_osint_phase(SessionContext.t(), investigation_options()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def execute_osint_phase(ctx, opts) do
    _start_time = System.monotonic_time(:millisecond)

    Logger.info("[OSINT.Core] Starting OSINT collection phase", session_id: ctx.id)

    # Update progress to collection phase
    with {:ok, ctx} <- track_progress(ctx, "osint_collection", 15) do
      operation_profile = Keyword.get(opts, :operation_profile, :balanced)
      timeout = Keyword.get(opts, :timeout, 15_000)

      # Start investigation via existing InvestigationOrchestrator
      investigation_params = %{
        type: ctx.investigation_type,
        target: ctx.identifier,
        operation_profile: operation_profile,
        priority: Map.get(ctx.metadata, "priority") || :normal,
        sources: :all,
        metadata: %{session_id: ctx.id}
      }

      case InvestigationOrchestrator.start_investigation(investigation_params) do
        {:ok, investigation_id} ->
          # Poll for completion
          collect_osint_results(ctx, investigation_id, timeout)

        {:error, reason} ->
          Logger.error("[OSINT.Core] OSINT orchestrator failed to start",
            session_id: ctx.id,
            error: inspect(reason)
          )

          {:error, {:osint_orchestrator_failed, reason}}
      end
    end
  end

  @doc """
  Execute Detection Engine processing phase.

  Processes collected OSINT artifacts through Detection.Universal to generate
  standardized signals for threat intelligence. Uses SignalProcessor for
  canonical signal transformation and blackboard ingestion.

  ## Parameters

  - `ctx` - SessionContext with OSINT artifacts
  - `opts` - Investigation options

  ## Returns

  - `{:ok, session_context}` - Updated context with detection signals
  - `{:error, term()}` - Detection failure
  """
  @spec execute_detection_phase(SessionContext.t(), investigation_options()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def execute_detection_phase(ctx, opts) do
    start_time = System.monotonic_time(:millisecond)

    # Check if detection is enabled
    if Keyword.get(opts, :enable_detection, true) do
      Logger.info("[OSINT.Core] Starting detection phase", session_id: ctx.id)

      with {:ok, ctx} <- track_progress(ctx, "detection", 55),
           {:ok, ctx_with_signals} <- run_detection_with_signal_processor(ctx, opts) do
        duration_ms = System.monotonic_time(:millisecond) - start_time
        signal_count = length(SessionContext.get_signals(ctx_with_signals))

        Logger.info("[OSINT.Core] Detection phase completed",
          session_id: ctx.id,
          signal_count: signal_count,
          duration_ms: duration_ms
        )

        emit_telemetry(
          [:detection, :completed],
          %{
            duration_ms: duration_ms,
            signal_count: signal_count
          },
          %{session_id: ctx.id}
        )

        # Update progress
        {:ok, ctx_final} = track_progress(ctx_with_signals, "detection", 75)
        {:ok, ctx_final}
      else
        {:error, reason} ->
          Logger.error("[OSINT.Core] Detection phase failed",
            session_id: ctx.id,
            error: inspect(reason)
          )

          {:error, {:detection_failed, reason}}
      end
    else
      Logger.info("[OSINT.Core] Detection phase skipped (disabled)", session_id: ctx.id)
      {:ok, ctx}
    end
  end

  @doc """
  Execute IR/PVM reasoning phase (optional).

  Processes investigation results through IR/PVM reasoning engine for advanced
  analysis and intelligence synthesis.

  ## Parameters

  - `ctx` - SessionContext with detection results
  - `opts` - Investigation options

  ## Returns

  - `{:ok, session_context}` - Updated context with reasoning results
  - `{:error, term()}` - Reasoning failure
  """
  @spec execute_reasoning_phase(SessionContext.t(), investigation_options()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def execute_reasoning_phase(ctx, opts) do
    start_time = System.monotonic_time(:millisecond)

    # Check if IR reasoning is enabled
    if Keyword.get(opts, :enable_ir_reasoning, false) do
      Logger.info("[OSINT.Core] Starting IR/PVM reasoning phase", session_id: ctx.id)

      with {:ok, ctx} <- track_progress(ctx, "ir_reasoning", 80) do
        # Update reasoning state with investigation results
        signals = SessionContext.get_signals(ctx)
        artifacts = Map.get(ctx.detection_state, "artifacts") || []

        reasoning_update = %{
          "graph" => %{
            "nodes" => build_reasoning_nodes(signals, artifacts),
            "edges" => build_reasoning_edges(signals, artifacts)
          },
          "runtime" => %{
            "execution_depth" => length(signals),
            "node_count" => length(signals) + length(artifacts)
          }
        }

        case SessionContext.update_reasoning_state(ctx, "analysis", reasoning_update) do
          {:ok, ctx_with_reasoning} ->
            duration_ms = System.monotonic_time(:millisecond) - start_time

            Logger.info("[OSINT.Core] IR/PVM reasoning completed",
              session_id: ctx.id,
              duration_ms: duration_ms
            )

            emit_telemetry([:reasoning, :completed], %{duration_ms: duration_ms}, %{
              session_id: ctx.id
            })

            # Update progress
            {:ok, ctx_final} = track_progress(ctx_with_reasoning, "ir_reasoning", 90)
            {:ok, ctx_final}

          {:error, reason} ->
            Logger.error("[OSINT.Core] Reasoning phase failed",
              session_id: ctx.id,
              error: inspect(reason)
            )

            {:error, {:reasoning_failed, reason}}
        end
      end
    else
      Logger.info("[OSINT.Core] IR/PVM reasoning phase skipped (disabled)", session_id: ctx.id)
      {:ok, ctx}
    end
  end

  @doc """
  Complete investigation and finalize results.

  Marks investigation as completed, finalizes mycelial coordination, and prepares
  results for export.

  ## Parameters

  - `ctx` - SessionContext with all phases completed

  ## Returns

  - `{:ok, session_context}` - Completed investigation
  - `{:error, term()}` - Completion failure
  """
  @spec complete_investigation(SessionContext.t()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def complete_investigation(ctx) do
    Logger.info("[OSINT.Core] Completing investigation", session_id: ctx.id)

    with {:ok, ctx} <- track_progress(ctx, "synthesis", 95),
         {:ok, ctx} <- SessionContext.complete_investigation(ctx),
         :ok <- MycelialCoordinator.complete_investigation(ctx) do
      Logger.info("[OSINT.Core] Investigation finalized",
        session_id: ctx.id,
        duration_ms: ctx.duration_ms
      )

      {:ok, ctx}
    end
  end

  ## ============================================================================
  ## ERROR HANDLING
  ## ============================================================================

  @doc """
  Handle investigation error with graceful failure.

  Records error in SessionContext, broadcasts failure via MycelialCoordinator,
  and preserves investigation state for debugging.

  ## Parameters

  - `ctx` - SessionContext instance
  - `error` - Error term

  ## Returns

  - `{:error, error_map}` - Structured error with investigation state
  """
  @spec handle_investigation_error(SessionContext.t(), term()) :: {:error, map()}
  def handle_investigation_error(ctx, error) do
    error_message = format_error(error)

    Logger.error("[OSINT.Core] Investigation error",
      session_id: ctx.id,
      error: error_message
    )

    # Record error in SessionContext
    {:ok, failed_ctx} = SessionContext.fail(ctx, error_message)

    # Broadcast failure
    MycelialCoordinator.fail_investigation(failed_ctx, error_message)

    {:error,
     %{
       session_id: ctx.id,
       error: error,
       message: error_message,
       investigation_state: SessionContext.get_investigation_status(failed_ctx)
     }}
  end

  ## ============================================================================
  ## UTILITY FUNCTIONS
  ## ============================================================================

  @doc """
  Track investigation progress with real-time updates.

  Updates SessionContext progress and propagates via MycelialCoordinator for
  real-time UI synchronization.

  ## Parameters

  - `ctx` - SessionContext instance
  - `phase` - Current phase name
  - `progress_pct` - Progress percentage (0-100)

  ## Returns

  - `{:ok, session_context}` - Updated context
  - `{:error, term()}` - Update failure
  """
  @spec track_progress(SessionContext.t(), String.t(), integer()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def track_progress(ctx, phase, progress_pct) do
    with {:ok, updated_ctx} <- SessionContext.update_progress(ctx, progress_pct, phase),
         :ok <- MycelialCoordinator.update_progress(updated_ctx, progress_pct, phase) do
      {:ok, updated_ctx}
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS
  ## ============================================================================

  # Collect OSINT results from InvestigationOrchestrator with polling
  @spec collect_osint_results(SessionContext.t(), String.t(), pos_integer()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  defp collect_osint_results(ctx, investigation_id, timeout) do
    poll_interval = 500
    max_attempts = div(timeout, poll_interval)

    collect_osint_results_poll(ctx, investigation_id, 0, max_attempts, poll_interval)
  end

  @spec collect_osint_results_poll(
          SessionContext.t(),
          String.t(),
          integer(),
          integer(),
          integer()
        ) ::
          {:ok, SessionContext.t()} | {:error, term()}
  defp collect_osint_results_poll(ctx, investigation_id, attempt, max_attempts, poll_interval)
       when attempt < max_attempts do
    case InvestigationOrchestrator.get_status(investigation_id) do
      {:ok, status} when status.state in [:completed, :failed, :stopped] ->
        # Investigation complete - retrieve results
        case InvestigationOrchestrator.get_results(investigation_id) do
          {:ok, results} ->
            # Convert OSINT results to artifacts
            convert_osint_to_artifacts(ctx, results)

          {:error, reason} ->
            {:error, {:osint_results_failed, reason}}
        end

      {:ok, status} ->
        # Still running - update progress and continue polling
        progress = Map.get(status, :progress) || 15
        actual_progress = 15 + trunc(progress / 100 * 35)

        {:ok, ctx_updated} = track_progress(ctx, "osint_collection", actual_progress)

        # Wait before next poll
        Process.send_after(self(), {:poll_complete, make_ref()}, poll_interval)

        receive do
          {:poll_complete, _ref} ->
            collect_osint_results_poll(
              ctx_updated,
              investigation_id,
              attempt + 1,
              max_attempts,
              poll_interval
            )
        end

      {:error, :not_found} ->
        {:error, :investigation_not_found}
    end
  end

  defp collect_osint_results_poll(
         _ctx,
         _investigation_id,
         _attempt,
         _max_attempts,
         _poll_interval
       ) do
    {:error, :osint_collection_timeout}
  end

  # Convert InvestigationOrchestrator results to SessionContext artifacts
  @spec convert_osint_to_artifacts(SessionContext.t(), map()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  defp convert_osint_to_artifacts(ctx, results) do
    # Extract findings from results
    findings = extract_osint_findings(results)

    # Add each finding as an artifact
    ctx_with_artifacts =
      Enum.reduce(findings, ctx, fn finding, acc_ctx ->
        artifact = %{
          "source" => finding.source,
          "type" => "osint_data",
          "data" => finding.data,
          "metadata" => finding.metadata,
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }

        {:ok, updated_ctx} = SessionContext.add_artifact(acc_ctx, artifact)
        updated_ctx
      end)

    # Update progress
    {:ok, ctx_final} = track_progress(ctx_with_artifacts, "osint_collection", 50)

    Logger.info("[OSINT.Core] OSINT collection completed",
      session_id: ctx.id,
      artifact_count: length(findings)
    )

    {:ok, ctx_final}
  end

  # Extract findings from InvestigationOrchestrator results
  @spec extract_osint_findings(map()) :: [map()]
  defp extract_osint_findings(results) do
    unique_findings = Map.get(results, :unique_findings, [])

    Enum.map(unique_findings, fn finding ->
      %{
        source: Map.get(finding, :source, "unknown"),
        data: Map.get(finding, :findings, %{}),
        metadata: %{
          correlation: Map.get(results, :corroborated_facts, %{}),
          entities: Map.get(results, :related_entities, []),
          timeline: Map.get(results, :timeline, [])
        }
      }
    end)
  end

  # Build detection input from SessionContext
  @spec build_detection_input(SessionContext.t()) :: map()
  defp build_detection_input(ctx) do
    case ctx.investigation_type do
      :email -> %{type: :email, value: ctx.identifier}
      :url -> %{type: :url, value: ctx.identifier}
      :domain -> %{type: :domain, value: ctx.identifier}
      :ip -> %{type: :ip, value: ctx.identifier}
      :phone -> %{type: :phone, value: ctx.identifier}
      :generic -> %{type: :generic, value: ctx.identifier}
    end
  end

  # Build reasoning graph nodes from signals and artifacts
  @spec build_reasoning_nodes([Prismatic.Detection.Signal.t()], [map()]) :: [map()]
  defp build_reasoning_nodes(signals, artifacts) do
    signal_nodes =
      Enum.map(signals, fn signal ->
        %{
          "id" => signal.id,
          "type" => "signal",
          "category" => signal.category,
          "score" => signal.score,
          "severity" => signal.severity
        }
      end)

    artifact_nodes =
      Enum.map(artifacts, fn artifact ->
        %{
          "id" => artifact["timestamp"] || "artifact_#{:erlang.phash2(artifact)}",
          "type" => "artifact",
          "source" => artifact["source"],
          "data_type" => artifact["type"]
        }
      end)

    signal_nodes ++ artifact_nodes
  end

  # Build reasoning graph edges from signals and artifacts
  @spec build_reasoning_edges([Prismatic.Detection.Signal.t()], [map()]) :: [map()]
  defp build_reasoning_edges(signals, artifacts) do
    # Create edges between signals and their evidence artifacts
    Enum.flat_map(signals, fn signal ->
      evidence_artifacts =
        Enum.filter(artifacts, fn artifact ->
          artifact["source"] == signal.source
        end)

      Enum.map(evidence_artifacts, fn artifact ->
        artifact_id = artifact["timestamp"] || "artifact_#{:erlang.phash2(artifact)}"

        %{
          "from" => artifact_id,
          "to" => signal.id,
          "relationship" => "generates_signal",
          "weight" => signal.score
        }
      end)
    end)
  end

  # Run detection with SignalProcessor integration
  @spec run_detection_with_signal_processor(SessionContext.t(), investigation_options()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  defp run_detection_with_signal_processor(ctx, _opts) do
    # Run detection via Universal Detector
    detection_input = build_detection_input(ctx)

    with {:ok, detection_results} <-
           Universal.run_detection(detection_input, %{parallel: true, timeout: 10_000}),
         # Convert results to raw detection data format
         raw_detection_data <- signals_to_raw_detection_data(detection_results),
         # Process through SignalProcessor for canonical transformation
         {:ok, ctx_with_signals} <-
           SignalProcessor.process_detection_signals(ctx, raw_detection_data),
         # Ingest signals to blackboard for persistence
         :ok <-
           SignalProcessor.ingest_signals_to_blackboard(
             ctx_with_signals,
             SessionContext.get_signals(ctx_with_signals)
           ) do
      {:ok, ctx_with_signals}
    else
      {:error, reason} = error ->
        Logger.error("[OSINT.Core] Detection with signal processor failed",
          session_id: ctx.id,
          error: inspect(reason)
        )

        error
    end
  end

  # Convert Signal structs to raw detection data format for processing
  @spec signals_to_raw_detection_data([Prismatic.Detection.Signal.t()]) :: [map()]
  defp signals_to_raw_detection_data(signals) do
    Enum.map(signals, fn signal ->
      %{
        detector: extract_detector_from_source(signal.source),
        confidence: signal.score,
        category: signal.category,
        severity: signal.severity,
        evidence: signal.evidence,
        metadata: signal.metadata
      }
    end)
  end

  # Memory Safety: Whitelisted detector names to prevent unbounded atom creation
  @valid_detectors ~w(
    email phone domain ip url person ico company
    osint ir analysis detection validation unknown
    breach social_profile business_registry whois dns
    certificate ssl tls geo location address
  )a

  # Extract detector name from source string
  # Memory Safety: Uses whitelist validation to prevent unbounded atom creation
  @spec extract_detector_from_source(String.t()) :: atom()
  defp extract_detector_from_source(source) when is_binary(source) do
    detector_str =
      source
      |> String.split(":")
      |> List.last()
      |> String.downcase()

    safe_detector_atom(detector_str)
  end

  defp extract_detector_from_source(_source), do: :unknown

  # Memory Safety: Safe detector atom conversion with whitelist
  defp safe_detector_atom(detector) when is_binary(detector) do
    try do
      atom = String.to_existing_atom(detector)
      if atom in @valid_detectors, do: atom, else: :unknown
    rescue
      ArgumentError -> :unknown
    end
  end

  # Format error for logging
  @spec format_error(term()) :: String.t()
  defp format_error({:osint_orchestrator_failed, reason}),
    do: "OSINT orchestrator failed: #{inspect(reason)}"

  defp format_error({:detection_failed, reason}), do: "Detection phase failed: #{inspect(reason)}"

  defp format_error({:reasoning_failed, reason}),
    do: "IR/PVM reasoning failed: #{inspect(reason)}"

  defp format_error(:osint_collection_timeout), do: "OSINT collection timeout"
  defp format_error(:investigation_not_found), do: "Investigation not found"
  defp format_error(error), do: inspect(error)

  # Emit telemetry events
  @spec emit_telemetry([atom()], map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :osint, :core] ++ event_name,
      measurements,
      metadata
    )

    :ok
  end

  # Trigger async storage integration (Meilisearch + KuzuDB)
  @spec trigger_storage_integration(SessionContext.t()) :: map()
  defp trigger_storage_integration(ctx) do
    Logger.info("[OSINT.Core] Triggering storage integration", session_id: ctx.id)

    # Trigger fulltext indexing (async)
    # Fulltext.index_investigation always returns {:ok, _task}
    {:ok, _task} = Fulltext.index_investigation(ctx)
    fulltext_result = true

    # Trigger graph storage (async)
    # Graph.store_investigation_graph always returns {:ok, _task}
    # (errors occur inside the async task, not at call site)
    {:ok, _task} = Graph.store_investigation_graph(ctx)
    graph_result = true

    %{
      fulltext_indexed: fulltext_result,
      graph_stored: graph_result,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end
end
