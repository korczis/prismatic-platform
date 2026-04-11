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
  alias Prismatic.SessionContext.DetectionBridge
  alias Prismatic.SignalBlackboard
  alias Prismatic.{Detection.Signal, SessionContext}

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
         signals_processed: Enum.count(signals),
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
         signals_generated: Enum.count(signals),
         signals_stored: Enum.count(signals),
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
  def ingest_to_blackboard(ctx, signals) when is_list(signals) do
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
  defp generate_blackboard_key(%{
         investigation_type: inv_type,
         identifier: identifier
       }) do
    "investigation:#{inv_type}:#{identifier}"
  end

  @spec run_detection(map(), map()) :: {:ok, [detection_result()]} | {:error, term()}
  defp run_detection(input, opts) do
    start_time = System.monotonic_time(:millisecond)
    Logger.info("Running detection for input: #{inspect(input)} with opts: #{inspect(opts)}")

    result =
      case Code.ensure_loaded(Prismatic.Detection.Universal) do
        {:module, _} ->
          # Universal detector available - use production implementation
          run_universal_detection(input, opts)

        {:error, :nofile} ->
          # Universal module not available, use fallback detection
          Logger.warning("Universal detector not available, using fallback implementation")
          run_fallback_detection(input, opts, start_time)
      end

    case result do
      {:ok, signals} ->
        processing_time = System.monotonic_time(:millisecond) - start_time

        Logger.info(
          "Detection completed in #{processing_time}ms, generated #{Enum.count(signals)} signals"
        )

        {:ok, convert_signals_to_detection_results(signals)}

      {:error, reason} = error ->
        Logger.error("Detection failed: #{inspect(reason)}")
        error
    end
  end

  @spec run_universal_detection(map(), map()) :: {:ok, [Signal.t()]} | {:error, term()}
  defp run_universal_detection(input, opts) do
    # Convert opts map to Universal detection options format
    detection_opts =
      opts
      |> Map.take([:detectors, :timeout, :parallel, :cache_ttl])
      |> Map.put_new(:timeout, 15_000)
      |> Map.put_new(:parallel, true)

    Prismatic.Detection.Universal.run_detection(input, detection_opts)
  end

  @spec run_fallback_detection(map(), map(), integer()) ::
          {:ok, [Signal.t()]} | {:error, term()}
  defp run_fallback_detection(input, _opts, start_time) do
    # Validate input before processing
    with :ok <- validate_fallback_input(input) do
      signals = analyze_input_patterns(input, start_time)
      {:ok, signals}
    end
  end

  @spec validate_fallback_input(map()) :: :ok | {:error, term()}
  defp validate_fallback_input(%{type: type, value: value})
       when type in [:email, :domain, :ip, :phone, :url] and is_binary(value) and
              byte_size(value) > 0 do
    :ok
  end

  defp validate_fallback_input(%{type: type, value: value})
       when is_binary(value) and byte_size(value) > 0 do
    # Accept unknown types with a warning
    Logger.warning("Unknown input type: #{inspect(type)}, proceeding with generic analysis")
    :ok
  end

  defp validate_fallback_input(nil), do: {:error, :nil_input}
  defp validate_fallback_input(%{value: nil}), do: {:error, :nil_value}
  defp validate_fallback_input(%{value: ""}), do: {:error, :empty_value}
  defp validate_fallback_input(_), do: {:error, :invalid_input_format}

  @spec analyze_input_patterns(map(), integer()) :: [Signal.t()]
  defp analyze_input_patterns(%{type: type, value: value} = input, start_time) do
    indicators = detect_indicators(type, value)
    processing_time = System.monotonic_time(:millisecond) - start_time

    indicators
    |> Enum.map(fn indicator ->
      create_signal_from_indicator(indicator, input, processing_time)
    end)
    |> Enum.filter(fn
      {:ok, _signal} -> true
      {:error, _} -> false
    end)
    |> Enum.map(fn {:ok, signal} -> signal end)
  end

  defp analyze_input_patterns(input, start_time) when is_map(input) do
    # Handle inputs without explicit type field
    value = Map.get(input, :value) || Map.get(input, "value")
    inferred_type = infer_input_type(value)
    analyze_input_patterns(%{type: inferred_type, value: value}, start_time)
  end

  @spec detect_indicators(atom(), String.t()) :: [map()]
  defp detect_indicators(:ip, value) do
    indicators = []

    # Check for malicious IP patterns
    indicators =
      if suspicious_ip?(value) do
        [
          %{
            type: :ip,
            value: value,
            risk_score: 0.75,
            classification: "suspicious_ip",
            rule: "ip_reputation_check"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for private/reserved IP ranges
    indicators =
      if private_ip?(value) do
        [
          %{
            type: :ip,
            value: value,
            risk_score: 0.3,
            classification: "private_ip",
            rule: "private_range_detection"
          }
          | indicators
        ]
      else
        indicators
      end

    # Return clean indicator if no issues found
    if Enum.empty?(indicators) do
      [
        %{
          type: :ip,
          value: value,
          risk_score: 0.1,
          classification: "clean",
          rule: "no_indicators_found"
        }
      ]
    else
      indicators
    end
  end

  defp detect_indicators(:domain, value) do
    indicators = []

    # Check for DGA-like patterns (domain generation algorithm)
    indicators =
      if dga_pattern?(value) do
        [
          %{
            type: :domain,
            value: value,
            risk_score: 0.85,
            classification: "potential_dga",
            rule: "dga_pattern_detection"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for suspicious TLDs
    indicators =
      if suspicious_tld?(value) do
        [
          %{
            type: :domain,
            value: value,
            risk_score: 0.6,
            classification: "suspicious_tld",
            rule: "tld_reputation_check"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for phishing patterns
    indicators =
      if phishing_pattern?(value) do
        [
          %{
            type: :domain,
            value: value,
            risk_score: 0.9,
            classification: "potential_phishing",
            rule: "phishing_pattern_detection"
          }
          | indicators
        ]
      else
        indicators
      end

    if Enum.empty?(indicators) do
      [
        %{
          type: :domain,
          value: value,
          risk_score: 0.1,
          classification: "clean",
          rule: "no_indicators_found"
        }
      ]
    else
      indicators
    end
  end

  defp detect_indicators(:email, value) do
    indicators = []

    # Extract domain from email
    domain =
      case String.split(value, "@") do
        [_local, domain_part] -> domain_part
        _ -> nil
      end

    # Check for disposable email providers
    indicators =
      if disposable_email?(domain) do
        [
          %{
            type: :email,
            value: value,
            risk_score: 0.65,
            classification: "disposable_email",
            rule: "disposable_provider_check"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for suspicious email patterns
    indicators =
      if suspicious_email_pattern?(value) do
        [
          %{
            type: :email,
            value: value,
            risk_score: 0.55,
            classification: "suspicious_pattern",
            rule: "email_pattern_analysis"
          }
          | indicators
        ]
      else
        indicators
      end

    if Enum.empty?(indicators) do
      [
        %{
          type: :email,
          value: value,
          risk_score: 0.1,
          classification: "clean",
          rule: "no_indicators_found"
        }
      ]
    else
      indicators
    end
  end

  defp detect_indicators(:hash, value) do
    hash_type = identify_hash_type(value)

    [
      %{
        type: :hash,
        value: value,
        risk_score: 0.5,
        classification: hash_type,
        rule: "hash_identification"
      }
    ]
  end

  defp detect_indicators(:url, value) do
    indicators = []

    # Check for suspicious URL patterns
    indicators =
      if suspicious_url_pattern?(value) do
        [
          %{
            type: :url,
            value: value,
            risk_score: 0.7,
            classification: "suspicious_url",
            rule: "url_pattern_analysis"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for encoded payloads
    indicators =
      if encoded_payload?(value) do
        [
          %{
            type: :url,
            value: value,
            risk_score: 0.8,
            classification: "encoded_payload",
            rule: "payload_detection"
          }
          | indicators
        ]
      else
        indicators
      end

    if Enum.empty?(indicators) do
      [
        %{
          type: :url,
          value: value,
          risk_score: 0.1,
          classification: "clean",
          rule: "no_indicators_found"
        }
      ]
    else
      indicators
    end
  end

  defp detect_indicators(:phone, value) do
    [
      %{
        type: :phone,
        value: value,
        risk_score: 0.2,
        classification: "phone_number",
        rule: "basic_validation"
      }
    ]
  end

  defp detect_indicators(_type, value) do
    # Generic indicator for unknown types
    [
      %{
        type: :unknown,
        value: value,
        risk_score: 0.3,
        classification: "unknown_type",
        rule: "generic_analysis"
      }
    ]
  end

  @spec create_signal_from_indicator(map(), map(), integer()) ::
          {:ok, Signal.t()} | {:error, term()}
  defp create_signal_from_indicator(indicator, input, processing_time) do
    {verdict, severity} = classify_risk(indicator.risk_score)

    Signal.new(
      score: indicator.risk_score,
      category: verdict_to_category(verdict),
      severity: severity,
      source: "fallback_detector",
      labels: generate_indicator_labels(indicator, input),
      evidence: [
        %{
          type: to_string(indicator.type),
          value: indicator.value,
          classification: indicator.classification,
          rule_matched: indicator.rule
        }
      ],
      metadata: %{
        detection_engine: "fallback",
        rules_matched: [indicator.rule],
        processing_time_ms: processing_time,
        input_type: Map.get(input, :type) || :unknown,
        risk_score: indicator.risk_score,
        verdict: verdict
      }
    )
  end

  @spec classify_risk(float()) :: {:malicious | :suspicious | :clean, Signal.severity()}
  defp classify_risk(risk_score) when risk_score >= 0.8, do: {:malicious, :critical}
  defp classify_risk(risk_score) when risk_score >= 0.6, do: {:suspicious, :high}
  defp classify_risk(risk_score) when risk_score >= 0.4, do: {:suspicious, :medium}
  defp classify_risk(_risk_score), do: {:clean, :low}

  @spec verdict_to_category(:malicious | :suspicious | :clean) :: Signal.category()
  defp verdict_to_category(:malicious), do: :threat
  defp verdict_to_category(:suspicious), do: :anomaly
  defp verdict_to_category(:clean), do: :indicator

  # Memory Safety: Known classification values for signal processing
  @known_classifications ~w(malware phishing spam benign suspicious unknown threat anomaly clean)a

  # Memory Safety: Known input types for signal processing
  @known_input_types ~w(email ip hash url phone domain file network process registry unknown unknown_input)a

  @spec generate_indicator_labels(map(), map()) :: [atom()]
  defp generate_indicator_labels(indicator, input) do
    base_labels = [
      indicator.type,
      safe_classification_atom(indicator.classification)
    ]

    type_label =
      case Map.get(input, :type) do
        nil -> :unknown_input
        type when is_atom(type) -> type
        type when is_binary(type) -> safe_input_type_atom(type)
      end

    ([type_label, :fallback_detection] ++ base_labels)
    |> Enum.uniq()
    |> Enum.filter(&is_atom/1)
  end

  # Memory Safety: Convert classification string to atom using whitelist
  @spec safe_classification_atom(String.t() | atom()) :: atom()
  defp safe_classification_atom(classification) when is_atom(classification), do: classification

  defp safe_classification_atom(classification) when is_binary(classification) do
    normalized = classification |> String.downcase() |> String.to_existing_atom()
    if normalized in @known_classifications, do: normalized, else: :unknown
  rescue
    ArgumentError -> :unknown
  end

  # Memory Safety: Convert input type string to atom using whitelist
  @spec safe_input_type_atom(String.t()) :: atom()
  defp safe_input_type_atom(type) when is_binary(type) do
    normalized = type |> String.downcase() |> String.to_existing_atom()
    if normalized in @known_input_types, do: normalized, else: :unknown
  rescue
    ArgumentError -> :unknown
  end

  @spec convert_signals_to_detection_results([Signal.t()]) :: [detection_result()]
  defp convert_signals_to_detection_results(signals) do
    Enum.map(signals, fn signal ->
      %{
        detector: extract_detector_name(signal.source),
        confidence: signal.score,
        category: signal.category,
        severity: signal.severity,
        evidence: signal.evidence,
        metadata: signal.metadata
      }
    end)
  end

  # Memory Safety: Known detector names for signal processing
  @known_detectors ~w(yara clamav virustotal hybrid_analysis osint_processor fallback signature heuristic behavioral sandbox unknown)a

  @spec extract_detector_name(String.t()) :: atom()
  defp extract_detector_name(source) do
    case String.split(source, ":") do
      [_prefix, detector_name] -> safe_detector_atom(detector_name)
      _ -> :unknown
    end
  rescue
    ArgumentError -> :unknown
  end

  # Memory Safety: Convert detector name string to atom using whitelist
  @spec safe_detector_atom(String.t()) :: atom()
  defp safe_detector_atom(name) when is_binary(name) do
    normalized = name |> String.downcase() |> String.to_existing_atom()
    if normalized in @known_detectors, do: normalized, else: :unknown
  rescue
    ArgumentError -> :unknown
  end

  @spec infer_input_type(String.t() | nil) :: atom()
  defp infer_input_type(nil), do: :unknown
  defp infer_input_type(""), do: :unknown

  defp infer_input_type(value) when is_binary(value) do
    cond do
      String.contains?(value, "@") and String.contains?(value, ".") -> :email
      String.match?(value, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) -> :ip
      String.match?(value, ~r/^[a-fA-F0-9]{32,64}$/) -> :hash
      String.starts_with?(value, "http://") or String.starts_with?(value, "https://") -> :url
      String.match?(value, ~r/^[\+]?[\d\s\-\(\)]+$/) and String.length(value) >= 7 -> :phone
      String.contains?(value, ".") -> :domain
      true -> :unknown
    end
  end

  # Pattern detection helper functions

  @spec suspicious_ip?(String.t()) :: boolean()
  defp suspicious_ip?(ip) do
    # Check against known suspicious patterns
    # In production, this would integrate with threat intelligence feeds
    suspicious_prefixes = ["185.220.", "45.33.", "91.121.", "198.51.100."]
    Enum.any?(suspicious_prefixes, &String.starts_with?(ip, &1))
  end

  @spec private_ip?(String.t()) :: boolean()
  defp private_ip?(ip) do
    cond do
      String.starts_with?(ip, "10.") -> true
      String.starts_with?(ip, "192.168.") -> true
      String.starts_with?(ip, "172.16.") -> true
      String.starts_with?(ip, "172.17.") -> true
      String.starts_with?(ip, "172.18.") -> true
      String.starts_with?(ip, "172.19.") -> true
      String.starts_with?(ip, "172.2") -> true
      String.starts_with?(ip, "172.30.") -> true
      String.starts_with?(ip, "172.31.") -> true
      String.starts_with?(ip, "127.") -> true
      true -> false
    end
  end

  @spec dga_pattern?(String.t()) :: boolean()
  defp dga_pattern?(domain) do
    # Check for DGA-like characteristics
    # High consonant ratio, excessive length, random-looking patterns
    domain_without_tld =
      domain
      |> String.downcase()
      |> String.split(".")
      |> List.first() || ""

    consonants = String.replace(domain_without_tld, ~r/[aeiou0-9\-]/, "")
    vowels = String.replace(domain_without_tld, ~r/[^aeiou]/, "")

    consonant_ratio =
      if domain_without_tld != "" do
        String.length(consonants) / String.length(domain_without_tld)
      else
        0.0
      end

    # DGA domains often have high consonant ratios and few vowels
    String.length(domain_without_tld) > 12 and consonant_ratio > 0.7 and
      String.length(vowels) < 3
  end

  @spec suspicious_tld?(String.t()) :: boolean()
  defp suspicious_tld?(domain) do
    suspicious_tlds = [".tk", ".ml", ".ga", ".cf", ".gq", ".xyz", ".top", ".work", ".click"]
    domain_lower = String.downcase(domain)
    Enum.any?(suspicious_tlds, &String.ends_with?(domain_lower, &1))
  end

  @spec phishing_pattern?(String.t()) :: boolean()
  defp phishing_pattern?(domain) do
    # Check for brand impersonation patterns
    phishing_keywords = [
      "login",
      "signin",
      "secure",
      "account",
      "verify",
      "update",
      "confirm",
      "banking",
      "paypal",
      "microsoft",
      "apple",
      "google"
    ]

    domain_lower = String.downcase(domain)

    # Check for multiple hyphens or suspicious keyword combinations
    has_keyword = Enum.any?(phishing_keywords, &String.contains?(domain_lower, &1))
    has_many_hyphens = String.split(domain, "-") |> Enum.count() > 3
    has_suspicious_numbers = String.match?(domain_lower, ~r/[a-z]+\d{2,}[a-z]+/)

    (has_keyword and has_many_hyphens) or has_suspicious_numbers
  end

  @spec disposable_email?(String.t() | nil) :: boolean()
  defp disposable_email?(nil), do: false

  defp disposable_email?(domain) do
    disposable_domains = [
      "tempmail.com",
      "guerrillamail.com",
      "10minutemail.com",
      "throwaway.email",
      "mailinator.com",
      "temp-mail.org",
      "fakeinbox.com",
      "yopmail.com",
      "trashmail.com",
      "sharklasers.com"
    ]

    domain_lower = String.downcase(domain)
    Enum.member?(disposable_domains, domain_lower)
  end

  @spec suspicious_email_pattern?(String.t()) :: boolean()
  defp suspicious_email_pattern?(email) do
    email_lower = String.downcase(email)

    # Check for suspicious patterns
    has_many_numbers = String.match?(email_lower, ~r/\d{5,}/)
    has_random_chars = String.match?(email_lower, ~r/[a-z]{2}\d{2}[a-z]{2}\d{2}/)
    too_long_local_part = String.split(email, "@") |> List.first() |> String.length() > 64

    has_many_numbers or has_random_chars or too_long_local_part
  end

  @spec identify_hash_type(String.t()) :: String.t()
  defp identify_hash_type(hash) do
    case String.length(hash) do
      32 -> "md5"
      40 -> "sha1"
      64 -> "sha256"
      128 -> "sha512"
      _ -> "unknown_hash"
    end
  end

  @spec suspicious_url_pattern?(String.t()) :: boolean()
  defp suspicious_url_pattern?(url) do
    url_lower = String.downcase(url)

    # Check for suspicious URL patterns
    has_ip_address = String.match?(url_lower, ~r/https?:\/\/\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}/)
    has_suspicious_port = String.match?(url_lower, ~r/:\d{4,5}\//)
    has_encoded_chars = String.contains?(url_lower, "%3c") or String.contains?(url_lower, "%3e")
    has_double_extension = String.match?(url_lower, ~r/\.(php|asp|jsp)\.[a-z]{2,4}$/)

    has_ip_address or has_suspicious_port or has_encoded_chars or has_double_extension
  end

  @spec encoded_payload?(String.t()) :: boolean()
  defp encoded_payload?(url) do
    # Check for potential encoded payloads in URL
    has_base64 = String.match?(url, ~r/[A-Za-z0-9+\/]{20,}={0,2}/)

    has_script_tag =
      String.contains?(String.downcase(url), "script") or
        String.contains?(url, "%3Cscript")

    has_sql_injection =
      String.contains?(String.downcase(url), "union") and
        String.contains?(String.downcase(url), "select")

    has_base64 or has_script_tag or has_sql_injection
  end
end
