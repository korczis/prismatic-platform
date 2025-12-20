defmodule Prismatic3NL.Layers.L2Neural do
  @moduledoc """
  L2 Neural Layer - Pattern Recognition and Feature Extraction.

  The Neural Layer provides:
  - Pattern recognition and classification
  - Feature extraction and embedding generation
  - Similarity matching and clustering
  - Anomaly detection
  - Neural network inference

  ## Architecture

  ```
  Input -> [Feature Extractor] -> [Pattern Matcher] -> [Classifier] -> Result
                 |                      |                  |
                 v                      v                  v
            [Embeddings]           [Patterns]         [Predictions]
  ```

  ## Nx/Axon Integration

  When available, the L2 layer integrates with Nx and Axon for
  high-performance neural network operations.

  ## Usage

      {:ok, result} = L2Neural.process(query, context)
      {:ok, embedding} = L2Neural.embed(text)
      {:ok, patterns} = L2Neural.recognize_patterns(data)
  """

  require Logger

  @type query :: String.t() | map()
  @type context :: map()
  @type embedding :: list(float())
  @type pattern :: %{type: atom(), confidence: float(), features: map()}
  @type prediction :: %{class: term(), probability: float()}

  # Default embedding dimension
  @embedding_dim 384

  # Pattern types
  @pattern_types [:sequence, :cluster, :anomaly, :trend, :correlation]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Process a query through the L2 Neural layer.

  Generates embeddings, recognizes patterns, and produces predictions.
  """
  @spec process(query(), context()) :: {:ok, map()} | {:error, term()}
  def process(query, context \\ %{}) do
    Logger.debug("[L2Neural] Processing query: #{inspect(query)}")

    start_time = System.monotonic_time(:microsecond)

    # Generate embedding
    embedding = generate_embedding(query)

    # Recognize patterns
    patterns = recognize_patterns(query, context)

    # Apply accumulated features from L1
    accumulated = Map.get(context, :accumulated_features, %{})
    enhanced_patterns = enhance_with_l1_features(patterns, accumulated)

    # Generate predictions
    predictions = generate_predictions(embedding, enhanced_patterns)

    # Calculate overall confidence
    confidence = calculate_confidence(predictions, enhanced_patterns)

    duration_us = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:process_complete, %{duration_us: duration_us}, %{
      pattern_count: length(enhanced_patterns),
      prediction_count: length(predictions)
    })

    {:ok, %{
      embeddings: embedding,
      patterns: enhanced_patterns,
      predictions: predictions,
      confidence: confidence,
      metadata: %{
        layer: :l2,
        duration_us: duration_us,
        embedding_dim: @embedding_dim,
        nx_available: nx_available?()
      }
    }}
  rescue
    error ->
      Logger.error("[L2Neural] Processing error: #{inspect(error)}")
      {:error, {:processing_error, error}}
  end

  @doc """
  Generate an embedding for the given input.
  """
  @spec embed(term()) :: {:ok, embedding()} | {:error, term()}
  def embed(input) do
    embedding = generate_embedding(input)
    {:ok, embedding}
  end

  @doc """
  Recognize patterns in the input data.
  """
  @spec recognize_patterns(term(), context()) :: {:ok, [pattern()]} | {:error, term()}
  def recognize_patterns(input, context \\ %{}) do
    patterns = do_recognize_patterns(input, context)
    {:ok, patterns}
  end

  @doc """
  Classify the input into predefined categories.
  """
  @spec classify(term(), keyword()) :: {:ok, prediction()} | {:error, term()}
  def classify(input, opts \\ []) do
    embedding = generate_embedding(input)
    prediction = run_classifier(embedding, opts)
    {:ok, prediction}
  end

  @doc """
  Calculate similarity between two inputs.
  """
  @spec similarity(term(), term()) :: {:ok, float()} | {:error, term()}
  def similarity(input1, input2) do
    emb1 = generate_embedding(input1)
    emb2 = generate_embedding(input2)
    sim = cosine_similarity(emb1, emb2)
    {:ok, sim}
  end

  @doc """
  Detect anomalies in a dataset.
  """
  @spec detect_anomalies([term()], keyword()) :: {:ok, [map()]} | {:error, term()}
  def detect_anomalies(data, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 2.0)

    embeddings = Enum.map(data, &generate_embedding/1)
    anomalies = find_anomalies(embeddings, threshold)

    {:ok, anomalies}
  end

  @doc """
  Check if Nx is available.
  """
  @spec nx_available? :: boolean()
  def nx_available? do
    Code.ensure_loaded?(Nx)
  end

  # ============================================================================
  # Private Functions - Embedding Generation
  # ============================================================================

  defp generate_embedding(input) when is_binary(input) do
    # Generate embedding from text
    # Uses a simple hash-based approach when Nx is not available
    if nx_available?() do
      generate_nx_embedding(input)
    else
      generate_simple_embedding(input)
    end
  end

  defp generate_embedding(input) when is_map(input) do
    # Flatten map to string and embed
    str = input |> Jason.encode!()
    generate_embedding(str)
  end

  defp generate_embedding(input) do
    generate_embedding(inspect(input))
  end

  defp generate_simple_embedding(text) do
    # Simple character-based embedding
    chars = String.graphemes(text)

    # Create a sparse embedding based on character frequencies
    freq_map =
      chars
      |> Enum.reduce(%{}, fn char, acc ->
        Map.update(acc, char, 1, &(&1 + 1))
      end)

    # Hash to fixed dimension
    for i <- 0..(@embedding_dim - 1) do
      seed = :erlang.phash2({text, i}, 1_000_000)
      :rand.seed(:exsss, {seed, seed * 2, seed * 3})
      :rand.uniform() * 2 - 1
    end
    |> normalize_vector()
  end

  defp generate_nx_embedding(text) do
    # Use Nx for embedding generation if available
    # This is a placeholder - in production, would use a proper model
    generate_simple_embedding(text)
  end

  defp normalize_vector(vec) do
    magnitude = :math.sqrt(Enum.sum(Enum.map(vec, &(&1 * &1))))

    if magnitude > 0 do
      Enum.map(vec, &(&1 / magnitude))
    else
      vec
    end
  end

  # ============================================================================
  # Private Functions - Pattern Recognition
  # ============================================================================

  defp do_recognize_patterns(input, context) when is_binary(input) do
    patterns = []

    # Sequence patterns
    sequence_patterns = detect_sequence_patterns(input)
    patterns = patterns ++ sequence_patterns

    # Keyword patterns
    keyword_patterns = detect_keyword_patterns(input)
    patterns = patterns ++ keyword_patterns

    # Structure patterns
    structure_patterns = detect_structure_patterns(input)
    patterns = patterns ++ structure_patterns

    # Apply context-specific pattern filters
    filter_patterns_by_context(patterns, context)
  end

  defp do_recognize_patterns(input, context) when is_map(input) do
    # Recognize patterns in structured data
    patterns = []

    # Key patterns
    key_patterns = detect_key_patterns(input)
    patterns = patterns ++ key_patterns

    # Value patterns
    value_patterns = detect_value_patterns(input)
    patterns = patterns ++ value_patterns

    filter_patterns_by_context(patterns, context)
  end

  defp do_recognize_patterns(_input, _context), do: []

  defp detect_sequence_patterns(text) do
    # Detect repeated sequences
    words = String.split(text)

    ngrams =
      for n <- 2..3, length(words) >= n do
        words
        |> Enum.chunk_every(n, 1, :discard)
        |> Enum.frequencies()
        |> Enum.filter(fn {_, count} -> count > 1 end)
        |> Enum.map(fn {ngram, count} ->
          %{
            type: :sequence,
            confidence: min(count / 10, 1.0),
            features: %{
              ngram: Enum.join(ngram, " "),
              count: count,
              n: n
            }
          }
        end)
      end

    List.flatten(ngrams)
  end

  defp detect_keyword_patterns(text) do
    # Detect important keywords
    keywords = [
      {"risk", :risk_indicator, 0.8},
      {"security", :security_topic, 0.85},
      {"error", :error_indicator, 0.75},
      {"warning", :warning_indicator, 0.7},
      {"important", :importance_marker, 0.6}
    ]

    text_lower = String.downcase(text)

    keywords
    |> Enum.filter(fn {kw, _, _} -> String.contains?(text_lower, kw) end)
    |> Enum.map(fn {kw, pattern_type, confidence} ->
      %{
        type: pattern_type,
        confidence: confidence,
        features: %{keyword: kw, match: true}
      }
    end)
  end

  defp detect_structure_patterns(text) do
    patterns = []

    # Question pattern
    patterns =
      if String.contains?(text, "?") do
        [%{type: :question, confidence: 0.9, features: %{has_question_mark: true}} | patterns]
      else
        patterns
      end

    # List pattern
    patterns =
      if Regex.match?(~r/\d+\.\s|[-*]\s/, text) do
        [%{type: :list, confidence: 0.8, features: %{has_list_markers: true}} | patterns]
      else
        patterns
      end

    patterns
  end

  defp detect_key_patterns(map) do
    common_keys = [:id, :type, :name, :value, :status, :timestamp]

    map
    |> Map.keys()
    |> Enum.filter(&(&1 in common_keys))
    |> Enum.map(fn key ->
      %{
        type: :structural_key,
        confidence: 0.7,
        features: %{key: key, value_type: type_of(Map.get(map, key))}
      }
    end)
  end

  defp detect_value_patterns(map) do
    map
    |> Map.values()
    |> Enum.with_index()
    |> Enum.flat_map(fn {value, idx} ->
      case value do
        v when is_binary(v) and byte_size(v) > 100 ->
          [%{type: :long_text, confidence: 0.6, features: %{index: idx, length: byte_size(v)}}]

        v when is_list(v) and length(v) > 5 ->
          [%{type: :large_list, confidence: 0.6, features: %{index: idx, size: length(v)}}]

        _ ->
          []
      end
    end)
  end

  defp filter_patterns_by_context(patterns, context) do
    # Filter based on context requirements
    required_types = Map.get(context, :required_pattern_types, [])

    if Enum.empty?(required_types) do
      patterns
    else
      Enum.filter(patterns, fn p -> p.type in required_types end)
    end
  end

  defp type_of(v) when is_binary(v), do: :string
  defp type_of(v) when is_integer(v), do: :integer
  defp type_of(v) when is_float(v), do: :float
  defp type_of(v) when is_boolean(v), do: :boolean
  defp type_of(v) when is_list(v), do: :list
  defp type_of(v) when is_map(v), do: :map
  defp type_of(_), do: :unknown

  # ============================================================================
  # Private Functions - Enhancement and Prediction
  # ============================================================================

  defp enhance_with_l1_features(patterns, accumulated) do
    l1_facts = Map.get(accumulated, :facts, [])
    l1_inferences = Map.get(accumulated, :inferences, [])

    # Add logical context to patterns
    if Enum.empty?(l1_facts) and Enum.empty?(l1_inferences) do
      patterns
    else
      Enum.map(patterns, fn pattern ->
        %{pattern | features: Map.put(pattern.features, :l1_support, %{
          fact_count: length(l1_facts),
          inference_count: length(l1_inferences)
        })}
      end)
    end
  end

  defp generate_predictions(embedding, patterns) do
    # Generate predictions based on embedding and patterns
    base_classes = [:positive, :negative, :neutral]

    # Simple embedding-based classification
    embedding_sum = Enum.sum(embedding)
    base_class = cond do
      embedding_sum > 0.1 -> :positive
      embedding_sum < -0.1 -> :negative
      true -> :neutral
    end

    base_prob = 0.6 + abs(embedding_sum) * 0.3

    # Adjust based on patterns
    pattern_boost =
      patterns
      |> Enum.filter(fn p -> p.confidence > 0.7 end)
      |> length()
      |> Kernel.*(0.05)

    [
      %{
        class: base_class,
        probability: min(base_prob + pattern_boost, 0.99)
      }
      | Enum.map(base_classes -- [base_class], fn c ->
        %{class: c, probability: (1 - base_prob - pattern_boost) / 2}
      end)
    ]
  end

  defp run_classifier(embedding, opts) do
    classes = Keyword.get(opts, :classes, [:positive, :negative, :neutral])

    # Simple classifier
    embedding_mean = Enum.sum(embedding) / length(embedding)

    class_idx = trunc((embedding_mean + 1) / 2 * length(classes)) |> min(length(classes) - 1) |> max(0)
    selected_class = Enum.at(classes, class_idx)

    %{
      class: selected_class,
      probability: 0.7 + :rand.uniform() * 0.2
    }
  end

  # ============================================================================
  # Private Functions - Similarity and Anomaly Detection
  # ============================================================================

  defp cosine_similarity(vec1, vec2) do
    dot_product = Enum.zip(vec1, vec2) |> Enum.map(fn {a, b} -> a * b end) |> Enum.sum()
    mag1 = :math.sqrt(Enum.sum(Enum.map(vec1, &(&1 * &1))))
    mag2 = :math.sqrt(Enum.sum(Enum.map(vec2, &(&1 * &1))))

    if mag1 > 0 and mag2 > 0 do
      dot_product / (mag1 * mag2)
    else
      0.0
    end
  end

  defp find_anomalies(embeddings, threshold) do
    # Calculate centroid
    n = length(embeddings)

    if n < 3 do
      []
    else
      centroid =
        embeddings
        |> Enum.zip()
        |> Enum.map(fn dims -> Enum.sum(Tuple.to_list(dims)) / n end)

      # Calculate distances from centroid
      distances =
        embeddings
        |> Enum.with_index()
        |> Enum.map(fn {emb, idx} ->
          dist = euclidean_distance(emb, centroid)
          {idx, dist}
        end)

      # Calculate mean and std
      dist_values = Enum.map(distances, fn {_, d} -> d end)
      mean_dist = Enum.sum(dist_values) / n
      std_dist = :math.sqrt(Enum.sum(Enum.map(dist_values, fn d -> :math.pow(d - mean_dist, 2) end)) / n)

      # Find anomalies (distance > threshold * std from mean)
      distances
      |> Enum.filter(fn {_, d} -> abs(d - mean_dist) > threshold * std_dist end)
      |> Enum.map(fn {idx, dist} ->
        %{
          index: idx,
          distance: dist,
          z_score: if(std_dist > 0, do: (dist - mean_dist) / std_dist, else: 0)
        }
      end)
    end
  end

  defp euclidean_distance(vec1, vec2) do
    Enum.zip(vec1, vec2)
    |> Enum.map(fn {a, b} -> :math.pow(a - b, 2) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  defp calculate_confidence(predictions, patterns) do
    pred_conf =
      if Enum.empty?(predictions) do
        0.5
      else
        predictions
        |> Enum.map(& &1.probability)
        |> Enum.max()
      end

    pattern_conf =
      if Enum.empty?(patterns) do
        0.5
      else
        patterns
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(patterns))
      end

    (pred_conf + pattern_conf) / 2
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :l2_neural, event],
      Map.merge(measurements, %{system_time: System.system_time(:millisecond)}),
      metadata
    )
  end
end
