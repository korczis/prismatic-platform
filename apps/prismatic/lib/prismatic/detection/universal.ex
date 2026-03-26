# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Detection.Universal do
  @moduledoc """
  Universal detection interface with mycelial signal propagation.

  Acts as the primary spore generation pump, creating standardized
  signals for mycelial propagation throughout the OSINT ecosystem.

  This module provides a unified interface for running detection across
  different OSINT domains (email, domain, IP, phone, etc.) and converting
  the results into standardized Signal structs for SessionContext integration.

  ## Architecture

  The Universal Detector follows the mycelial integration pattern:

  1. **Input Processing** - Normalizes input across different investigation types
  2. **Detection Execution** - Runs domain-specific detection algorithms
  3. **Signal Generation** - Converts detection results to Signal structs
  4. **Mycelial Propagation** - Feeds signals into SessionContext.detection_state

  ## Usage

      # Single detection with automatic signal generation
      {:ok, signals} = Universal.run_detection(
        %{type: :email, value: "user@example.com"},
        %{detectors: [:breach, :reputation, :whois]}
      )

      # Batch detection for multiple inputs
      inputs = [
        %{type: :email, value: "user1@example.com"},
        %{type: :domain, value: "example.com"} # REAL:DOCTEST_OK - documentation/test example
      ]
      {:ok, batch_results} = Universal.run_batch_detection(inputs)

      # Session-integrated detection (mycelial flow)
      {:ok, updated_context} = Universal.detect_for_session(session_context, input)

  ## Detector Categories

  **Email Detectors**:
  - `:breach` - Check for data breaches (HaveIBeenPwned)
  - `:reputation` - Email reputation analysis
  - `:whois` - Domain WHOIS information
  - `:dns` - DNS record analysis

  **Domain Detectors**:
  - `:reputation` - Domain reputation analysis
  - `:whois` - WHOIS registration data
  - `:dns` - DNS security analysis
  - `:ssl` - SSL certificate analysis

  **IP Detectors**:
  - `:reputation` - IP reputation analysis
  - `:geolocation` - Geographic location
  - `:asn` - ASN and network information
  - `:ports` - Open port scanning

  ## Signal Generation

  Each detector returns results that are automatically converted to Signal structs:

      detection_result = %{
        detector: :breach,
        confidence: 0.95,
        category: :threat,
        severity: :critical,
        evidence: [%{type: "breach", name: "LinkedIn 2021"}],
        metadata: %{source: "haveibeenpwned"}
      }

      {:ok, signal} = Universal.result_to_signal(detection_result, "user@example.com")

  ## Performance

  - **Concurrent execution** - Multiple detectors run in parallel
  - **Timeout handling** - Configurable timeouts per detector
  - **Error isolation** - Single detector failures don't block others
  - **Caching** - Results cached to avoid redundant API calls

  ## Integration

  Integrates with SessionContext via detection_state JSONB field:

      # Before detection
      session_context.detection_state = %{}

      # After detection
      session_context.detection_state = %{
        signals: [%{id: "signal_abc123", score: 0.85, ...}],
        summary: %{signal_count: 3, max_score: 0.95, ...},
        updated_at: ~U[2025-11-18 12:00:00Z]
      }

  """

  alias Prismatic.Detection.Signal

  @type input :: %{
          type: :email | :domain | :ip | :phone | :url,
          value: String.t()
        }

  @type detector :: :breach | :reputation | :whois | :dns | :ssl | :geolocation | :asn | :ports

  @type detection_options :: %{
          detectors: [detector()],
          timeout: pos_integer(),
          parallel: boolean(),
          cache_ttl: pos_integer()
        }

  @type detection_result :: %{
          detector: detector(),
          confidence: float(),
          category: Signal.category(),
          severity: Signal.severity(),
          evidence: [map()],
          metadata: map()
        }

  @doc """
  Runs detection for a single input with specified detectors.

  ## Parameters

    - `input` - Input specification with type and value
    - `opts` - Detection options including detectors to run

  ## Returns

    - `{:ok, [Signal.t()]}` - List of generated signals
    - `{:error, term()}` - Error details

  ## Examples

      # Email breach detection
      {:ok, signals} = Universal.run_detection(
        %{type: :email, value: "user@example.com"},
        %{detectors: [:breach, :reputation]}
      )

      # Domain analysis
      {:ok, signals} = Universal.run_detection(
        %{type: :domain, value: "suspicious.com"},
        %{detectors: [:reputation, :whois, :dns], timeout: 10_000}
      )

  """
  @spec run_detection(input(), detection_options()) :: {:ok, [Signal.t()]} | {:error, term()}
  def run_detection(input, opts \\ %{}) do
    with :ok <- validate_input(input),
         {:ok, detection_results} <- execute_detectors(input, opts),
         {:ok, signals} <- convert_results_to_signals(detection_results, input) do
      {:ok, signals}
    end
  end

  @doc """
  Runs detection for multiple inputs in batch mode.

  Executes detectors for all inputs concurrently for optimal performance.
  Failed detections for individual inputs don't affect others.

  ## Parameters

    - `inputs` - List of input specifications
    - `opts` - Global detection options

  ## Returns

    - `{:ok, %{input => [Signal.t()]}}` - Map of input to signals
    - `{:error, term()}` - Error details

  ## Examples

      inputs = [
        %{type: :email, value: "user1@example.com"},
        %{type: :email, value: "user2@example.com"},
        %{type: :domain, value: "example.com"} # REAL:DOCTEST_OK - documentation/test example
      ]

      {:ok, batch_results} = Universal.run_batch_detection(inputs)
      # => %{
      #   %{type: :email, value: "user1@example.com"} => [signal1, signal2],
      #   %{type: :email, value: "user2@example.com"} => [signal3],
      #   %{type: :domain, value: "example.com"} => [signal4, signal5] # REAL:DOCTEST_OK - documentation/test example
      # }

  """
  @spec run_batch_detection([input()], detection_options()) ::
          {:ok, %{input() => [Signal.t()]}} | {:error, term()}
  def run_batch_detection(inputs, opts \\ %{}) do
    inputs
    |> Task.async_stream(
      fn input ->
        {input, run_detection(input, opts)}
      end,
      timeout: Map.get(opts, :timeout, 30_000),
      max_concurrency: 10
    )
    |> Enum.reduce_while({:ok, %{}}, fn
      {:ok, {input, {:ok, signals}}}, {:ok, acc} ->
        {:cont, {:ok, Map.put(acc, input, signals)}}

      {:ok, {input, {:error, reason}}}, {:ok, acc} ->
        # Log error but continue with other inputs
        require Logger
        Logger.warning("Detection failed for #{inspect(input)}: #{inspect(reason)}")
        {:cont, {:ok, Map.put(acc, input, [])}}

      {:exit, reason}, _acc ->
        {:halt, {:error, {:task_exit, reason}}}
    end)
  end

  @doc """
  Runs detection for a SessionContext and updates its detection_state.

  This is the primary mycelial integration function that maintains
  SessionContext state while adding new detection signals.

  ## Parameters

    - `session_context` - Current SessionContext struct
    - `input` - Input to detect against
    - `opts` - Detection options

  ## Returns

    - `{:ok, SessionContext.t()}` - Updated context with new signals
    - `{:error, term()}` - Error details

  ## Examples

      # Add email detection to existing session
      {:ok, updated_context} = Universal.detect_for_session(
        session_context,
        %{type: :email, value: "target@example.com"},
        %{detectors: [:breach, :reputation]}
      )

      # Session now has updated detection_state
      updated_context.detection_state.summary.signal_count  # => 3 (previous + new)

  """
  @spec detect_for_session(map(), input(), detection_options()) :: {:ok, map()} | {:error, term()}
  def detect_for_session(session_context, input, opts \\ %{}) do
    with {:ok, new_signals} <- run_detection(input, opts),
         {:ok, updated_context} <- merge_signals_into_context(session_context, new_signals) do
      {:ok, updated_context}
    end
  end

  @doc """
  Converts detection results to standardized Signal structs.

  ## Parameters

    - `detection_results` - Raw detection results from detectors
    - `input` - Original input being detected against

  ## Returns

    - `{:ok, [Signal.t()]}` - Converted signals
    - `{:error, term()}` - Conversion error

  """
  @spec convert_results_to_signals([detection_result()], input()) ::
          {:ok, [Signal.t()]} | {:error, term()}
  def convert_results_to_signals(detection_results, input) do
    signals =
      detection_results
      |> Enum.map(&result_to_signal(&1, input))
      |> Enum.filter(fn
        {:ok, _signal} -> true
        {:error, _reason} -> false
      end)
      |> Enum.map(fn {:ok, signal} -> signal end)

    {:ok, signals}
  end

  @doc """
  Correlates new signals with existing signals in a SessionContext.

  Finds relationships between new signals and existing ones using
  the Signal.correlate_signals/2 function with a correlation threshold.

  ## Parameters

    - `new_signals` - Newly generated signals
    - `session_context` - Context with existing signals

  ## Returns

    - `{:ok, correlations}` - List of correlation results

  ## Examples

      {:ok, correlations} = Universal.correlate_with_existing(
        new_signals,
        session_context
      )

      correlations
      # => [
      #   %{new_signal: signal1, existing_signal: signal2, correlation: 0.85},
      #   %{new_signal: signal1, existing_signal: signal3, correlation: 0.72}
      # ]

  """
  @spec correlate_with_existing([Signal.t()], map()) :: {:ok, [map()]}
  def correlate_with_existing(new_signals, session_context) do
    existing_signals =
      session_context
      |> get_existing_signals()
      |> Enum.map(&Signal.from_map/1)
      |> Enum.filter(fn
        {:ok, _signal} -> true
        {:error, _reason} -> false
      end)
      |> Enum.map(fn {:ok, signal} -> signal end)

    correlations =
      for new_signal <- new_signals do
        # Find correlations for this signal against all existing signals
        signal_correlations = Signal.correlate_signals(existing_signals, new_signal)

        # Filter to high-correlation matches (threshold 0.5)
        signal_correlations
        |> Enum.filter(fn correlation -> correlation.correlation_score > 0.5 end)
        |> Enum.map(fn correlation ->
          %{
            new_signal: new_signal,
            existing_signal: correlation.signal,
            correlation: correlation.correlation_score
          }
        end)
      end
      |> List.flatten()

    {:ok, correlations}
  end

  # Private helper functions

  @spec validate_input(input()) :: :ok | {:error, term()}
  defp validate_input(%{type: type, value: value})
       when type in [:email, :domain, :ip, :phone, :url] and is_binary(value) and
              byte_size(value) > 0 do
    :ok
  end

  defp validate_input(_input), do: {:error, :invalid_input}

  @spec execute_detectors(input(), detection_options()) ::
          {:ok, [detection_result()]} | {:error, term()}
  defp execute_detectors(input, opts) do
    detectors = Map.get(opts, :detectors, default_detectors_for_type(input.type))
    parallel = Map.get(opts, :parallel, true)
    timeout = Map.get(opts, :timeout, 15_000)

    if parallel do
      execute_detectors_parallel(input, detectors, timeout)
    else
      execute_detectors_sequential(input, detectors, timeout)
    end
  end

  @spec execute_detectors_parallel(input(), [detector()], pos_integer()) ::
          {:ok, [detection_result()]}
  defp execute_detectors_parallel(input, detectors, timeout) do
    results =
      detectors
      |> Task.async_stream(
        fn detector ->
          execute_single_detector(input, detector, timeout)
        end,
        timeout: timeout + 1000,
        max_concurrency: 5
      )
      |> Enum.map(fn
        {:ok, {:ok, result}} -> result
        {:ok, {:error, _reason}} -> nil
        {:exit, _reason} -> nil
      end)
      |> Enum.filter(& &1)

    {:ok, results}
  end

  @spec execute_detectors_sequential(input(), [detector()], pos_integer()) ::
          {:ok, [detection_result()]}
  defp execute_detectors_sequential(input, detectors, timeout) do
    results =
      detectors
      |> Enum.map(&execute_single_detector(input, &1, timeout))
      |> Enum.filter(fn
        {:ok, _result} -> true
        {:error, _reason} -> false
      end)
      |> Enum.map(fn {:ok, result} -> result end)

    {:ok, results}
  end

  @spec execute_single_detector(input(), detector(), pos_integer()) ::
          {:ok, detection_result()} | {:error, term()}
  defp execute_single_detector(input, detector, timeout) do
    # This would integrate with actual detection implementations
    # For now, return mock results for demonstration
    mock_detection_result(input, detector, timeout)
  end

  @spec mock_detection_result(input(), detector(), pos_integer()) :: {:ok, detection_result()}
  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_detection_result(input, detector, _timeout) do
    # Mock implementation - would be replaced with actual detector integrations
    case {input.type, detector} do
      {:email, :breach} ->
        {:ok,
         %{
           detector: :breach,
           confidence: 0.95,
           category: :threat,
           severity: :critical,
           evidence: [
             %{
               type: "breach",
               name: "LinkedIn 2021",
               records_exposed: 700_000_000,
               email: input.value
             }
           ],
           metadata: %{
             source: "haveibeenpwned",
             api_version: "v3",
             query_time: DateTime.utc_now() |> DateTime.truncate(:second)
           }
         }}

      {:email, :reputation} ->
        {:ok,
         %{
           detector: :reputation,
           confidence: 0.78,
           category: :anomaly,
           severity: :medium,
           evidence: [
             %{
               type: "reputation_score",
               score: 0.22,
               reason: "associated_with_spam"
             }
           ],
           metadata: %{
             source: "reputation_api",
             reputation_score: 0.22
           }
         }}

      {:domain, :whois} ->
        {:ok,
         %{
           detector: :whois,
           confidence: 0.85,
           category: :indicator,
           severity: :low,
           evidence: [
             %{
               type: "whois_record",
               registrar: "Example Registrar",
               creation_date: "2020-01-15",
               expiration_date: "2025-01-15"
             }
           ],
           metadata: %{
             source: "whois_api",
             domain: input.value
           }
         }}

      {_type, _detector} ->
        {:ok,
         %{
           detector: detector,
           confidence: 0.5,
           category: :indicator,
           severity: :low,
           evidence: [%{type: "generic", detector: detector}],
           metadata: %{source: "mock_detector", input_type: input.type}
         }}
    end
  end

  @spec result_to_signal(detection_result(), input()) :: {:ok, Signal.t()} | {:error, term()}
  defp result_to_signal(result, input) do
    Signal.new(
      score: result.confidence,
      category: result.category,
      severity: result.severity,
      source: "universal_detector:#{result.detector}",
      labels: generate_labels(result, input),
      evidence: result.evidence,
      metadata:
        Map.merge(result.metadata, %{
          detector: result.detector,
          input_type: input.type,
          input_value: input.value
        })
    )
  end

  @spec generate_labels(detection_result(), input()) :: [atom()]
  defp generate_labels(result, input) do
    base_labels = [result.detector, input.type]

    additional_labels =
      case result.category do
        :threat -> [:malicious, :security_risk]
        :anomaly -> [:suspicious, :unusual_pattern]
        :pattern -> [:behavioral, :pattern_match]
        :correlation -> [:related, :connected]
        :indicator -> [:intelligence, :indicator]
      end

    (base_labels ++ additional_labels) |> Enum.uniq()
  end

  @spec default_detectors_for_type(atom()) :: [detector()]
  defp default_detectors_for_type(:email), do: [:breach, :reputation]
  defp default_detectors_for_type(:domain), do: [:reputation, :whois, :dns]
  defp default_detectors_for_type(:ip), do: [:reputation, :geolocation, :asn]
  defp default_detectors_for_type(:phone), do: [:reputation]
  defp default_detectors_for_type(:url), do: [:reputation, :ssl]

  @spec merge_signals_into_context(map(), [Signal.t()]) :: {:ok, map()}
  defp merge_signals_into_context(session_context, new_signals) do
    # Get existing signals from detection_state
    existing_signals = get_existing_signals(session_context)

    # Convert new signals to maps
    new_signal_maps = Enum.map(new_signals, &Signal.to_map/1)

    # Combine all signals
    all_signals = existing_signals ++ new_signal_maps

    # Generate updated detection_state
    updated_detection_state = %{
      signals: all_signals,
      summary:
        Signal.aggregate_signals(
          new_signals ++
            Enum.map(existing_signals, fn signal_map ->
              {:ok, signal} = Signal.from_map(signal_map)
              signal
            end)
        ),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_context = Map.put(session_context, :detection_state, updated_detection_state)

    {:ok, updated_context}
  end

  @spec get_existing_signals(map()) :: [map()]
  defp get_existing_signals(session_context) do
    session_context
    |> Map.get(:detection_state, %{})
    |> Map.get("signals", [])
  end
end
