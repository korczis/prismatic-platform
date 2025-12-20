defmodule Prismatic3NL.Pipeline do
  @moduledoc """
  L1 -> L2 -> L3 Processing Pipeline.

  Implements the core processing flow through all three neural logic levels
  with support for:

  - Sequential processing (L1 -> L2 -> L3)
  - Parallel processing (all layers simultaneously)
  - Adaptive routing based on query complexity
  - Bidirectional feedback loops
  - Batch processing optimization

  ## Pipeline Stages

  ```
  Query -> [Preprocessing] -> [L1 Logic] -> [L2 Neural] -> [L3 Linguistic] -> Result
                                 |              |              |
                                 +<-- Feedback --+-- Feedback --+
  ```

  ## Usage

      # Execute full pipeline
      {:ok, result} = Pipeline.execute(context)

      # Adaptive routing
      {:ok, result} = Pipeline.adaptive_route(query, options)

      # Batch processing
      {:ok, results} = Pipeline.batch_process(queries, context, opts)
  """

  require Logger

  alias Prismatic3NL.Layers.{L1Logic, L2Neural, L3Linguistic}
  alias Prismatic3NL.Pipeline.{Stage, FeedbackLoop}

  @type query :: String.t() | map()
  @type context :: map()
  @type layer :: :l1 | :l2 | :l3
  @type pipeline_result :: %{
          layer_results: %{l1: map(), l2: map(), l3: map()},
          metadata: map()
        }

  # Complexity thresholds for adaptive routing
  @complexity_thresholds %{
    simple: 0.3,
    moderate: 0.6,
    complex: 0.8
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Execute the full processing pipeline.

  ## Parameters

  - `context` - Processing context containing:
    - `:query` - The input query
    - `:layers` - Layers to use (default: [:l1, :l2, :l3])
    - `:parallel` - Enable parallel processing
    - `:feedback_enabled` - Enable feedback loops

  ## Returns

  - `{:ok, pipeline_result}` on success
  - `{:error, reason}` on failure
  """
  @spec execute(context()) :: {:ok, pipeline_result()} | {:error, term()}
  def execute(context) do
    start_time = System.monotonic_time(:millisecond)

    query = context.query
    layers = Map.get(context, :layers, [:l1, :l2, :l3])
    parallel = Map.get(context, :parallel, false)

    # Emit pipeline start telemetry
    emit_telemetry(:pipeline_start, %{layers: length(layers)}, %{parallel: parallel})

    result =
      if parallel do
        execute_parallel(query, layers, context)
      else
        execute_sequential(query, layers, context)
      end

    duration = System.monotonic_time(:millisecond) - start_time

    # Emit pipeline complete telemetry
    emit_telemetry(:pipeline_complete, %{duration_ms: duration}, %{
      success: match?({:ok, _}, result)
    })

    result
  end

  @doc """
  Route a query adaptively based on complexity analysis.

  The system analyzes the query to determine the optimal processing strategy:
  - Simple queries may only need L1 (logical facts)
  - Pattern-based queries may prioritize L2 (neural patterns)
  - Complex linguistic queries may emphasize L3 (language understanding)
  - Hybrid queries use full pipeline with weighted fusion
  """
  @spec adaptive_route(query(), map()) :: {:ok, pipeline_result()} | {:error, term()}
  def adaptive_route(query, options \\ %{}) do
    # Analyze query complexity
    complexity = analyze_complexity(query)

    # Determine routing strategy
    strategy = determine_routing_strategy(complexity, options)

    Logger.debug("[Pipeline] Adaptive routing - Complexity: #{complexity}, Strategy: #{inspect(strategy)}")

    # Execute with determined strategy
    context = %{
      query: query,
      layers: strategy.layers,
      parallel: strategy.parallel,
      feedback_enabled: strategy.feedback,
      original_context: options,
      layer_configs: Map.get(options, :layer_configs, %{})
    }

    execute(context)
  end

  @doc """
  Process multiple queries in batch with optimized resource usage.

  ## Options

  - `:concurrency` - Maximum concurrent queries (default: System.schedulers_online())
  - `:ordered` - Maintain input order in results (default: true)
  - `:timeout` - Per-query timeout (default: 30_000ms)
  """
  @spec batch_process([query()], context(), keyword()) :: {:ok, [pipeline_result()]} | {:error, term()}
  def batch_process(queries, context \\ %{}, opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, System.schedulers_online())
    ordered = Keyword.get(opts, :ordered, true)
    timeout = Keyword.get(opts, :timeout, 30_000)

    Logger.info("[Pipeline] Batch processing #{length(queries)} queries with concurrency #{concurrency}")

    emit_telemetry(:batch_start, %{count: length(queries), concurrency: concurrency}, %{})

    start_time = System.monotonic_time(:millisecond)

    results =
      queries
      |> Task.async_stream(
        fn query ->
          process_context = Map.put(context, :query, query)
          execute(process_context)
        end,
        max_concurrency: concurrency,
        timeout: timeout,
        ordered: ordered
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, {:timeout_or_crash, reason}}
      end)

    duration = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(:batch_complete, %{
      duration_ms: duration,
      count: length(queries),
      success_count: Enum.count(results, &match?({:ok, _}, &1))
    }, %{})

    {:ok, results}
  end

  @doc """
  Execute a single layer in isolation.
  """
  @spec execute_layer(layer(), query(), context()) :: {:ok, map()} | {:error, term()}
  def execute_layer(layer, query, context) do
    case layer do
      :l1 -> L1Logic.process(query, context)
      :l2 -> L2Neural.process(query, context)
      :l3 -> L3Linguistic.process(query, context)
    end
  end

  # ============================================================================
  # Private Functions - Sequential Execution
  # ============================================================================

  defp execute_sequential(query, layers, context) do
    initial_state = %{
      query: query,
      context: context,
      layer_results: %{},
      accumulated_features: %{},
      errors: []
    }

    # Process layers sequentially with accumulation
    result =
      Enum.reduce_while(layers, initial_state, fn layer, acc ->
        case process_layer_with_context(layer, acc) do
          {:ok, new_acc} ->
            {:cont, new_acc}

          {:error, reason} ->
            Logger.warning("[Pipeline] Layer #{layer} failed: #{inspect(reason)}")
            {:halt, %{acc | errors: [{layer, reason} | acc.errors]}}
        end
      end)

    # Check for errors
    if Enum.empty?(result.errors) do
      # Apply feedback loops if enabled
      final_results =
        if Map.get(context, :feedback_enabled, false) do
          apply_feedback_loops(result.layer_results)
        else
          result.layer_results
        end

      {:ok, %{
        layer_results: final_results,
        metadata: %{
          layers_executed: layers,
          parallel: false,
          feedback_applied: Map.get(context, :feedback_enabled, false)
        }
      }}
    else
      {:error, {:layer_failures, result.errors}}
    end
  end

  defp process_layer_with_context(layer, state) do
    query = state.query
    context = state.context
    accumulated = state.accumulated_features

    # Build layer-specific context with accumulated features
    layer_context = Map.merge(context, %{
      accumulated_features: accumulated,
      previous_results: state.layer_results
    })

    # Execute layer
    start_time = System.monotonic_time(:microsecond)

    case execute_layer(layer, query, layer_context) do
      {:ok, result} ->
        duration_us = System.monotonic_time(:microsecond) - start_time

        # Emit layer telemetry
        emit_telemetry(:layer_complete, %{duration_us: duration_us}, %{layer: layer})

        # Update state with results
        new_state = %{
          state
          | layer_results: Map.put(state.layer_results, layer, result),
            accumulated_features: merge_features(accumulated, extract_features(layer, result))
        }

        {:ok, new_state}

      {:error, _reason} = error ->
        error
    end
  end

  # ============================================================================
  # Private Functions - Parallel Execution
  # ============================================================================

  defp execute_parallel(query, layers, context) do
    # Start all layers in parallel
    tasks =
      Enum.map(layers, fn layer ->
        Task.async(fn ->
          start_time = System.monotonic_time(:microsecond)
          result = execute_layer(layer, query, context)
          duration_us = System.monotonic_time(:microsecond) - start_time

          {layer, result, duration_us}
        end)
      end)

    # Await all results
    timeout = Map.get(context, :timeout, 30_000)
    task_results = Task.await_many(tasks, timeout)

    # Collect results
    layer_results =
      Enum.reduce(task_results, %{}, fn {layer, result, duration_us}, acc ->
        emit_telemetry(:layer_complete, %{duration_us: duration_us}, %{layer: layer, parallel: true})

        case result do
          {:ok, data} -> Map.put(acc, layer, data)
          {:error, _} -> acc
        end
      end)

    # Check if all layers succeeded
    if map_size(layer_results) == length(layers) do
      {:ok, %{
        layer_results: layer_results,
        metadata: %{
          layers_executed: layers,
          parallel: true,
          feedback_applied: false
        }
      }}
    else
      failed_layers = layers -- Map.keys(layer_results)
      {:error, {:layer_failures, failed_layers}}
    end
  end

  # ============================================================================
  # Private Functions - Complexity Analysis
  # ============================================================================

  defp analyze_complexity(query) when is_binary(query) do
    # Analyze text complexity
    word_count = query |> String.split() |> length()
    has_question = String.contains?(query, "?")
    has_multiple_sentences = String.split(query, ~r/[.!?]/) |> length() > 2
    has_technical_terms = detect_technical_terms(query)

    # Calculate complexity score
    base_score = min(word_count / 50, 1.0) * 0.3
    question_bonus = if has_question, do: 0.1, else: 0.0
    sentence_bonus = if has_multiple_sentences, do: 0.2, else: 0.0
    technical_bonus = if has_technical_terms, do: 0.3, else: 0.0

    min(base_score + question_bonus + sentence_bonus + technical_bonus, 1.0)
  end

  defp analyze_complexity(query) when is_map(query) do
    # Structured query complexity
    depth = map_depth(query)
    key_count = count_keys(query)

    min((depth * 0.2) + (key_count * 0.05), 1.0)
  end

  defp analyze_complexity(_), do: 0.5

  defp detect_technical_terms(text) do
    technical_patterns = [
      ~r/\b(algorithm|neural|network|inference|logic|semantic)\b/i,
      ~r/\b(probability|distribution|entropy|gradient)\b/i,
      ~r/\b(transformer|embedding|vector|tensor)\b/i
    ]

    Enum.any?(technical_patterns, &Regex.match?(&1, text))
  end

  defp map_depth(map, depth \\ 0)
  defp map_depth(map, depth) when is_map(map) do
    if map_size(map) == 0 do
      depth
    else
      map
      |> Map.values()
      |> Enum.map(&map_depth(&1, depth + 1))
      |> Enum.max()
    end
  end
  defp map_depth(_, depth), do: depth

  defp count_keys(map) when is_map(map) do
    map_size(map) + Enum.sum(Enum.map(Map.values(map), &count_keys/1))
  end
  defp count_keys(_), do: 0

  defp determine_routing_strategy(complexity, options) do
    prefer_speed = Map.get(options, :prefer_speed, false)
    complexity_threshold = Map.get(options, :complexity_threshold, @complexity_thresholds.moderate)

    cond do
      complexity < @complexity_thresholds.simple ->
        # Simple query - L1 only
        %{layers: [:l1], parallel: false, feedback: false}

      complexity < @complexity_thresholds.moderate ->
        # Moderate - L1 + L2
        %{layers: [:l1, :l2], parallel: prefer_speed, feedback: false}

      complexity < @complexity_thresholds.complex ->
        # Complex - Full pipeline
        %{layers: [:l1, :l2, :l3], parallel: prefer_speed, feedback: true}

      true ->
        # Very complex - Full pipeline with all features
        %{layers: [:l1, :l2, :l3], parallel: true, feedback: true}
    end
  end

  # ============================================================================
  # Private Functions - Feature Extraction and Feedback
  # ============================================================================

  defp extract_features(:l1, result) do
    %{
      facts: Map.get(result, :facts, []),
      rules: Map.get(result, :rules, []),
      inferences: Map.get(result, :inferences, [])
    }
  end

  defp extract_features(:l2, result) do
    %{
      patterns: Map.get(result, :patterns, []),
      embeddings: Map.get(result, :embeddings, nil),
      confidence: Map.get(result, :confidence, 0.0)
    }
  end

  defp extract_features(:l3, result) do
    %{
      concepts: Map.get(result, :concepts, []),
      context: Map.get(result, :context, %{}),
      language_features: Map.get(result, :language_features, %{})
    }
  end

  defp merge_features(existing, new) do
    Map.merge(existing, new, fn _key, v1, v2 ->
      case {v1, v2} do
        {l1, l2} when is_list(l1) and is_list(l2) -> l1 ++ l2
        {m1, m2} when is_map(m1) and is_map(m2) -> Map.merge(m1, m2)
        {_, v2} -> v2
      end
    end)
  end

  defp apply_feedback_loops(layer_results) do
    # L3 -> L1: Linguistic context informs logical constraints
    l1_enhanced =
      if Map.has_key?(layer_results, :l1) and Map.has_key?(layer_results, :l3) do
        l3_context = Map.get(layer_results.l3, :context, %{})
        Map.update(layer_results.l1, :constraints, [], &(&1 ++ extract_constraints(l3_context)))
      else
        Map.get(layer_results, :l1, %{})
      end

    # L2 -> L3: Neural patterns inform language understanding
    l3_enhanced =
      if Map.has_key?(layer_results, :l3) and Map.has_key?(layer_results, :l2) do
        l2_patterns = Map.get(layer_results.l2, :patterns, [])
        Map.update(layer_results.l3, :pattern_hints, [], &(&1 ++ l2_patterns))
      else
        Map.get(layer_results, :l3, %{})
      end

    %{
      l1: l1_enhanced,
      l2: Map.get(layer_results, :l2, %{}),
      l3: l3_enhanced
    }
  end

  defp extract_constraints(context) do
    # Extract logical constraints from linguistic context
    context
    |> Map.get(:entities, [])
    |> Enum.map(fn entity ->
      %{type: :entity_constraint, value: entity}
    end)
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :pipeline, event],
      Map.merge(measurements, %{system_time: System.system_time(:millisecond)}),
      metadata
    )
  end
end
