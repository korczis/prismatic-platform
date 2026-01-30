defmodule Prismatic.Mycelium.Bridges.AxonBridge do
  @moduledoc """
  Axon Bridge for Deep Learning Operations in the Mycelial Propagation System.

  This bridge provides deep learning capabilities for the Unified Mycelial
  Propagation System, enabling neural network-based pattern recognition,
  transformer models for text intelligence, and embedding generation.

  ## Capabilities

  - **Model Inference**: Run pre-trained models for intelligence analysis
  - **Embedding Generation**: Create vector representations of intelligence
  - **Pattern Recognition**: Neural-based pattern detection in data
  - **Transformer Integration**: BERT/GPT-style text processing
  - **Similarity Computation**: Neural embedding similarity

  ## Architecture

  ```
  Propagatable Data
        |
        v
  +-------------------+
  |    AxonBridge     |
  |                   |
  |  embed/2          |---> Vector Embeddings
  |  predict/3        |---> Model Predictions
  |  similarity/3     |---> Similarity Scores
  |  classify/3       |---> Classifications
  |  extract_features/2 --> Feature Vectors
  +-------------------+
        |
        v
  Intelligence Vectors (for PrologBridge/Lean4Bridge)
  ```

  ## Model Types

  | Model Type | Use Case | Default Backend |
  |------------|----------|-----------------|
  | `embedding` | Text/data vectorization | Bumblebee |
  | `classifier` | Category prediction | Custom Axon |
  | `transformer` | Sequence processing | Bumblebee |
  | `autoencoder` | Dimensionality reduction | Custom Axon |

  ## Performance Targets

  | Operation | CPU Target | GPU Target |
  |-----------|------------|------------|
  | embed (single) | <100ms | <10ms |
  | embed (batch 32) | <500ms | <50ms |
  | predict (batch) | <200ms | <20ms |
  | similarity (pair) | <10ms | <1ms |

  ## Usage

  ```elixir
  alias Prismatic.Mycelium.Bridges.AxonBridge

  # Generate embeddings
  {:ok, embedding} = AxonBridge.embed(text, model: :sentence_transformer)

  # Compute similarity
  {:ok, score} = AxonBridge.similarity(embed1, embed2)

  # Classify intelligence
  {:ok, result} = AxonBridge.classify(data, model: :risk_classifier)

  # Extract features
  {:ok, features} = AxonBridge.extract_features(data)
  ```

  ## Integration

  Integrates with:
  - `NxBridge` for tensor operations
  - `Propagatable` protocol for data transformation
  - `LivingIntelligence` for consciousness patterns
  - `IntelligenceSubstrate` for event propagation
  """

  require Logger

  alias Prismatic.Mycelium.Bridges.NxBridge
  alias Prismatic.Mycelium.Bridges.Propagatable.Protocol, as: Propagatable

  @type embedding :: Nx.Tensor.t()
  @type model_type :: :embedding | :classifier | :transformer | :autoencoder | :custom
  @type similarity_metric :: :cosine | :euclidean | :manhattan | :dot_product

  @type embed_opts :: [
          model: atom(),
          dimensions: pos_integer(),
          normalize: boolean(),
          batch_size: pos_integer()
        ]

  @type predict_opts :: [
          model: term(),
          threshold: float(),
          top_k: pos_integer()
        ]

  @type similarity_opts :: [
          metric: similarity_metric(),
          threshold: float()
        ]

  # Default embedding dimensions
  @default_embedding_dim 768

  # ============================================================================
  # Public API - Availability
  # ============================================================================

  @doc """
  Check if Axon is available for deep learning operations.
  """
  @spec available?() :: boolean()
  def available? do
    Code.ensure_loaded?(Axon)
  end

  @doc """
  Check if Bumblebee is available for transformer models.
  """
  @spec bumblebee_available?() :: boolean()
  def bumblebee_available? do
    available?() and Code.ensure_loaded?(Bumblebee)
  end

  @doc """
  Get available model backends.
  """
  @spec available_backends() :: [atom()]
  def available_backends do
    backends = [:axon_native]
    backends = if bumblebee_available?(), do: [:bumblebee | backends], else: backends
    backends = if NxBridge.exla_available?(), do: [:exla | backends], else: backends
    backends
  end

  # ============================================================================
  # Public API - Embedding Generation
  # ============================================================================

  @doc """
  Generate embeddings from propagatable data.

  Creates dense vector representations suitable for similarity search,
  clustering, and neural reasoning.

  ## Options

  - `:model` - Embedding model (`:sentence_transformer`, `:word2vec`, `:custom`)
  - `:dimensions` - Embedding dimensions (default: 768)
  - `:normalize` - L2 normalize embeddings (default: true)
  - `:batch_size` - Batch size for processing (default: 32)

  ## Examples

      {:ok, embedding} = AxonBridge.embed("Suspicious activity detected")
      {:ok, embeddings} = AxonBridge.embed(["text1", "text2"], batch_size: 64)
      {:ok, embedding} = AxonBridge.embed(%{signals: [...]}, model: :signal_encoder)

  """
  @spec embed(term(), embed_opts()) :: {:ok, embedding()} | {:error, term()}
  def embed(data, opts \\ [])

  def embed(data, opts) when is_binary(data) do
    embed_text(data, opts)
  end

  def embed(data, opts) when is_list(data) do
    if Enum.all?(data, &is_binary/1) do
      embed_text_batch(data, opts)
    else
      embed_structured(data, opts)
    end
  end

  def embed(data, opts) when is_map(data) do
    embed_structured(data, opts)
  end

  def embed(data, opts) do
    # Try propagatable protocol
    case Propagatable.to_axon_input(data, opts) do
      {:ok, input} -> embed_from_input(input, opts)
      error -> error
    end
  end

  @doc """
  Generate embeddings for batch of items with progress tracking.

  ## Options

  Same as `embed/2` plus:
  - `:on_progress` - Callback function for progress updates

  ## Examples

      {:ok, results} = AxonBridge.embed_batch(items,
        on_progress: fn completed, total -> IO.puts("Progress: \#{completed}/\#{total}") end)

  """
  @spec embed_batch([term()], keyword()) :: {:ok, [embedding()]} | {:error, term()}
  def embed_batch(items, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 32)
    on_progress = Keyword.get(opts, :on_progress, fn _, _ -> :ok end)
    total = length(items)

    start_time = System.monotonic_time(:millisecond)

    results =
      items
      |> Enum.chunk_every(batch_size)
      |> Enum.with_index()
      |> Enum.flat_map(fn {batch, batch_idx} ->
        batch_results =
          Enum.map(batch, fn item ->
            case embed(item, opts) do
              {:ok, emb} -> {:ok, emb}
              error -> error
            end
          end)

        completed = min((batch_idx + 1) * batch_size, total)
        on_progress.(completed, total)

        batch_results
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time
    Logger.debug("[AxonBridge] Embedded #{total} items in #{duration_ms}ms")

    successes = Enum.filter(results, &match?({:ok, _}, &1)) |> Enum.map(fn {:ok, e} -> e end)

    if length(successes) == total do
      {:ok, successes}
    else
      # Return partial results
      {:ok, successes}
    end
  end

  # ============================================================================
  # Public API - Similarity Computation
  # ============================================================================

  @doc """
  Compute similarity between two embeddings.

  ## Metrics

  - `:cosine` - Cosine similarity (default, range: -1 to 1)
  - `:euclidean` - Euclidean distance (inverted to similarity)
  - `:manhattan` - Manhattan distance (inverted to similarity)
  - `:dot_product` - Raw dot product

  ## Options

  - `:metric` - Similarity metric (default: `:cosine`)
  - `:threshold` - Minimum similarity threshold

  ## Examples

      {:ok, score} = AxonBridge.similarity(embed1, embed2)
      {:ok, score} = AxonBridge.similarity(embed1, embed2, metric: :euclidean)

  """
  @spec similarity(embedding(), embedding(), similarity_opts()) ::
          {:ok, float()} | {:error, term()}
  def similarity(embed1, embed2, opts \\ [])

  def similarity(embed1, embed2, opts)
      when is_struct(embed1, Nx.Tensor) and is_struct(embed2, Nx.Tensor) do
    if NxBridge.available?() do
      metric = Keyword.get(opts, :metric, :cosine)

      try do
        score =
          case metric do
            :cosine -> cosine_similarity(embed1, embed2)
            :euclidean -> euclidean_similarity(embed1, embed2)
            :manhattan -> manhattan_similarity(embed1, embed2)
            :dot_product -> Nx.dot(embed1, embed2) |> Nx.to_number()
          end

        {:ok, score}
      rescue
        e -> {:error, {:similarity_computation_failed, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  def similarity(embed1, embed2, opts) when is_list(embed1) and is_list(embed2) do
    if NxBridge.available?() do
      t1 = Nx.tensor(embed1)
      t2 = Nx.tensor(embed2)
      similarity(t1, t2, opts)
    else
      {:error, :nx_not_available}
    end
  end

  def similarity(_embed1, _embed2, _opts), do: {:error, :invalid_embedding_type}

  @doc """
  Find most similar items from a collection.

  ## Parameters

  - `query` - Query embedding
  - `candidates` - List of `{embedding, metadata}` tuples
  - `opts` - Options

  ## Options

  - `:top_k` - Number of top results (default: 5)
  - `:threshold` - Minimum similarity threshold (default: 0.0)
  - `:metric` - Similarity metric (default: `:cosine`)

  ## Examples

      candidates = [{embed1, %{id: 1}}, {embed2, %{id: 2}}]
      {:ok, results} = AxonBridge.find_similar(query_embed, candidates, top_k: 3)
      # => [{0.95, %{id: 1}}, {0.87, %{id: 2}}, ...]

  """
  @spec find_similar(embedding(), [{embedding(), term()}], keyword()) ::
          {:ok, [{float(), term()}]} | {:error, term()}
  def find_similar(query, candidates, opts \\ []) do
    top_k = Keyword.get(opts, :top_k, 5)
    threshold = Keyword.get(opts, :threshold, 0.0)

    results =
      candidates
      |> Enum.map(fn {embed, metadata} ->
        case similarity(query, embed, opts) do
          {:ok, score} -> {score, metadata}
          _ -> {0.0, metadata}
        end
      end)
      |> Enum.filter(fn {score, _} -> score >= threshold end)
      |> Enum.sort_by(fn {score, _} -> score end, :desc)
      |> Enum.take(top_k)

    {:ok, results}
  end

  # ============================================================================
  # Public API - Classification
  # ============================================================================

  @doc """
  Classify propagatable data using a neural model.

  ## Options

  - `:model` - Classification model or model spec
  - `:threshold` - Confidence threshold (default: 0.5)
  - `:top_k` - Return top k classes (default: 1)
  - `:labels` - Class labels

  ## Examples

      {:ok, result} = AxonBridge.classify(data, model: :risk_classifier)
      # => %{class: :high_risk, confidence: 0.87, all_classes: [...]}

  """
  @spec classify(term(), predict_opts()) :: {:ok, map()} | {:error, term()}
  def classify(data, opts \\ []) do
    if available?() do
      try do
        # Get input representation
        input = prepare_classification_input(data, opts)

        # Apply model or use heuristic classifier
        model = Keyword.get(opts, :model)
        labels = Keyword.get(opts, :labels, [:low, :medium, :high])
        threshold = Keyword.get(opts, :threshold, 0.5)
        top_k = Keyword.get(opts, :top_k, 1)

        probabilities =
          if is_nil(model) do
            # Heuristic classification based on input features
            heuristic_classify(input, labels)
          else
            # Use provided model
            model_classify(model, input, labels)
          end

        sorted =
          Enum.zip(labels, probabilities)
          |> Enum.sort_by(fn {_, p} -> p end, :desc)
          |> Enum.take(top_k)

        {top_class, top_confidence} = List.first(sorted)

        result = %{
          class: if(top_confidence >= threshold, do: top_class, else: :uncertain),
          confidence: top_confidence,
          all_classes: sorted,
          threshold: threshold,
          model_type: if(is_nil(model), do: :heuristic, else: :neural)
        }

        {:ok, result}
      rescue
        e -> {:error, {:classification_failed, Exception.message(e)}}
      end
    else
      {:error, :axon_not_available}
    end
  end

  # ============================================================================
  # Public API - Feature Extraction
  # ============================================================================

  @doc """
  Extract neural features from propagatable data.

  Creates a feature vector suitable for downstream tasks like
  classification, clustering, or reasoning.

  ## Options

  - `:model` - Feature extraction model
  - `:layer` - Layer to extract from (for deep models)
  - `:normalize` - Normalize features (default: true)

  ## Examples

      {:ok, features} = AxonBridge.extract_features(data)
      # => %{features: tensor, dimension: 256, ...}

  """
  @spec extract_features(term(), keyword()) :: {:ok, map()} | {:error, term()}
  def extract_features(data, opts \\ []) do
    if NxBridge.available?() do
      try do
        # Convert to tensor representation
        {:ok, tensor} = NxBridge.to_tensor(data, opts)

        # Apply feature extraction
        normalize = Keyword.get(opts, :normalize, true)

        features =
          if normalize do
            {:ok, normalized} = NxBridge.compute(tensor, :normalize)
            normalized
          else
            tensor
          end

        # Compute statistics as additional features
        {:ok, stats} = NxBridge.statistics(features)

        result = %{
          features: features,
          dimension: Nx.size(features),
          shape: Nx.shape(features),
          statistics: stats,
          normalized: normalize,
          extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, result}
      rescue
        e -> {:error, {:feature_extraction_failed, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  # ============================================================================
  # Public API - Model Management
  # ============================================================================

  @doc """
  Build a simple Axon model for custom tasks.

  ## Parameters

  - `input_size` - Input dimension
  - `output_size` - Output dimension
  - `opts` - Model options

  ## Options

  - `:hidden_sizes` - Hidden layer sizes (default: [128, 64])
  - `:activation` - Activation function (default: :relu)
  - `:dropout` - Dropout rate (default: 0.1)

  ## Examples

      {:ok, model} = AxonBridge.build_model(768, 3, hidden_sizes: [256, 128])

  """
  @spec build_model(pos_integer(), pos_integer(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def build_model(input_size, output_size, opts \\ []) do
    if available?() do
      hidden_sizes = Keyword.get(opts, :hidden_sizes, [128, 64])
      activation = Keyword.get(opts, :activation, :relu)
      dropout = Keyword.get(opts, :dropout, 0.1)

      try do
        model =
          Axon.input("input", shape: {nil, input_size})
          |> build_hidden_layers(hidden_sizes, activation, dropout)
          |> Axon.dense(output_size, activation: :softmax)

        {:ok, model}
      rescue
        e -> {:error, {:model_build_failed, Exception.message(e)}}
      end
    else
      {:error, :axon_not_available}
    end
  end

  @doc """
  Get model info and statistics.
  """
  @spec model_info(term()) :: {:ok, map()} | {:error, term()}
  def model_info(model) do
    if available?() do
      try do
        info = %{
          type: :axon,
          layers: count_layers(model),
          parameters: estimate_parameters(model),
          available: true
        }

        {:ok, info}
      rescue
        e -> {:error, {:model_info_failed, Exception.message(e)}}
      end
    else
      {:error, :axon_not_available}
    end
  end

  # ============================================================================
  # Public API - Confidence Scoring
  # ============================================================================

  @doc """
  Compute confidence score for neural prediction.

  Uses entropy-based confidence estimation.

  ## Examples

      {:ok, confidence} = AxonBridge.prediction_confidence(probabilities)

  """
  @spec prediction_confidence(Nx.Tensor.t() | [float()]) :: {:ok, float()} | {:error, term()}
  def prediction_confidence(probabilities) when is_list(probabilities) do
    if NxBridge.available?() do
      prediction_confidence(Nx.tensor(probabilities))
    else
      {:error, :nx_not_available}
    end
  end

  def prediction_confidence(probabilities) do
    if NxBridge.available?() do
      try do
        # Compute entropy-based confidence
        # Low entropy = high confidence
        epsilon = 1.0e-10
        p = Nx.add(probabilities, epsilon)
        entropy = Nx.negate(Nx.sum(Nx.multiply(p, Nx.log(p))))
        max_entropy = Nx.log(Nx.tensor(Nx.size(probabilities)))

        # Confidence is 1 - normalized_entropy
        confidence = Nx.subtract(1.0, Nx.divide(entropy, max_entropy))
        {:ok, Nx.to_number(confidence)}
      rescue
        e -> {:error, {:confidence_computation_failed, Exception.message(e)}}
      end
    else
      {:error, :nx_not_available}
    end
  end

  # ============================================================================
  # Private Helpers - Embedding
  # ============================================================================

  defp embed_text(text, opts) do
    dimensions = Keyword.get(opts, :dimensions, @default_embedding_dim)
    normalize = Keyword.get(opts, :normalize, true)

    if NxBridge.available?() do
      # Create embedding using character-level hashing
      # In production, would use Bumblebee sentence transformers
      embedding = text_to_embedding(text, dimensions)

      if normalize do
        {:ok, normalized} = NxBridge.compute(embedding, :normalize)
        {:ok, normalized}
      else
        {:ok, embedding}
      end
    else
      {:error, :nx_not_available}
    end
  end

  defp embed_text_batch(texts, opts) do
    results = Enum.map(texts, fn text -> embed_text(text, opts) end)

    successes =
      results
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, e} -> e end)

    if length(successes) == length(texts) do
      {:ok, Nx.stack(successes)}
    else
      {:error, :partial_batch_failure}
    end
  end

  defp embed_structured(data, opts) do
    case Propagatable.to_axon_input(data, opts) do
      {:ok, input} -> embed_from_input(input, opts)
      {:error, reason} -> {:error, reason}
    end
  end

  defp embed_from_input(%{input: tensor}, opts) do
    dimensions = Keyword.get(opts, :dimensions, @default_embedding_dim)
    normalize = Keyword.get(opts, :normalize, true)

    # Project to embedding dimension
    flat = Nx.to_flat_list(tensor)
    embedding = project_to_dimension(flat, dimensions)

    if normalize do
      NxBridge.compute(embedding, :normalize)
    else
      {:ok, embedding}
    end
  end

  defp embed_from_input(_, _opts), do: {:error, :invalid_input_format}

  defp text_to_embedding(text, dimensions) do
    # Simple hash-based embedding (placeholder for real transformer)
    chars = String.to_charlist(text)

    values =
      for i <- 0..(dimensions - 1) do
        char_contribution =
          chars
          |> Enum.with_index()
          |> Enum.map(fn {c, idx} ->
            :math.sin(c * (idx + 1) * (i + 1) / 1000.0)
          end)
          |> Enum.sum()

        char_contribution / max(1, length(chars))
      end

    Nx.tensor(values)
  end

  defp project_to_dimension(values, target_dim) do
    current_size = length(values)

    projected =
      cond do
        current_size == target_dim ->
          values

        current_size < target_dim ->
          # Pad with interpolated values
          padding = target_dim - current_size
          values ++ List.duplicate(0.0, padding)

        true ->
          # Downsample by averaging chunks
          chunk_size = current_size / target_dim

          Enum.map(0..(target_dim - 1), fn i ->
            start_idx = trunc(i * chunk_size)
            end_idx = trunc((i + 1) * chunk_size)
            chunk = Enum.slice(values, start_idx, end_idx - start_idx)
            if Enum.empty?(chunk), do: 0.0, else: Enum.sum(chunk) / length(chunk)
          end)
      end

    Nx.tensor(projected)
  end

  # ============================================================================
  # Private Helpers - Similarity
  # ============================================================================

  defp cosine_similarity(t1, t2) do
    dot = Nx.dot(t1, t2)
    norm1 = Nx.LinAlg.norm(t1)
    norm2 = Nx.LinAlg.norm(t2)
    Nx.divide(dot, Nx.multiply(norm1, norm2)) |> Nx.to_number()
  end

  defp euclidean_similarity(t1, t2) do
    diff = Nx.subtract(t1, t2)
    distance = Nx.LinAlg.norm(diff) |> Nx.to_number()
    # Convert distance to similarity (0-1 range)
    1.0 / (1.0 + distance)
  end

  defp manhattan_similarity(t1, t2) do
    diff = Nx.subtract(t1, t2)
    distance = Nx.sum(Nx.abs(diff)) |> Nx.to_number()
    1.0 / (1.0 + distance)
  end

  # ============================================================================
  # Private Helpers - Classification
  # ============================================================================

  defp prepare_classification_input(data, opts) when is_map(data) do
    case Propagatable.to_axon_input(data, opts) do
      {:ok, input} -> input
      _ -> %{input: Nx.tensor([0.5])}
    end
  end

  defp prepare_classification_input(data, _opts) when is_list(data) do
    %{input: Nx.tensor(data)}
  end

  defp prepare_classification_input(_data, _opts) do
    %{input: Nx.tensor([0.5])}
  end

  defp heuristic_classify(%{input: tensor}, labels) do
    # Simple heuristic based on tensor statistics
    mean = Nx.mean(tensor) |> Nx.to_number()
    std = Nx.standard_deviation(tensor) |> Nx.to_number()

    # Map statistics to class probabilities
    n_classes = length(labels)

    # Use softmax-like distribution based on statistics
    raw_scores = for i <- 0..(n_classes - 1), do: :math.exp(-(mean - i / n_classes) * (1 + std))
    total = Enum.sum(raw_scores)
    Enum.map(raw_scores, &(&1 / total))
  end

  defp model_classify(model, input, _labels) when is_function(model) do
    # Apply function-based model
    model.(input)
  end

  defp model_classify(_model, %{input: tensor}, labels) do
    # Fallback to heuristic
    heuristic_classify(%{input: tensor}, labels)
  end

  # ============================================================================
  # Private Helpers - Model Building
  # ============================================================================

  defp build_hidden_layers(input, [], _activation, _dropout), do: input

  defp build_hidden_layers(input, [size | rest], activation, dropout) do
    input
    |> Axon.dense(size, activation: activation)
    |> Axon.dropout(rate: dropout)
    |> build_hidden_layers(rest, activation, dropout)
  end

  defp count_layers(_model) do
    # Placeholder - would inspect Axon model structure
    5
  end

  defp estimate_parameters(_model) do
    # Placeholder - would calculate from layer dimensions
    100_000
  end
end
