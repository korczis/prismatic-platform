defmodule PrismaticManipulation.Detection.Engine do
  @moduledoc """
  Core detection engine for manipulation patterns.

  Provides real-time and batch detection capabilities using:
  - Rule-based detection
  - Heuristic analysis
  - Pattern matching
  - Hybrid approaches

  ## Architecture

  The engine operates in multiple modes:

  1. **Real-time**: Single content item, low latency
  2. **Batch**: Multiple items, optimized throughput
  3. **Stream**: Continuous processing with back-pressure

  ## Detection Pipeline

      Content
         │
         ▼
      ┌───────────────┐
      │ Preprocessing │
      └───────┬───────┘
              │
      ┌───────▼───────┐
      │ Rule Matching │
      └───────┬───────┘
              │
      ┌───────▼───────┐
      │  Heuristics   │
      └───────┬───────┘
              │
      ┌───────▼───────┐
      │  Aggregation  │
      └───────┬───────┘
              │
         Detection
          Result

  """

  use GenServer
  require Logger

  alias PrismaticManipulation.Core.{Taxonomy, Technique}

  @type detection_result :: %{
          detected: boolean(),
          confidence: float(),
          uncertainty: float(),
          primary_technique: Technique.t() | nil,
          technique_matches: [map()],
          pattern_matches: [map()],
          evidence: map(),
          recommendations: [String.t()],
          timestamp: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the detection engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Detect manipulation in content.

  ## Options

  - `:categories` - Categories to check (default: all)
  - `:min_confidence` - Minimum confidence threshold (default: 0.5)
  - `:include_evidence` - Include detailed evidence (default: true)
  - `:timeout` - Detection timeout (default: 5000ms)

  ## Examples

      {:ok, result} = Engine.detect("Buy now! Limited time!")

  """
  @spec detect(content :: term(), opts :: keyword()) ::
          {:ok, detection_result()} | {:error, term()}
  def detect(content, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)

    try do
      GenServer.call(__MODULE__, {:detect, content, opts}, timeout)
    catch
      :exit, {:timeout, _} ->
        {:error, :timeout}
    end
  end

  @doc """
  Detect manipulation in a batch of content items.
  """
  @spec detect_batch(contents :: [term()], opts :: keyword()) ::
          {:ok, [detection_result()]} | {:error, term()}
  def detect_batch(contents, opts \\ []) do
    max_concurrency = Keyword.get(opts, :max_concurrency, System.schedulers_online() * 2)
    timeout = Keyword.get(opts, :timeout, 5000)

    results =
      contents
      |> Task.async_stream(
        fn content -> detect(content, opts) end,
        max_concurrency: max_concurrency,
        timeout: timeout,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, {:ok, result}} -> result
        {:ok, {:error, reason}} -> {:error, reason}
        {:exit, :timeout} -> {:error, :timeout}
        {:exit, reason} -> {:error, reason}
      end)

    {:ok, results}
  end

  @doc """
  Stream-based detection for continuous content.
  """
  @spec detect_stream(stream :: Enumerable.t(), opts :: keyword()) :: Enumerable.t()
  def detect_stream(stream, opts \\ []) do
    chunk_size = Keyword.get(opts, :chunk_size, 10)

    stream
    |> Stream.chunk_every(chunk_size)
    |> Stream.flat_map(fn chunk ->
      case detect_batch(chunk, opts) do
        {:ok, results} -> results
        {:error, _} -> []
      end
    end)
  end

  @doc """
  Get engine health status.
  """
  @spec health() :: map()
  def health do
    GenServer.call(__MODULE__, :health)
  end

  @doc """
  Get detection statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[Detection.Engine] Initializing detection engine")

    # Load techniques from taxonomy
    techniques = Taxonomy.list_techniques()

    state = %{
      started_at: DateTime.utc_now(),
      techniques: techniques,
      total_detections: 0,
      positive_detections: 0,
      total_latency_ms: 0,
      opts: opts
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:detect, content, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result = perform_detection(content, opts, state)

    latency = System.monotonic_time(:millisecond) - start_time

    # Update stats
    new_state = %{
      state
      | total_detections: state.total_detections + 1,
        positive_detections:
          if(result.detected, do: state.positive_detections + 1, else: state.positive_detections),
        total_latency_ms: state.total_latency_ms + latency
    }

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:health, _from, state) do
    health = %{
      status: :healthy,
      techniques_loaded: length(state.techniques),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      timestamp: DateTime.utc_now()
    }

    {:reply, health, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    avg_latency =
      if state.total_detections > 0 do
        state.total_latency_ms / state.total_detections
      else
        0.0
      end

    stats = %{
      total: state.total_detections,
      positive: state.positive_detections,
      negative: state.total_detections - state.positive_detections,
      detection_rate:
        if state.total_detections > 0 do
          state.positive_detections / state.total_detections
        else
          0.0
        end,
      avg_latency_ms: avg_latency,
      rate_per_minute: calculate_rate(state),
      avg_confidence: 0.0,  # Would track this in a real implementation
      started_at: state.started_at
    }

    {:reply, stats, state}
  end

  # ============================================================================
  # Detection Implementation
  # ============================================================================

  defp perform_detection(content, opts, state) do
    categories = Keyword.get(opts, :categories)
    min_confidence = Keyword.get(opts, :min_confidence, 0.5)
    include_evidence = Keyword.get(opts, :include_evidence, true)

    # Filter techniques by category if specified
    techniques =
      if categories do
        Enum.filter(state.techniques, &(&1.category in categories))
      else
        state.techniques
      end

    # Preprocess content
    processed_content = preprocess_content(content)

    # Run detection across all techniques
    matches =
      techniques
      |> Enum.map(fn technique ->
        check_technique(technique, processed_content)
      end)
      |> Enum.filter(fn match -> match.confidence >= min_confidence end)
      |> Enum.sort_by(& &1.confidence, :desc)

    # Build result
    build_detection_result(matches, include_evidence)
  end

  defp preprocess_content(content) when is_binary(content) do
    %{
      raw: content,
      lowercase: String.downcase(content),
      words: String.split(content, ~r/\s+/),
      word_count: length(String.split(content, ~r/\s+/)),
      char_count: String.length(content)
    }
  end

  defp preprocess_content(content) when is_map(content) do
    text = Map.get(content, :text, Map.get(content, "text", ""))
    preprocess_content(text)
  end

  defp preprocess_content(content) do
    preprocess_content(inspect(content))
  end

  defp check_technique(technique, processed_content) do
    # Check for technique-specific patterns
    {confidence, evidence} =
      case technique.category do
        :cognitive -> check_cognitive_patterns(technique, processed_content)
        :emotional -> check_emotional_patterns(technique, processed_content)
        :social -> check_social_patterns(technique, processed_content)
        :informational -> check_informational_patterns(technique, processed_content)
        :technical -> check_technical_patterns(technique, processed_content)
        _ -> {0.0, %{}}
      end

    %{
      technique: technique,
      confidence: confidence,
      evidence: evidence,
      category: technique.category,
      subcategory: technique.subcategory
    }
  end

  # Pattern checking for each category

  defp check_cognitive_patterns(technique, processed) do
    patterns = cognitive_patterns(technique.subcategory)
    check_patterns(patterns, processed)
  end

  defp check_emotional_patterns(technique, processed) do
    patterns = emotional_patterns(technique.subcategory)
    check_patterns(patterns, processed)
  end

  defp check_social_patterns(technique, processed) do
    patterns = social_patterns(technique.subcategory)
    check_patterns(patterns, processed)
  end

  defp check_informational_patterns(technique, processed) do
    patterns = informational_patterns(technique.subcategory)
    check_patterns(patterns, processed)
  end

  defp check_technical_patterns(technique, processed) do
    patterns = technical_patterns(technique.subcategory)
    check_patterns(patterns, processed)
  end

  defp check_patterns(patterns, processed) do
    matches =
      patterns
      |> Enum.map(fn {pattern, weight} ->
        if Regex.match?(pattern, processed.lowercase) do
          {weight, Regex.run(pattern, processed.lowercase, return: :index)}
        else
          {0.0, nil}
        end
      end)
      |> Enum.filter(fn {weight, _} -> weight > 0 end)

    if Enum.empty?(matches) do
      {0.0, %{}}
    else
      total_weight = matches |> Enum.map(&elem(&1, 0)) |> Enum.sum()
      max_weight = length(patterns) * 1.0  # Maximum possible weight

      confidence = min(total_weight / max_weight, 1.0)
      evidence = %{
        pattern_matches: length(matches),
        patterns_checked: length(patterns)
      }

      {confidence, evidence}
    end
  end

  # Pattern definitions for each category

  defp cognitive_patterns(:anchoring) do
    [
      {~r/originally\s+\$?\d+/i, 0.6},
      {~r/was\s+\$?\d+/i, 0.5},
      {~r/compare\s+at\s+\$?\d+/i, 0.7},
      {~r/retail\s+value/i, 0.5},
      {~r/save\s+\$?\d+/i, 0.4}
    ]
  end

  defp cognitive_patterns(:scarcity) do
    [
      {~r/limited\s+time/i, 0.7},
      {~r/only\s+\d+\s+left/i, 0.8},
      {~r/while\s+supplies\s+last/i, 0.7},
      {~r/hurry/i, 0.5},
      {~r/running\s+out/i, 0.6},
      {~r/last\s+chance/i, 0.7},
      {~r/don't\s+miss/i, 0.5}
    ]
  end

  defp cognitive_patterns(:overload) do
    [
      {~r/(\w+\s+){50,}/i, 0.5},  # Very long content
      {~r/and\s+also\s+and/i, 0.4}
    ]
  end

  defp cognitive_patterns(_), do: []

  defp emotional_patterns(:fear) do
    [
      {~r/warning|danger|risk|threat/i, 0.6},
      {~r/you\s+could\s+lose/i, 0.7},
      {~r/don't\s+let\s+.*happen/i, 0.6},
      {~r/protect\s+your/i, 0.4},
      {~r/before\s+it's\s+too\s+late/i, 0.8}
    ]
  end

  defp emotional_patterns(:urgency) do
    [
      {~r/act\s+now/i, 0.8},
      {~r/limited\s+time/i, 0.7},
      {~r/expires?\s+(today|soon|tomorrow)/i, 0.8},
      {~r/hurry/i, 0.6},
      {~r/don't\s+wait/i, 0.6},
      {~r/time\s+is\s+running\s+out/i, 0.9},
      {~r/only\s+\d+\s+(hours?|minutes?)\s+left/i, 0.8}
    ]
  end

  defp emotional_patterns(:trust) do
    [
      {~r/trust\s+me/i, 0.5},
      {~r/believe\s+me/i, 0.5},
      {~r/I\s+wouldn't\s+lie/i, 0.7}
    ]
  end

  defp emotional_patterns(:reciprocity) do
    [
      {~r/free\s+gift/i, 0.6},
      {~r/complimentary/i, 0.4},
      {~r/no\s+strings\s+attached/i, 0.5},
      {~r/as\s+a\s+thank\s+you/i, 0.5}
    ]
  end

  defp emotional_patterns(:authority) do
    [
      {~r/experts?\s+(say|agree|recommend)/i, 0.6},
      {~r/scientists?\s+(say|agree|found)/i, 0.6},
      {~r/studies?\s+show/i, 0.5},
      {~r/according\s+to\s+.*expert/i, 0.5},
      {~r/doctor\s+recommended/i, 0.5}
    ]
  end

  defp emotional_patterns(_), do: []

  defp social_patterns(:social_proof) do
    [
      {~r/everyone\s+(is|loves|wants)/i, 0.6},
      {~r/millions?\s+of\s+people/i, 0.5},
      {~r/join\s+\d+\s+(others|customers|users)/i, 0.7},
      {~r/best\s+seller/i, 0.4},
      {~r/most\s+popular/i, 0.4}
    ]
  end

  defp social_patterns(:consensus) do
    [
      {~r/everyone\s+agrees/i, 0.7},
      {~r/nobody\s+disagrees/i, 0.6},
      {~r/it's\s+common\s+knowledge/i, 0.5}
    ]
  end

  defp social_patterns(:polarization) do
    [
      {~r/us\s+vs\s+them/i, 0.8},
      {~r/the\s+enemy/i, 0.6},
      {~r/those\s+people/i, 0.4},
      {~r/wake\s+up/i, 0.5}
    ]
  end

  defp social_patterns(_), do: []

  defp informational_patterns(:disinformation) do
    [
      {~r/they\s+don't\s+want\s+you\s+to\s+know/i, 0.8},
      {~r/secret(ly)?\s+(revealed|exposed)/i, 0.6},
      {~r/mainstream\s+media\s+(won't|refuses)/i, 0.7},
      {~r/cover(\-)?up/i, 0.5}
    ]
  end

  defp informational_patterns(:gaslighting) do
    [
      {~r/you('re)?\s+(just\s+)?(imagining|crazy|paranoid)/i, 0.8},
      {~r/that\s+never\s+happened/i, 0.7},
      {~r/you('re)?\s+remembering\s+(it\s+)?wrong/i, 0.8}
    ]
  end

  defp informational_patterns(_), do: []

  defp technical_patterns(:dark_patterns) do
    [
      {~r/unsubscribe.{0,20}(call|mail|fax)/i, 0.7},  # Hard to unsubscribe
      {~r/pre-?checked/i, 0.6}
    ]
  end

  defp technical_patterns(_), do: []

  # Result building

  defp build_detection_result(matches, include_evidence) do
    detected = length(matches) > 0

    {confidence, uncertainty} =
      if detected do
        primary_confidence = hd(matches).confidence

        # Calculate uncertainty based on match distribution
        all_confidences = Enum.map(matches, & &1.confidence)
        variance = calculate_variance(all_confidences)

        {primary_confidence, min(variance * 2, 1.0 - primary_confidence)}
      else
        {0.0, 0.5}
      end

    primary_technique =
      if detected do
        hd(matches).technique
      else
        nil
      end

    technique_matches =
      Enum.map(matches, fn m ->
        %{
          technique: m.technique,
          confidence: m.confidence,
          category: m.category
        }
      end)

    evidence =
      if include_evidence do
        %{
          matches: matches,
          analysis_timestamp: DateTime.utc_now()
        }
      else
        %{}
      end

    recommendations =
      if detected do
        generate_recommendations(matches)
      else
        []
      end

    %{
      detected: detected,
      confidence: confidence,
      uncertainty: uncertainty,
      primary_technique: primary_technique,
      technique_matches: technique_matches,
      pattern_matches: [],
      evidence: evidence,
      recommendations: recommendations,
      timestamp: DateTime.utc_now()
    }
  end

  defp calculate_variance([]), do: 0.0
  defp calculate_variance([_]), do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    values
    |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
    |> Enum.sum()
    |> Kernel./(length(values))
  end

  defp generate_recommendations(matches) do
    matches
    |> Enum.take(3)
    |> Enum.flat_map(fn match ->
      [
        "Be aware of #{match.technique.name} technique",
        "Take time before making decisions",
        "Verify claims independently"
      ]
    end)
    |> Enum.uniq()
    |> Enum.take(5)
  end

  defp calculate_rate(state) do
    uptime_minutes = DateTime.diff(DateTime.utc_now(), state.started_at) / 60

    if uptime_minutes > 0 do
      state.total_detections / uptime_minutes
    else
      0.0
    end
  end
end
