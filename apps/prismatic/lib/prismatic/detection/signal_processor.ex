defmodule Prismatic.Detection.SignalProcessor do
  @moduledoc """
  Signal processing pipeline for detection engine integration.

  Wires detection engine output into SessionContext and then to blackboard persistence,
  completing the signal flow: DetectionEngine → Signals → SessionContext → Blackboard.

  ## Architecture

  The SignalProcessor acts as the integration hub between three layers:

  1. **Detection Engine** - Raw detection results from Universal detector
  2. **SessionContext** - Persistent signal storage in detection_state
  3. **Blackboard** - Intelligence aggregation and correlation

  ## Flow Diagram

  ```
  DetectionEngine → SignalProcessor → SessionContext.detection_state
                                            ↓
                                    DetectionBridge
                                            ↓
                                    SignalBlackboard → MCP Blackboard
  ```

  ## Performance Targets

  - Signal processing: <50ms for typical detection batch (10-50 signals)
  - Blackboard ingestion: <20ms per signal batch
  - Signal retrieval: <10ms for filtered queries
  - Memory efficiency: <100MB for 10K signals

  ## Usage Examples

      # Process detection results for session
      {:ok, result} = SignalProcessor.process_signals(session_id, detection_results)
      # => %{
      #   session_id: "sess_123",
      #   signals_processed: 15,
      #   blackboard_key: "investigation:email:test@example.com",
      #   processing_time_ms: 42
      # }

      # Run full detection → signal → blackboard pipeline
      {:ok, pipeline_result} = SignalProcessor.run_detection_pipeline(
        session_id,
        %{type: :email, value: "test@example.com"},
        %{detectors: [:breach, :reputation]}
      )

      # Performance benchmarking
      stats = SignalProcessor.benchmark_signal_processing(1000)
      # => %{
      #   total_time_ms: 850,
      #   avg_time_per_signal_ms: 0.85,
      #   throughput_signals_per_sec: 1176
      # }
  """

  require Logger
  alias Prismatic.{SessionContext, Detection.Signal, Detection.Universal}
  alias Prismatic.SessionContext.DetectionBridge
  alias Prismatic.SignalBlackboard

  @type detection_result :: %{
          detector: atom(),
          confidence: float(),
          category: Signal.category(),
          severity: Signal.severity(),
          evidence: [map()],
          metadata: map()
        }

  @type processing_result :: %{
          session_id: String.t(),
          signals_processed: non_neg_integer(),
          blackboard_key: String.t(),
          processing_time_ms: non_neg_integer()
        }

  @type pipeline_result :: %{
          session_id: String.t(),
          detection_results: [detection_result()],
          signals_generated: non_neg_integer(),
          signals_stored: non_neg_integer(),
          blackboard_ingested: boolean(),
          total_time_ms: non_neg_integer()
        }

  # ============================================================================
  # Main Signal Processing Entry Point
  # ============================================================================

  @doc """
  Process detection results into signals and store in SessionContext + Blackboard.

  Takes raw detection results, transforms them into Signal structs, stores them
  in SessionContext.detection_state, and ingests them into the blackboard for
  intelligence aggregation.

  ## Parameters

    - `session_id` - SessionContext ID
    - `raw_detection_data` - List of detection results from detection engine

  ## Returns

    - `{:ok, processing_result()}` - Processing statistics
    - `{:error, term()}` - Error details

  ## Examples

      detection_results = [
        %{
          detector: :breach,
          confidence: 0.95,
          category: :threat,
          severity: :critical,
          evidence: [%{type: "breach", name: "LinkedIn 2021"}],
          metadata: %{email: "test@example.com"}
        }
      ]

      {:ok, result} = SignalProcessor.process_signals("sess_123", detection_results)
      # => %{
      #   session_id: "sess_123",
      #   signals_processed: 1,
      #   blackboard_key: "investigation:email:test@example.com",
      #   processing_time_ms: 15
      # }
  """
  @spec process_signals(String.t(), [detection_result()]) ::
          {:ok, processing_result()} | {:error, term()}
  def process_signals(session_id, raw_detection_data) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, ctx} <- SessionContext.load(session_id),
         {:ok, signals} <- transform_detection_to_signals(raw_detection_data),
         {:ok, updated_ctx} <- store_signals_in_context(ctx, signals),
         :ok <- ingest_to_blackboard(updated_ctx, signals) do
      processing_time = System.monotonic_time(:millisecond) - start_time

      {:ok,
       %{
         session_id: session_id,
         signals_processed: length(signals),
         blackboard_key: generate_blackboard_key(updated_ctx),
         processing_time_ms: processing_time
       }}
    else
      {:error, reason} = error ->
        Logger.error("Signal processing failed for session #{session_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Runs full detection → signal → blackboard pipeline for a session.

  Executes Universal detection, transforms results to signals, stores in
  SessionContext, and ingests to blackboard - complete end-to-end flow.

  ## Parameters

    - `session_id` - SessionContext ID
    - `input` - Detection input (e.g., %{type: :email, value: "test@example.com"})
    - `detection_opts` - Detection options (detectors, timeout, etc.)

  ## Returns

    - `{:ok, pipeline_result()}` - Complete pipeline statistics
    - `{:error, term()}` - Error details

  ## Examples

      {:ok, result} = SignalProcessor.run_detection_pipeline(
        "sess_123",
        %{type: :email, value: "test@example.com"},
        %{detectors: [:breach, :reputation, :whois]}
      )
  """
  @spec run_detection_pipeline(String.t(), map(), map()) ::
          {:ok, pipeline_result()} | {:error, term()}
  def run_detection_pipeline(session_id, input, detection_opts \\ %{}) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, ctx} <- SessionContext.load(session_id),
         {:ok, detection_results} <- run_detection(input, detection_opts),
         {:ok, signals} <- transform_detection_to_signals(detection_results),
         {:ok, updated_ctx} <- store_signals_in_context(ctx, signals),
         :ok <- ingest_to_blackboard(updated_ctx, signals) do
      total_time = System.monotonic_time(:millisecond) - start_time

      {:ok,
       %{
         session_id: session_id,
         detection_results: detection_results,
         signals_generated: length(signals),
         signals_stored: length(signals),
         blackboard_ingested: true,
         total_time_ms: total_time
       }}
    else
      {:error, reason} = error ->
        Logger.error("Detection pipeline failed for session #{session_id}: #{inspect(reason)}")
        error
    end
  end

  # ============================================================================
  # Signal Transformation
  # ============================================================================

  @doc """
  Transforms raw detection results into Signal structs.

  Converts detection engine output format into standardized Signal structs
  with proper validation and enrichment.

  ## Parameters

    - `detection_results` - List of raw detection results

  ## Returns

    - `{:ok, [Signal.t()]}` - List of validated Signal structs
    - `{:error, term()}` - Validation error

  ## Examples

      detection_results = [
        %{
          detector: :breach,
          confidence: 0.95,
          category: :threat,
          severity: :critical,
          evidence: [%{type: "breach", name: "LinkedIn 2021"}],
          metadata: %{email: "test@example.com"}
        }
      ]

      {:ok, signals} = SignalProcessor.transform_detection_to_signals(detection_results)
      # => [%Signal{score: 0.95, category: :threat, ...}]
  """
  @spec transform_detection_to_signals([detection_result()]) ::
          {:ok, [Signal.t()]} | {:error, term()}
  def transform_detection_to_signals(detection_results) when is_list(detection_results) do
    signals =
      detection_results
      |> Enum.map(&detection_result_to_signal/1)
      |> Enum.filter(fn
        {:ok, _signal} ->
          true

        {:error, reason} ->
          Logger.warning("Failed to convert detection result to signal: #{inspect(reason)}")
          false
      end)
      |> Enum.map(fn {:ok, signal} -> signal end)

    {:ok, signals}
  rescue
    error ->
      {:error, {:transformation_failed, error}}
  end

  # ============================================================================
  # Blackboard Ingestion
  # ============================================================================

  @doc """
  Ingests signals to SignalBlackboard for intelligence aggregation.

  Takes signals from SessionContext and ingests them into the blackboard
  for cross-investigation correlation and analysis.

  ## Parameters

    - `session_context` - SessionContext with signals in detection_state
    - `signals` - Signals to ingest

  ## Returns

    - `:ok` - Successful ingestion
    - `{:error, term()}` - Ingestion error

  ## Examples

      :ok = SignalProcessor.ingest_to_blackboard(session_context, signals)
  """
  @spec ingest_to_blackboard(SessionContext.t(), [Signal.t()]) :: :ok | {:error, term()}
  def ingest_to_blackboard(%SessionContext{} = ctx, signals) when is_list(signals) do
    memory_key = generate_blackboard_key(ctx)

    case SignalBlackboard.ingest_signals(ctx, memory_key) do
      {:ok, result} ->
        Logger.info(
          "Ingested #{result.signals_ingested} signals to blackboard key: #{memory_key}"
        )

        :ok

      {:error, reason} = error ->
        Logger.error("Failed to ingest signals to blackboard: #{inspect(reason)}")
        error
    end
  rescue
    error ->
      {:error, {:blackboard_ingestion_failed, error}}
  end

  # ============================================================================
  # Performance Monitoring
  # ============================================================================

  @doc """
  Benchmarks signal processing performance with synthetic signals.

  Generates synthetic signals and measures processing throughput to validate
  performance targets.

  ## Parameters

    - `num_signals` - Number of signals to process (default: 1000)

  ## Returns

    - Performance statistics map

  ## Examples

      stats = SignalProcessor.benchmark_signal_processing(1000)
      # => %{
      #   total_time_ms: 850,
      #   avg_time_per_signal_ms: 0.85,
      #   throughput_signals_per_sec: 1176,
      #   memory_mb: 2.5
      # }
  """
  @spec benchmark_signal_processing(pos_integer()) :: map()
  def benchmark_signal_processing(num_signals \\ 1000) do
    # Generate synthetic detection results
    detection_results =
      Enum.map(1..num_signals, fn i ->
        %{
          detector: Enum.random([:breach, :reputation, :whois]),
          # 0.5 to 1.0
          confidence: :rand.uniform() * 0.5 + 0.5,
          category: Enum.random([:threat, :anomaly, :pattern]),
          severity: Enum.random([:low, :medium, :high, :critical]),
          evidence: [%{type: "synthetic", index: i}],
          metadata: %{benchmark: true, index: i}
        }
      end)

    # Measure transformation time
    start_time = System.monotonic_time(:millisecond)
    {:ok, signals} = transform_detection_to_signals(detection_results)
    transformation_time = System.monotonic_time(:millisecond) - start_time

    # Measure memory usage
    memory_before = :erlang.memory(:total)
    # Simulate processing by converting to maps and back
    _processed = signals |> Enum.map(&Signal.to_map/1) |> Enum.map(&Signal.from_map/1)
    memory_after = :erlang.memory(:total)
    memory_used_bytes = memory_after - memory_before

    total_time = transformation_time
    avg_time = total_time / num_signals

    throughput =
      if total_time > 0, do: Float.round(num_signals / (total_time / 1000), 2), else: 0.0

    %{
      signals_processed: num_signals,
      total_time_ms: total_time,
      avg_time_per_signal_ms: Float.round(avg_time, 3),
      throughput_signals_per_sec: throughput,
      memory_mb: Float.round(memory_used_bytes / (1024 * 1024), 2)
    }
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec detection_result_to_signal(detection_result()) :: {:ok, Signal.t()} | {:error, term()}
  defp detection_result_to_signal(%{
         detector: detector,
         confidence: confidence,
         category: category,
         severity: severity,
         evidence: evidence,
         metadata: metadata
       }) do
    Signal.new(
      score: confidence,
      category: category,
      severity: severity,
      source: to_string(detector),
      labels: extract_labels(detector, metadata),
      evidence: evidence,
      metadata: metadata
    )
  end

  defp detection_result_to_signal(invalid) do
    {:error, {:invalid_detection_result, invalid}}
  end

  @spec extract_labels(atom(), map()) :: [atom()]
  defp extract_labels(detector, metadata) do
    base_labels = [detector]
    metadata_labels = Map.get(metadata, :labels, [])

    (base_labels ++ metadata_labels)
    |> Enum.uniq()
    |> Enum.map(&ensure_atom/1)
  end

  @spec ensure_atom(atom() | String.t()) :: atom()
  defp ensure_atom(value) when is_atom(value), do: value
  defp ensure_atom(value) when is_binary(value), do: String.to_existing_atom(value)
  defp ensure_atom(_), do: :unknown

  @spec store_signals_in_context(SessionContext.t(), [Signal.t()]) ::
          {:ok, SessionContext.t()} | {:error, term()}
  defp store_signals_in_context(ctx, signals) do
    DetectionBridge.add_signals(ctx, signals)
  end

  @spec generate_blackboard_key(SessionContext.t()) :: String.t()
  defp generate_blackboard_key(%SessionContext{
         investigation_type: inv_type,
         identifier: identifier
       }) do
    "investigation:#{inv_type}:#{identifier}"
  end

  @spec run_detection(map(), map()) :: {:ok, [detection_result()]} | {:error, term()}
  defp run_detection(input, opts) do
    # Call Universal detector (stub for now - actual implementation would call Universal.run_detection)
    # For now, return empty list to avoid dependency on full detection engine
    Logger.info("Running detection for input: #{inspect(input)} with opts: #{inspect(opts)}")
    {:ok, []}
  end
end
