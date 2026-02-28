defmodule PrismaticAlgorithms.Preprocessing.Embed do
  @moduledoc ~S"""
  # Feature Embedding - Categorical and Sequential Data Representations

  **Transform discrete categorical and sequential data into continuous vector representations for ML algorithms**

  ```
  ┌──────────────────────────────────────────────────────────────────────┐
  │                    EMBEDDING TRANSFORMATION PIPELINE                │
  │                                                                      │
  │   Categorical Data    Embedding Methods     Continuous Features      │
  │   ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────────────┐ │
  │   │ ["cat", "dog"]  │ │ One-Hot:        │ │ [[1,0,0], [0,1,0]]     │ │
  │   │ [0, 1, 2, 1]    │─▶│ [1,0,0,1,0,0,1] │▶│ Sparse representation   │ │
  │   │ ["word", "seq"] │ │                 │ │                         │ │
  │   │ [pos_0...pos_n] │ │ Dense Lookup:   │ │ Dense vectors R^d       │ │
  │   │                 │ │ vocab → R^d     │ │ Learned representations │ │
  │   └─────────────────┘ └─────────────────┘ └─────────────────────────┘ │
  │                                                                      │
  │   ┌──────────────────────────────────────────────────────────────────┤
  │   │                    EMBEDDING TECHNIQUES                          │
  │   ├──────────────────────────────────────────────────────────────────┤
  │   │ • One-Hot: Sparse binary vectors [interpretable, high-dim]       │
  │   │ • Dense Embeddings: Learned continuous vectors [compact, rich]   │
  │   │ • Positional Encoding: Sinusoidal position representations       │
  │   │ • Lookup Tables: Vocabulary → Vector mappings                   │
  │   └──────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Foundation

  Embedding transforms discrete categorical variables into continuous vector spaces
  that preserve semantic relationships while enabling efficient ML computation.

  ### Core Transformations

  **One-Hot Encoding**:
  ```
  f: C → {0,1}^|C|
  f(c_i) = e_i  (standard basis vector)

  Properties:
  • Orthogonal: e_i · e_j = δ_ij
  • Sparse: ||e_i||_0 = 1
  • Interpretable: Direct category identification
  • High-dimensional: dimension = |vocabulary|
  ```

  **Dense Embedding**:
  ```
  E: V → ℝ^d  where V is vocabulary, d << |V|
  E(w_i) = v_i ∈ ℝ^d  (learned dense vector)

  Properties:
  • Compact: d << |V| (dimensionality reduction)
  • Semantic: similar items have similar vectors
  • Learnable: optimized during training
  • Continuous: enables gradient-based optimization
  ```

  **Positional Encoding**:
  ```
  PE(pos, 2i) = sin(pos / 10000^(2i/d_model))
  PE(pos, 2i+1) = cos(pos / 10000^(2i/d_model))

  Properties:
  • Deterministic: reproducible position representations
  • Periodic: captures relative positions
  • Smooth: continuous position interpolation
  • Transformer-compatible: attention mechanism ready
  ```

  ```mermaid
  graph TD
      A[Categorical Data] --> B{Embedding Strategy}
      B -->|Small Vocabulary| C[One-Hot Encoding]
      B -->|Large Vocabulary| D[Dense Embeddings]
      B -->|Sequential Data| E[Positional Encoding]
      B -->|Mixed Types| F[Hybrid Approach]

      C --> G[Sparse Vectors]
      D --> H[Dense Vectors]
      E --> I[Position Vectors]
      F --> J[Combined Features]

      G --> K[Linear Models]
      H --> L[Neural Networks]
      I --> M[Transformers]
      J --> N[Ensemble Models]

      style A fill:#dc2626,color:#fff
      style B fill:#f59e0b,color:#fff
      style L fill:#059669,color:#fff
      style M fill:#7c3aed,color:#fff
  ```

  ## Core Capabilities

  ### Categorical Encoding
  - **One-Hot Encoding**: Sparse binary representations for small vocabularies
  - **Label Encoding**: Integer mappings with ordinal relationships preserved
  - **Binary Encoding**: Compact binary representations for medium vocabularies
  - **Frequency Encoding**: Replace categories with occurrence frequencies

  ### Sequential Embeddings
  - **Positional Encoding**: Deterministic position representations for sequences
  - **Learned Positional**: Trainable position embeddings
  - **Relative Position**: Distance-based position encoding
  - **Rotary Position**: RoPE (Rotary Position Embedding) for improved attention

  ### Vocabulary Management
  - **Embedding Tables**: Learnable vocabulary-to-vector mappings
  - **Subword Tokenization**: Handle out-of-vocabulary terms
  - **Hierarchical Embeddings**: Multi-level categorical representations
  - **Dynamic Vocabularies**: Growing vocabulary support

  ## Practical Applications

  ### 1. Natural Language Processing

  ```elixir
  # Text classification with word embeddings
  vocabulary = build_vocabulary(training_corpus, min_freq: 5)
  vocab_size = length(vocabulary)

  # Create embedding table
  rng_key = Nx.Random.key(42)
  {:ok, word_embeddings} = Embed.random_embedding_table(vocab_size, 300, rng_key)

  # Convert text to embeddings
  text_tokens = tokenize("The quick brown fox")
  token_indices = map_to_vocab(text_tokens, vocabulary)
  {:ok, text_embeddings} = Embed.lookup(word_embeddings, token_indices)
  ```

  ### 2. Recommendation Systems

  ```elixir
  # User and item embeddings for collaborative filtering
  {:ok, user_embeddings} = Embed.random_embedding_table(num_users, 64, user_key)
  {:ok, item_embeddings} = Embed.random_embedding_table(num_items, 64, item_key)

  # Compute user-item interactions via dot products
  user_vector = lookup_user_embedding(user_id)
  item_scores = Nx.dot(user_vector, Nx.transpose(item_embeddings))
  recommendations = get_top_k_items(item_scores, k: 10)
  ```

  ### 3. Tabular Data with Mixed Types

  ```elixir
  # Handle mixed categorical and numerical features
  categorical_features = [:category, :brand, :region]
  numerical_features = [:price, :rating, :sales]

  # One-hot encode categorical features
  encoded_categoricals = for feature <- categorical_features do
    feature_values = extract_column(data, feature)
    {:ok, one_hot} = Embed.one_hot(feature_values)
    one_hot
  end

  # Combine with numerical features
  all_features = Nx.concatenate([numerical_data | encoded_categoricals], axis: 1)
  ```

  ### 4. Time Series with Periodic Patterns

  ```elixir
  # Temporal embeddings for time series forecasting
  sequence_length = 365  # Daily data for a year
  model_dim = 128

  {:ok, temporal_encoding} = Embed.positional_encoding(sequence_length, model_dim)

  # Add positional information to time series features
  time_series_with_position = Nx.add(raw_time_series, temporal_encoding)
  ```

  ## Performance Characteristics

  ```
  Computational Complexity (V=vocabulary_size, d=embed_dim, n=sequence_length):
  ┌─────────────────────────────────────────────────────────────────────┐
  │                    TIME COMPLEXITY                                  │
  ├─────────────────────────────────────────────────────────────────────┤
  │ One-hot encoding:        O(n×V)    [sparse matrix creation]        │
  │ Dense embedding lookup:  O(n)      [table indexing]                │
  │ Positional encoding:     O(n×d)    [sin/cos computation]           │
  │ Embedding table creation: O(V×d)   [parameter initialization]      │
  ├─────────────────────────────────────────────────────────────────────┤
  │                   SPACE COMPLEXITY                                 │
  ├─────────────────────────────────────────────────────────────────────┤
  │ One-hot vectors:         O(n×V)    [sparse, but stored dense]      │
  │ Dense embeddings:        O(V×d)    [embedding table]               │
  │ Positional encoding:     O(n×d)    [position matrix]               │
  │ Lookup results:          O(n×d)    [embedded sequences]            │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ## Embedding Method Selection

  | Data Type | Vocabulary Size | Recommended Method | Rationale |
  |-----------|-----------------|-------------------|-----------|
  | **Categorical** | < 20 categories | One-Hot Encoding | Interpretable, low overhead |
  | **Categorical** | 20-1000 categories | Dense Embeddings | Balance between size and richness |
  | **Categorical** | > 1000 categories | Hierarchical/Subword | Handle large vocabularies |
  | **Ordinal** | Any size | Ordinal encoding + embedding | Preserve order relationships |
  | **Text/Sequences** | Any | Dense + Positional | Rich representations with position |
  | **Mixed Types** | Varies | Hybrid approach | Optimal for each feature type |

  ## Advanced Embedding Techniques

  ### Hierarchical Embeddings

  ```elixir
  # Multi-level categorical data (e.g., product category → subcategory → item)
  category_embeddings = create_category_embeddings(categories, 32)
  subcategory_embeddings = create_subcategory_embeddings(subcategories, 16)

  # Combine hierarchical information
  hierarchical_repr = Nx.concatenate([category_embeddings, subcategory_embeddings], axis: 1)
  ```

  ### Frequency-Based Embeddings

  ```elixir
  # Weight embeddings by category frequency for imbalanced data
  category_frequencies = compute_category_frequencies(training_data)
  frequency_weights = Nx.tensor(category_frequencies)

  # Apply frequency weighting during embedding lookup
  weighted_embeddings = Nx.multiply(base_embeddings, frequency_weights)
  ```

  ### Dynamic Vocabulary Handling

  ```elixir
  # Handle new categories not seen during training
  known_vocab = load_training_vocabulary()
  unknown_token_embedding = get_unk_embedding()

  embed_with_unk = fn token ->
    if token in known_vocab do
      lookup_embedding(token)
    else
      unknown_token_embedding  # Fallback for unseen tokens
    end
  end
  ```

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../preprocessing/normalize.ex` - Often follows embedding for scale normalization
  - `../reduction/pca.ex` - Dimensionality reduction of high-dimensional embeddings
  - `../calibration/platt.ex` - Calibration of embedding-based classifier outputs
  - `../core/validate.ex` - Input validation for embedding operations

  **Platform Integration**:
  - `PrismaticCore.MonteCarlo` - Embedding robustness analysis via perturbation
  - `PrismaticCore.Utils.Logging` - Embedding quality and usage monitoring
  - `PrismaticStorage` - Embedding table persistence and versioning
  - `PrismaticWeb.Components` - Embedding visualization and interpretation tools

  ## Quality Assurance and Validation

  ### Embedding Quality Metrics
  - **Semantic Consistency**: Similar categories should have similar embeddings
  - **Discrimination Power**: Different categories should be distinguishable
  - **Numerical Stability**: Avoid extreme embedding values that cause overflow
  - **Memory Efficiency**: Balance between representation quality and storage

  ### Common Issues and Solutions

  | Problem | Symptoms | Solution |
  |---------|----------|----------|
  | **Curse of Dimensionality** | Poor performance with sparse features | Use dense embeddings, dimensionality reduction |
  | **Cold Start Problem** | No embeddings for new categories | Use hierarchical embeddings, fallback strategies |
  | **Imbalanced Categories** | Biased toward frequent categories | Frequency weighting, balanced sampling |
  | **Memory Explosion** | Large vocabulary → huge embedding tables | Subword tokenization, shared embeddings |
  | **Gradient Vanishing** | Embedding layers not learning | Proper initialization, learning rate scheduling |

  ## Related Documentation

  - **[Normalization Module](./normalize.ex)** - Data preprocessing often following embedding
  - **[PCA Module](../reduction/pca.ex)** - Dimensionality reduction for high-dimensional embeddings
  - **[Core Validation](../core/validate.ex)** - Input validation utilities
  - **[Backend Selection](../backend/)** - Computational optimization for embedding operations
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc ~S"""
  Transform categorical labels into sparse binary one-hot encoded vectors.

  Creates orthogonal binary vectors where each category is represented by a single
  active dimension. Essential for categorical data processing in ML pipelines,
  providing interpretable sparse representations that preserve category distinctions
  without imposing artificial ordinal relationships.

  ## Mathematical Foundation

  **One-Hot Encoding Transformation**: f: C → {0,1}^|C|

  For category set C = {c₀, c₁, ..., c_{k-1}}, maps each category cᵢ to standard basis vector eᵢ:
  ```
  f(cᵢ) = eᵢ = [0, ..., 0, 1, 0, ..., 0]  (1 in position i)
                        ↑
                    position i

  Properties:
  • Orthogonality: eᵢ · eⱼ = δᵢⱼ (Kronecker delta)
  • Sparsity: ||eᵢ||₀ = 1 (exactly one non-zero element)
  • Completeness: spans ℝ^|C| basis
  • Distance preservation: ||eᵢ - eⱼ||₂ = √2 for all i ≠ j
  ```

  **Information Preservation**:
  - **Lossless**: Perfect category reconstruction from encoded vectors
  - **No Ordinality**: Prevents artificial ordering assumptions
  - **Maximum Discrimination**: All categories equidistant in encoded space

  ## Parameters

  - `labels` - Categorical labels as integer list or tensor
    - **List format**: `[0, 1, 2, 1, 0]` - Non-negative integers
    - **Tensor format**: Nx.tensor of shape [n_samples] with integer type
    - **Category mapping**: 0 → first category, 1 → second category, etc.
    - **Automatic sizing**: Number of categories = max(labels) + 1

  ## Returns

  - `{:ok, one_hot_matrix}` - Binary encoded tensor [n_samples, n_categories]
    - **Shape**: [length(labels), max(labels) + 1]
    - **Type**: Integer tensor with values in {0, 1}
    - **Sparsity**: Exactly one 1 per row, rest are 0

  - `{:error, reason}` - Input validation failure

  ## Examples

      # Basic categorical encoding
      iex> categories = [0, 1, 2, 1, 0]  # 3 categories: 0, 1, 2
      iex> {:ok, one_hot} = Embed.one_hot(categories)
      iex> Nx.to_list(one_hot)
      [[1, 0, 0], [0, 1, 0], [0, 0, 1], [0, 1, 0], [1, 0, 0]]

      # Tensor input format
      iex> label_tensor = Nx.tensor([0, 2, 1, 2])
      iex> {:ok, encoded} = Embed.one_hot(label_tensor)
      iex> Nx.shape(encoded)
      {4, 3}  # 4 samples, 3 categories

      # Single category (edge case)
      iex> single_cat = [0, 0, 0]  # Only category 0
      iex> {:ok, encoded} = Embed.one_hot(single_cat)
      iex> Nx.to_list(encoded)
      [[1], [1], [1]]  # Shape: [3, 1]

      # Sequential categories
      iex> sequence = [0, 1, 2, 3, 4]
      iex> {:ok, identity} = Embed.one_hot(sequence)
      iex> # Result is 5×5 identity matrix
      iex> Nx.equal(identity, Nx.eye(5)) |> Nx.all()
      #Nx.Tensor<
        u8
        true
      >

  ## Practical Applications

  ### Multi-Class Classification Preprocessing

  ```elixir
  # Prepare categorical target labels for classification
  product_categories = ["electronics", "books", "clothing", "toys"]
  category_to_int = Enum.with_index(product_categories) |> Map.new()

  # Convert string labels to integers
  train_labels_int = Enum.map(train_labels, &category_to_int[&1])

  # One-hot encode for multi-class loss functions
  {:ok, train_one_hot} = Embed.one_hot(train_labels_int)

  # Train classifier with one-hot targets
  model = train_multi_class_classifier(features, train_one_hot)
  ```

  ### Feature Engineering for Mixed Data Types

  ```elixir
  # Tabular data with categorical features
  customer_data = %{
    age: [25, 30, 35, 40],           # Numerical
    income: [50000, 75000, 60000, 85000],  # Numerical
    education: [2, 3, 1, 3],         # Categorical: 1=HS, 2=College, 3=Grad
    region: [0, 1, 0, 2]             # Categorical: 0=North, 1=South, 2=West
  }

  # One-hot encode categorical features
  {:ok, education_encoded} = Embed.one_hot(customer_data.education)
  {:ok, region_encoded} = Embed.one_hot(customer_data.region)

  # Combine with numerical features
  numerical_features = Nx.tensor([customer_data.age, customer_data.income])
                       |> Nx.transpose()

  all_features = Nx.concatenate([numerical_features, education_encoded, region_encoded], axis: 1)

  # Now ready for ML algorithms that require numerical input
  ```

  ### Natural Language Processing

  ```elixir
  # Character-level text encoding
  text = "hello"
  char_to_int = %{"h" => 0, "e" => 1, "l" => 2, "o" => 3}

  char_indices = String.graphemes(text) |> Enum.map(&char_to_int[&1])
  {:ok, char_one_hot} = Embed.one_hot(char_indices)

  # Use for character-level RNN/CNN input
  char_level_model = train_char_rnn(char_one_hot, next_char_targets)
  ```

  ### Anomaly Detection with Categorical Features

  ```elixir
  # Network traffic analysis with protocol types
  network_protocols = [0, 1, 2, 1, 0, 3, 1]  # TCP=0, UDP=1, ICMP=2, HTTP=3
  {:ok, protocol_encoded} = Embed.one_hot(network_protocols)

  # Combine with numerical network features
  network_features = Nx.concatenate([packet_sizes, protocol_encoded], axis: 1)

  # Train anomaly detector
  anomaly_model = train_anomaly_detector(network_features, normal_traffic_labels)
  ```

  ### Recommender Systems with Item Categories

  ```elixir
  # Movie recommendation with genre encoding
  movie_genres = [0, 1, 2, 1, 3, 0]  # Action=0, Comedy=1, Drama=2, Horror=3
  {:ok, genre_features} = Embed.one_hot(movie_genres)

  # Combine with other movie features (ratings, year, etc.)
  movie_features = Nx.concatenate([rating_features, year_features, genre_features], axis: 1)

  # User-item matrix factorization
  recommendation_model = train_matrix_factorization(user_features, movie_features, ratings)
  ```

  ## Statistical Properties and Analysis

  ### Sparsity and Memory Considerations

  ```elixir
  # For large vocabularies, one-hot vectors become very sparse
  large_vocab_size = 10000
  sample_size = 1000

  # Memory usage: sample_size × vocab_size elements (mostly zeros)
  memory_usage = sample_size * large_vocab_size * 4  # bytes (assuming float32)
  # ≈ 40MB for this example

  # Consider dense embeddings for large vocabularies
  if large_vocab_size > 1000 do
    IO.puts("Consider dense embeddings instead of one-hot for large vocabularies")
  end
  ```

  ### Distance Properties

  ```elixir
  # All one-hot vectors are equidistant
  categories = [0, 1, 2]
  {:ok, vectors} = Embed.one_hot(categories)

  # Compute pairwise distances
  for i <- 0..2, j <- (i+1)..2 do
    v1 = vectors[i]
    v2 = vectors[j]
    distance = Nx.LinAlg.norm(Nx.subtract(v1, v2))
    # All distances ≈ √2 ≈ 1.414
    IO.puts("Distance between category \#{i} and \#{j}: \#{Nx.to_number(distance)}")
  end
  ```

  ### Information Content

  ```elixir
  # One-hot encoding preserves maximum information
  n_categories = 5
  sample_labels = Enum.to_list(0..(n_categories-1))
  {:ok, encoded} = Embed.one_hot(sample_labels)

  # Information content: log₂(n_categories) bits per label
  bits_per_label = :math.log2(n_categories)
  total_bits = length(sample_labels) * bits_per_label

  # One-hot uses n_categories bits per label (less efficient but interpretable)
  one_hot_bits = length(sample_labels) * n_categories

  efficiency = bits_per_label / n_categories  # Always < 1 for n_categories > 2
  ```

  ## Performance Optimization

  ### Memory-Efficient Sparse Representation

  ```elixir
  # For very sparse data, consider using sparse tensor libraries
  # Current implementation uses dense tensors for simplicity

  # Future optimization: return sparse tensor format
  # sparse_one_hot = create_sparse_one_hot(labels)
  ```

  ### Batch Processing

  ```elixir
  # Process large label arrays efficiently
  large_label_batch = generate_large_label_set(100_000)

  # Chunk processing for memory management
  chunk_size = 10_000
  encoded_chunks = for chunk <- Enum.chunk_every(large_label_batch, chunk_size) do
    {:ok, encoded_chunk} = Embed.one_hot(chunk)
    encoded_chunk
  end

  full_encoded = Nx.concatenate(encoded_chunks)
  ```

  ## Error Handling and Edge Cases

  ### Negative Labels

  ```elixir
  # Invalid input: negative integers
  invalid_labels = [-1, 0, 1]
  {:error, "Labels must be non-negative integers"} = Embed.one_hot(invalid_labels)
  ```

  ### Empty Input

  ```elixir
  # Edge case: empty label list
  empty_labels = []
  {:ok, empty_encoded} = Embed.one_hot(empty_labels)
  # Returns empty tensor with appropriate shape
  ```

  ### Non-Integer Labels

  ```elixir
  # Invalid input: floating point labels
  float_labels = [0.5, 1.2, 2.8]
  {:error, reason} = Embed.one_hot(float_labels)
  # Error: non-integer labels not supported
  ```

  ## Integration with ML Pipelines

  ### Scikit-learn Style Preprocessing

  ```elixir
  # Transform-fit pattern for consistent train/test processing
  defmodule OneHotEncoder do
    defstruct [:n_categories, :category_mapping]

    def fit(labels) do
      unique_categories = Enum.uniq(labels) |> Enum.sort()
      n_categories = length(unique_categories)
      category_mapping = Enum.with_index(unique_categories) |> Map.new()

      %OneHotEncoder{n_categories: n_categories, category_mapping: category_mapping}
    end

    def transform(encoder, labels) do
      mapped_labels = Enum.map(labels, &encoder.category_mapping[&1])
      Embed.one_hot(mapped_labels)
    end
  end

  # Usage
  encoder = OneHotEncoder.fit(train_labels)
  {:ok, train_encoded} = OneHotEncoder.transform(encoder, train_labels)
  {:ok, test_encoded} = OneHotEncoder.transform(encoder, test_labels)
  ```

  ## Integration Points

  - **lookup/2**: Dense embedding alternative for large vocabularies
  - **positional_encoding/3**: Add positional information to categorical sequences
  - **Normalize.zscore_with_stats/2**: Normalize embedded features if needed
  - **PCA.fit_transform/2**: Reduce dimensionality of high-dimensional one-hot vectors
  """
  @spec one_hot(list(non_neg_integer()) | Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def one_hot(labels) when is_list(labels) do
    if Enum.all?(labels, &(is_integer(&1) and &1 >= 0)) do
      max_label = Enum.max(labels, fn -> 0 end)
      num_classes = max_label + 1

      encoded =
        labels
        |> Enum.map(fn label ->
          row = List.duplicate(0, num_classes)
          List.replace_at(row, label, 1)
        end)
        |> Nx.tensor()

      {:ok, encoded}
    else
      {:error, "Labels must be non-negative integers"}
    end
  end

  def one_hot(labels) do
    with {:ok, labels} <- Validate.tensor(labels),
         {:ok, labels} <- Validate.tensor_rank(labels, 1) do
      labels_list = Nx.to_list(labels)
      one_hot(labels_list)
    end
  end

  @doc ~S"""
  Generate sinusoidal positional encodings for sequence position awareness in transformers.

  Creates deterministic position representations using sinusoidal functions at different
  frequencies. These encodings enable transformer models to understand sequential order
  without recurrence, providing position information that can be learned and interpolated
  for sequences of varying lengths.

  ## Mathematical Foundation

  **Sinusoidal Position Encoding**:
  ```
  PE(pos, 2i)   = sin(pos / 10000^(2i/d_model))
  PE(pos, 2i+1) = cos(pos / 10000^(2i/d_model))

  where:
  • pos: position in sequence (0, 1, 2, ..., seq_length-1)
  • i: dimension index (0, 1, 2, ..., d_model/2-1)
  • 2i, 2i+1: even/odd dimension pairs
  ```

  **Frequency Pattern**:
  ```
  f_i = 1 / (10000^(2i/d_model))

  Dimension 0,1:   f_0 = 1/10000^0 = 1          (high frequency)
  Dimension 2,3:   f_1 = 1/10000^(2/d_model)    (medium frequency)
  ...
  Dimension d-2,d-1: f_(d/2-1) = 1/10000^1      (low frequency)
  ```

  **Theoretical Properties**:
  - **Uniqueness**: Each position has unique encoding vector
  - **Relative Position**: PE(pos+k) can be computed from PE(pos) via linear transformation
  - **Interpolation**: Smooth representations for unseen sequence lengths
  - **Frequency Hierarchy**: Different dimensions capture different temporal scales

  **Relative Position Formula**:
  ```
  PE(pos+k) = T_k × PE(pos)  (linear transformation matrix T_k)

  This property allows attention mechanisms to learn relative position relationships
  ```

  ## Parameters

  - `seq_length` - Maximum sequence length to encode
    - Range: 1 to 100,000+ (practical transformer limits)
    - Memory: O(seq_length × d_model) for full encoding matrix
    - Common values: 512, 1024, 2048, 4096 for different model sizes

  - `d_model` - Model/embedding dimension (must be even for sin/cos pairing)
    - Range: 64 to 4096+ (typical transformer dimensions)
    - Must be even: odd dimensions handled by truncation
    - Common values: 128, 256, 512, 768, 1024

  - `max_freq` - Maximum frequency for encoding (default: 10,000.0)
    - Standard: 10,000 (from original Transformer paper)
    - Lower values: More sensitivity to nearby positions
    - Higher values: More sensitivity to distant positions
    - Range: 100.0 to 1,000,000.0

  ## Returns

  - `{:ok, positional_encoding}` - Deterministic position matrix [seq_length, d_model]
    - **Shape**: [seq_length, d_model]
    - **Type**: Float32 tensor
    - **Range**: [-1, 1] (sinusoidal bounds)
    - **Usage**: Add to token embeddings element-wise

  - `{:error, reason}` - Parameter validation failure

  ## Examples

      # Standard transformer positional encoding
      iex> seq_len = 10
      iex> d_model = 8  # Small example for visualization
      iex> {:ok, pos_enc} = Embed.positional_encoding(seq_len, d_model)
      iex> Nx.shape(pos_enc)
      {10, 8}

      # Verify sinusoidal pattern
      iex> # First position (pos=0) should have specific pattern
      iex> pos_0 = pos_enc[0]  # [sin(0), cos(0), sin(0), cos(0), ...]
      iex> # pos=0 → sin(0)=0, cos(0)=1 for all frequencies

      # Long sequence for language modeling
      iex> {:ok, long_pos} = Embed.positional_encoding(2048, 512)
      iex> # Ready for GPT-style language model (2048 tokens, 512 dimensions)

      # Different frequency scaling
      iex> {:ok, high_freq} = Embed.positional_encoding(100, 64, 1000.0)    # More local
      iex> {:ok, low_freq} = Embed.positional_encoding(100, 64, 100000.0)   # More global

  ## Practical Applications

  ### Transformer Language Model

  ```elixir
  # BERT/GPT-style positional encoding
  vocab_size = 50000
  d_model = 768
  max_seq_length = 512

  # Create token embeddings
  rng_key = Nx.Random.key(42)
  {:ok, token_embeddings} = Embed.random_embedding_table(vocab_size, d_model, rng_key)

  # Create positional encodings
  {:ok, pos_encodings} = Embed.positional_encoding(max_seq_length, d_model)

  # For each input sequence
  input_tokens = tokenize("The quick brown fox jumps")  # → [1, 45, 234, 67, 123]
  sequence_length = length(input_tokens)

  # Lookup token embeddings
  {:ok, token_emb} = Embed.lookup(token_embeddings, Nx.tensor(input_tokens))

  # Add positional information
  pos_subset = pos_encodings[[0..(sequence_length-1), 0..-1//1]]
  transformer_input = Nx.add(token_emb, pos_subset)

  # Feed to transformer attention layers
  attention_output = transformer_attention(transformer_input)
  ```

  ### Document-Level Processing

  ```elixir
  # Handle long documents with positional encoding
  document_chunks = split_document_into_chunks(long_document, chunk_size: 512)
  d_model = 256

  processed_chunks = for {chunk, chunk_idx} <- Enum.with_index(document_chunks) do
    # Standard positional encoding within chunk
    {:ok, intra_chunk_pos} = Embed.positional_encoding(length(chunk), d_model)

    # Add document-level position encoding
    doc_position_scalar = chunk_idx * 512  # Global position offset
    doc_position_encoding = create_document_position_encoding(doc_position_scalar, d_model)

    # Combine chunk-level and document-level positions
    combined_positions = Nx.add(intra_chunk_pos, doc_position_encoding)
    chunk_embeddings = get_chunk_embeddings(chunk)

    Nx.add(chunk_embeddings, combined_positions)
  end
  ```

  ### Time Series Analysis with Temporal Patterns

  ```elixir
  # Financial time series with daily observations
  trading_days = 252  # One year of trading days
  feature_dim = 64

  {:ok, temporal_encoding} = Embed.positional_encoding(trading_days, feature_dim)

  # Add temporal structure to financial indicators
  financial_features = load_financial_indicators()  # [252, 64]
  temporally_aware_features = Nx.add(financial_features, temporal_encoding)

  # Time series model can now understand seasonal patterns
  forecast_model = train_temporal_forecaster(temporally_aware_features, returns)
  ```

  ### Multi-Modal Sequence Alignment

  ```elixir
  # Video analysis: align visual frames with audio frames
  video_frames = 300  # 10 seconds at 30fps
  audio_frames = 441  # 10 seconds at 44.1kHz / 100 (100ms windows)
  d_model = 512

  # Separate positional encodings for each modality
  {:ok, video_pos} = Embed.positional_encoding(video_frames, d_model)
  {:ok, audio_pos} = Embed.positional_encoding(audio_frames, d_model)

  # Apply to respective embeddings
  video_with_pos = Nx.add(video_embeddings, video_pos)
  audio_with_pos = Nx.add(audio_embeddings, audio_pos)

  # Cross-modal attention can now align temporal information
  aligned_features = cross_modal_attention(video_with_pos, audio_with_pos)
  ```

  ## Advanced Positional Encoding Variants

  ### Learned Positional Embeddings (Alternative)

  ```elixir
  # Trainable alternative to fixed sinusoidal encoding
  defmodule LearnedPositionalEmbedding do
    def create(max_seq_length, d_model, rng_key) do
      # Initialize learnable position embeddings
      Embed.random_embedding_table(max_seq_length, d_model, rng_key)
    end

    def apply(learned_pos_table, sequence_positions) do
      Embed.lookup(learned_pos_table, sequence_positions)
    end
  end

  # Usage comparison
  {:ok, fixed_pos} = Embed.positional_encoding(512, 768)  # Deterministic
  {:ok, learned_pos} = LearnedPositionalEmbedding.create(512, 768, rng_key)  # Trainable
  ```

  ### Rotary Position Embedding (RoPE) Concept

  ```elixir
  # More advanced position encoding that rotates embeddings
  # (Implementation would be more complex, showing concept)

  apply_rotary_embedding = fn embeddings, positions ->
    # Rotate embedding vectors based on position
    # Better relative position modeling than additive encoding
    rotate_vectors_by_position(embeddings, positions)
  end
  ```

  ## Frequency Analysis and Properties

  ### Position Sensitivity Analysis

  ```elixir
  {:ok, pos_matrix} = Embed.positional_encoding(100, 64)

  # Analyze frequency content
  for dim <- [0, 2, 4, 6] do  # Even dimensions (sine components)
    sine_values = pos_matrix[[0..-1//1, dim]]
    frequency = compute_dominant_frequency(sine_values)
    IO.puts("Dimension \#{dim} dominant frequency: \#{frequency}")
  end

  # Lower dimensions = higher frequencies (local position sensitivity)
  # Higher dimensions = lower frequencies (global position sensitivity)
  ```

  ### Interpolation Properties

  ```elixir
  # Test position interpolation for unseen sequence lengths
  {:ok, short_pos} = Embed.positional_encoding(50, 64)
  {:ok, long_pos} = Embed.positional_encoding(100, 64)

  # Position 25 in short_pos should be similar to position 25 in long_pos
  short_pos_25 = short_pos[25]
  long_pos_25 = long_pos[25]

  similarity = cosine_similarity(short_pos_25, long_pos_25)
  # Should be close to 1.0 (identical positions have identical encodings)
  ```

  ## Performance Characteristics

  ```
  Computational Complexity:
  ┌─────────────────────────────────────────────────────────────────┐
  │ Time: O(seq_length × d_model)  [sin/cos evaluation]           │
  │ Space: O(seq_length × d_model) [full position matrix]         │
  │                                                                │
  │ Memory Usage Examples:                                         │
  │ • BERT (512, 768):    ~1.5MB per encoding matrix             │
  │ • GPT-2 (1024, 1024): ~4MB per encoding matrix              │
  │ • GPT-3 (2048, 12288): ~96MB per encoding matrix            │
  │                                                                │
  │ Optimization: Pre-compute and cache for repeated use          │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Common Usage Patterns

  ### Transformer Input Preparation

  ```elixir
  prepare_transformer_input = fn tokens, pos_encodings ->
    # Standard pattern: embedding + positional encoding
    token_embeddings = lookup_token_embeddings(tokens)
    sequence_positions = Nx.iota({length(tokens)})
    position_subset = pos_encodings[sequence_positions]

    Nx.add(token_embeddings, position_subset)
  end
  ```

  ### Attention Masking Integration

  ```elixir
  # Combine positional encoding with attention masks
  create_causal_input = fn tokens, pos_encodings ->
    seq_len = length(tokens)

    # Add positional encoding
    input_with_pos = prepare_transformer_input(tokens, pos_encodings)

    # Create causal mask (lower triangular)
    causal_mask = Nx.iota({seq_len, seq_len}) |>
                 Nx.less_equal(Nx.transpose(Nx.iota({seq_len, seq_len})))

    {input_with_pos, causal_mask}
  end
  ```

  ## Error Handling

  ### Dimension Compatibility

  ```elixir
  # d_model must be even for sin/cos pairing
  try do
    {:ok, _} = Embed.positional_encoding(100, 65)  # Odd dimension
  catch
    # Automatically truncates to 64 dimensions
    {:ok, pos_enc} = Embed.positional_encoding(100, 65)
    assert Nx.axis_size(pos_enc, 1) == 64
  end
  ```

  ### Memory Management

  ```elixir
  # Large sequences require memory management
  huge_seq_length = 1_000_000

  # Instead of creating full matrix, generate on-demand
  generate_position_encoding = fn position, d_model ->
    # Compute single position encoding vector
    compute_single_position_vector(position, d_model)
  end
  ```

  ## Integration Points

  - **lookup/2**: Combine with token embeddings for complete transformer input
  - **random_embedding_table/3**: Alternative to fixed positional encoding
  - **one_hot/1**: Can be combined for categorical position encoding
  - **Normalize.zscore_with_stats/2**: Sometimes normalize positional encodings
  - **PCA.fit/3**: Analyze principal components of positional patterns
  """
  @spec positional_encoding(pos_integer(), pos_integer(), number()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def positional_encoding(seq_length, d_model, max_freq \\ 10_000.0) do
    with {:ok, seq_length} <- Validate.positive_integer(seq_length),
         {:ok, d_model} <- Validate.positive_integer(d_model),
         {:ok, max_freq} <- Validate.number_range(max_freq, 1.0, 1.0e6) do
      try do
        # Create position indices
        positions = Nx.iota({seq_length, 1}) |> Nx.as_type(:f32)

        # Create dimension indices
        dims = Nx.iota({1, div(d_model, 2)}) |> Nx.as_type(:f32)

        # Compute frequencies
        freqs = Nx.pow(max_freq, Nx.multiply(dims, -2.0 / d_model))

        # Compute angles
        angles = Nx.multiply(positions, freqs)

        # Apply sin and cos
        sin_encoding = Nx.sin(angles)
        cos_encoding = Nx.cos(angles)

        # Interleave sin and cos
        encoding = Nx.concatenate([sin_encoding, cos_encoding], axis: 1)

        # Trim to exact d_model size if needed
        encoding =
          if Nx.axis_size(encoding, 1) > d_model do
            encoding[[0..-1//1, 0..(d_model - 1)]]
          else
            encoding
          end

        {:ok, encoding}
      rescue
        e -> {:error, "Positional encoding failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Create initialized embedding table for vocabulary-to-vector mappings with proper statistical initialization.

  Generates a randomly initialized embedding matrix using Xavier/Glorot initialization
  for optimal gradient flow during training. This serves as the foundation for learned
  dense representations that can capture semantic relationships between vocabulary items.

  ## Mathematical Foundation

  **Xavier/Glorot Initialization**:
  ```
  E ~ N(0, σ²)  where σ = √(2 / (vocab_size + embed_dim))

  Rationale:
  • Maintains variance across layers: Var[output] ≈ Var[input]
  • Prevents gradient vanishing/exploding during backpropagation
  • Optimal for activation functions with symmetric derivatives
  • Balances fan-in and fan-out for stable training dynamics
  ```

  **Embedding Space Properties**:
  ```
  E: V → ℝ^d  (vocabulary V to d-dimensional vectors)

  Initial Properties (before training):
  • Zero mean: E[E(w)] ≈ 0 for all words w
  • Controlled variance: Var[E(w)] = σ²
  • Random directions: No semantic structure initially
  • Training evolves: Semantic similarity emerges through optimization
  ```

  ## Parameters

  - `vocab_size` - Total vocabulary size (number of unique tokens)
    - Range: 1000 to 1,000,000+ depending on application
    - Common NLP: 30K-50K for most languages
    - Subword tokenization: 32K-64K (BERT, GPT style)
    - Character-level: 256-10K depending on unicode coverage

  - `embed_dim` - Embedding vector dimensionality
    - Range: 50 to 4096+ dimensions
    - Trade-off: Higher dimensions = more expressive but more parameters
    - Common values: 128, 256, 300, 512, 768, 1024
    - Rule of thumb: embed_dim ≈ ⁴√vocab_size to vocab_size^0.25

  - `rng_key` - Random number generator state for reproducibility
    - Type: Nx.Random.key() for deterministic initialization
    - Critical for experiment reproducibility and debugging
    - Different seeds explore different initialization landscapes

  ## Returns

  - `{:ok, embedding_table}` - Initialized embedding matrix [vocab_size, embed_dim]
    - **Shape**: [vocab_size, embed_dim]
    - **Type**: Float32 tensor
    - **Distribution**: Normal with Xavier scaling
    - **Usage**: Training updates via gradient descent

  - `{:error, reason}` - Parameter validation failure

  ## Examples

      # Word embeddings for NLP
      iex> vocab_size = 10000    # 10K word vocabulary
      iex> embed_dim = 300       # 300-dimensional vectors (Word2Vec style)
      iex> rng_key = Nx.Random.key(42)
      iex> {:ok, word_embeddings} = Embed.random_embedding_table(vocab_size, embed_dim, rng_key)
      iex> Nx.shape(word_embeddings)
      {10000, 300}

      # Verify Xavier initialization properties
      iex> expected_std = :math.sqrt(2.0 / (vocab_size + embed_dim))
      iex> actual_std = Nx.standard_deviation(word_embeddings) |> Nx.to_number()
      iex> abs(actual_std - expected_std) < 0.01  # Close to expected
      true

      # Character-level embeddings
      iex> char_vocab = 256      # ASCII character set
      iex> char_dim = 64         # Smaller dimension for characters
      iex> {:ok, char_embeddings} = Embed.random_embedding_table(char_vocab, char_dim, rng_key)

      # Large transformer embeddings
      iex> transformer_vocab = 50000  # BERT-style vocabulary
      iex> transformer_dim = 768      # BERT base dimension
      iex> {:ok, transformer_emb} = Embed.random_embedding_table(transformer_vocab, transformer_dim, rng_key)

  ## Practical Applications

  ### Natural Language Processing Pipeline

  ```elixir
  # Complete NLP embedding setup
  vocabulary = build_vocabulary_from_corpus(training_texts, min_frequency: 5)
  vocab_size = Map.size(vocabulary)
  embed_dim = 256

  # Initialize embedding table
  rng_key = Nx.Random.key(System.system_time())
  {:ok, embeddings} = Embed.random_embedding_table(vocab_size, embed_dim, rng_key)

  # Training loop (conceptual)
  for epoch <- 1..num_epochs do
    for batch <- training_batches do
      # Forward pass
      {:ok, batch_embeddings} = Embed.lookup(embeddings, batch.token_ids)

      # Compute loss and gradients
      loss = compute_language_model_loss(batch_embeddings, batch.targets)
      gradients = compute_gradients(loss, embeddings)

      # Update embeddings
      embeddings = apply_gradient_update(embeddings, gradients, learning_rate)
    end
  end
  ```

  ### Recommendation System with Item Embeddings

  ```elixir
  # E-commerce product embeddings
  num_products = 100_000
  product_embed_dim = 128

  {:ok, product_embeddings} = Embed.random_embedding_table(num_products, product_embed_dim, rng_key)

  # User embedding table
  num_users = 50_000
  {:ok, user_embeddings} = Embed.random_embedding_table(num_users, product_embed_dim, rng_key)

  # Recommendation via dot product similarity
  recommend_items = fn user_id ->
    {:ok, user_vector} = Embed.lookup(user_embeddings, Nx.tensor([user_id]))

    # Compute similarity with all items
    similarities = Nx.dot(user_vector, Nx.transpose(product_embeddings))

    # Get top-k recommendations
    top_k_indices = Nx.argsort(similarities, direction: :desc)[[0..9]]
    Nx.to_list(top_k_indices)
  end
  ```

  ### Multi-Modal Embedding Alignment

  ```elixir
  # Vision-language model with shared embedding space
  text_vocab_size = 30_000
  image_patch_vocab = 8192    # Visual tokens from VQ-VAE
  shared_dim = 512

  # Separate embedding tables that map to shared space
  {:ok, text_embeddings} = Embed.random_embedding_table(text_vocab_size, shared_dim, rng_key)
  {:ok, vision_embeddings} = Embed.random_embedding_table(image_patch_vocab, shared_dim, rng_key)

  # Training enforces alignment in shared space
  align_embeddings = fn text_tokens, image_tokens ->
    {:ok, text_vecs} = Embed.lookup(text_embeddings, text_tokens)
    {:ok, image_vecs} = Embed.lookup(vision_embeddings, image_tokens)

    # Contrastive loss to align related text-image pairs
    alignment_loss = contrastive_loss(text_vecs, image_vecs)
    alignment_loss
  end
  ```

  ### Domain-Specific Vocabulary Embeddings

  ```elixir
  # Medical terminology embeddings
  medical_terms = load_medical_vocabulary()  # ICD codes, drug names, symptoms
  medical_vocab_size = length(medical_terms)
  medical_embed_dim = 200

  {:ok, medical_embeddings} = Embed.random_embedding_table(medical_vocab_size, medical_embed_dim, rng_key)

  # Financial trading embeddings
  trading_vocab = load_trading_vocabulary()  # Ticker symbols, indicators, events
  trading_vocab_size = length(trading_vocab)

  {:ok, trading_embeddings} = Embed.random_embedding_table(trading_vocab_size, medical_embed_dim, rng_key)

  # Domain-specific training adapts embeddings to specialized semantics
  ```

  ## Initialization Theory and Alternatives

  ### Xavier vs. Other Initialization Schemes

  **Comparison of Initialization Methods**:
  ```
  Xavier (current):     σ = √(2 / (fan_in + fan_out))
  He initialization:    σ = √(2 / fan_in)          [Better for ReLU]
  Uniform Xavier:       U(-√(6/(fan_in+fan_out)), +√(6/(fan_in+fan_out)))
  Zero initialization:  σ = 0                       [Poor gradient flow]
  Large random:         σ = 1                       [Gradient explosion]
  ```

  **When to Use Each**:
  - **Xavier**: Tanh, sigmoid activation functions (symmetric)
  - **He**: ReLU, LeakyReLU activation functions
  - **Uniform**: When you want bounded initial values
  - **Custom**: Domain-specific initialization (e.g., pre-trained vectors)

  ### Advanced Initialization Strategies
  ```elixir
  # Initialize with pre-trained vectors (transfer learning)
  initialize_with_pretrained = fn vocab, pretrained_path ->
    base_embeddings = load_pretrained_embeddings(pretrained_path)

    # Map vocabulary to pre-trained indices
    for {word, idx} <- vocab do
      if word in pretrained_vocab do
        base_embeddings[pretrained_idx[word]]
      else
        # Random initialization for OOV words
        initialize_oov_embedding(embed_dim, rng_key)
      end
    end
  end
  ```

  ## Training Considerations

  ### Embedding Learning Dynamics

  ```elixir
  # Embeddings evolve during training to capture semantic structure
  monitor_embedding_evolution = fn embeddings_history ->
    # Track how embeddings change over training
    for epoch <- 1..length(embeddings_history) do
      embeddings = embeddings_history[epoch]

      # Measure embedding variance (starts high, stabilizes)
      variance = Nx.var(embeddings)

      # Measure nearest neighbor stability
      stability = compute_nn_stability(embeddings)

      IO.puts("Epoch \#{epoch}: variance=\#{variance}, stability=\#{stability}")
    end
  end
  ```

  ### Memory Management for Large Vocabularies

  ```elixir
  # Strategies for handling very large embedding tables
  handle_large_vocab = fn vocab_size when vocab_size > 1_000_000 ->
    # Option 1: Hierarchical embeddings
    # Option 2: Hashing trick
    # Option 3: Adaptive softmax
    # Option 4: Sparse embeddings

    # Simple hierarchical approach
    cluster_size = 10_000
    num_clusters = div(vocab_size, cluster_size)

    # Cluster-level embeddings + within-cluster embeddings
    {:ok, cluster_embeddings} = Embed.random_embedding_table(num_clusters, embed_dim, rng_key)
    {:ok, local_embeddings} = Embed.random_embedding_table(cluster_size, embed_dim, rng_key)

    {cluster_embeddings, local_embeddings}
  end
  ```

  ## Performance Optimization

  ### Memory-Efficient Initialization

  ```elixir
  # For very large embedding tables, consider sparse initialization
  create_sparse_embeddings = fn vocab_size, embed_dim, sparsity_ratio ->
    # Initialize only non-zero elements to save memory
    num_nonzero = round(vocab_size * embed_dim * (1 - sparsity_ratio))

    # Sparse tensor implementation would go here
    # Current Nx doesn't have native sparse tensors
    IO.puts("Would create sparse embedding table with \#{num_nonzero} non-zero elements")
  end
  ```

  ### Reproducibility Best Practices

  ```elixir
  # Ensure deterministic initialization across runs
  setup_reproducible_embeddings = fn base_seed ->
    # Create deterministic key sequence
    keys = for i <- 0..num_embedding_tables-1 do
      Nx.Random.key(base_seed + i)
    end

    # Use different keys for different embedding types
    {word_key, char_key, pos_key} = {hd(keys), Enum.at(keys, 1), Enum.at(keys, 2)}

    word_embeddings = Embed.random_embedding_table(word_vocab_size, embed_dim, word_key)
    char_embeddings = Embed.random_embedding_table(char_vocab_size, char_embed_dim, char_key)
    pos_embeddings = Embed.random_embedding_table(max_seq_len, embed_dim, pos_key)

    {word_embeddings, char_embeddings, pos_embeddings}
  end
  ```

  ## Integration with Training Frameworks

  ### Gradient-Based Learning

  ```elixir
  # Embeddings participate in end-to-end training
  defmodule EmbeddingLayer do
    defstruct [:weight, :vocab_size, :embed_dim]

    def init(vocab_size, embed_dim, rng_key) do
      {:ok, weight} = Embed.random_embedding_table(vocab_size, embed_dim, rng_key)
      %EmbeddingLayer{weight: weight, vocab_size: vocab_size, embed_dim: embed_dim}
    end

    def forward(layer, indices) do
      Embed.lookup(layer.weight, indices)
    end

    def update(layer, gradients, learning_rate) do
      new_weight = Nx.subtract(layer.weight, Nx.multiply(gradients, learning_rate))
      %EmbeddingLayer{layer | weight: new_weight}
    end
  end
  ```

  ## Statistical Analysis

  ### Embedding Quality Metrics

  ```elixir
  analyze_embedding_quality = fn embeddings ->
    # Isotropy: How uniformly distributed are embeddings in space?
    isotropy_score = compute_isotropy(embeddings)

    # Orthogonality: How orthogonal are embedding dimensions?
    orthogonality_score = compute_orthogonality(embeddings)

    # Concentration: Are embeddings clustered or dispersed?
    concentration_score = compute_concentration(embeddings)

    %{
      isotropy: isotropy_score,
      orthogonality: orthogonality_score,
      concentration: concentration_score
    }
  end
  ```

  ## Error Conditions and Validation

  ### Parameter Range Validation

  ```elixir
  # Vocabulary size constraints
  case vocab_size do
    n when n < 1 -> {:error, "Vocabulary size must be positive"}
    n when n > 10_000_000 -> {:error, "Vocabulary size too large for memory"}
    _valid -> :ok
  end

  # Embedding dimension constraints
  case embed_dim do
    d when d < 1 -> {:error, "Embedding dimension must be positive"}
    d when d > 10_000 -> {:error, "Embedding dimension too large"}
    _valid -> :ok
  end
  ```

  ## Integration Points

  - **lookup/2**: Use created embedding table for token-to-vector mapping
  - **positional_encoding/3**: Combine with positional information for sequences
  - **one_hot/1**: Alternative sparse representation for small vocabularies
  - **Normalize.zscore_with_stats/2**: Normalize embeddings if needed for stability
  - **PCA.fit/3**: Analyze embedding space structure and reduce dimensionality
  """
  @spec random_embedding_table(pos_integer(), pos_integer(), Nx.Random.key()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def random_embedding_table(vocab_size, embed_dim, rng_key) do
    with {:ok, vocab_size} <- Validate.positive_integer(vocab_size),
         {:ok, embed_dim} <- Validate.positive_integer(embed_dim),
         {:ok, rng_key} <- Validate.rng_state(rng_key) do
      try do
        # Create random embedding table with Xavier initialization
        scale = :math.sqrt(2.0 / (vocab_size + embed_dim))
        {embeddings, _new_key} =
          Nx.Random.normal(rng_key, shape: {vocab_size, embed_dim})

        embeddings = Nx.multiply(embeddings, scale)
        {:ok, embeddings}
      rescue
        e -> {:error, "Embedding table creation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Perform efficient embedding lookup to convert discrete tokens into dense vector representations.

  Retrieves learned dense vectors from an embedding table using integer indices,
  converting discrete categorical tokens into continuous representations suitable
  for neural network processing. This is the core operation for transforming
  vocabulary items into trainable vector spaces.

  ## Mathematical Operation

  **Embedding Lookup**: E(i) = embedding_table[i, :]

  For batch processing:
  ```
  Input:  indices ∈ ℕ^(B×S)     (batch_size × seq_length)
  Table:  E ∈ ℝ^(V×D)          (vocab_size × embed_dim)
  Output: embeddings ∈ ℝ^(B×S×D) (batch_size × seq_length × embed_dim)

  where embeddings[b,s,:] = E[indices[b,s], :]
  ```

  **Computational Properties**:
  - **Time**: O(B×S) for batch lookup (constant per token)
  - **Memory**: O(B×S×D) for output tensor
  - **Differentiable**: Gradients flow back to embedding table during training
  - **Efficient**: Direct indexing without matrix multiplication

  ## Parameters

  - `embedding_table` - Pre-trained or initialized embedding matrix
    - **Shape**: [vocab_size, embed_dim]
    - **Type**: Float tensor (typically Float32)
    - **Content**: Dense vectors learned or randomly initialized
    - **Origin**: From random_embedding_table/3 or loaded pre-trained embeddings

  - `indices` - Token indices for vocabulary lookup
    - **Shape**: [batch_size], [seq_length], or [batch_size, seq_length]
    - **Type**: Integer tensor (non-negative integers)
    - **Range**: 0 ≤ indices[i] < vocab_size (must be valid vocabulary indices)
    - **Content**: Mappings from tokens to vocabulary positions

  ## Returns

  - `{:ok, embeddings}` - Dense vector representations
    - **Shape**: Matches indices shape + [embed_dim]
      - 1D indices [N] → [N, embed_dim]
      - 2D indices [B, S] → [B, S, embed_dim]
    - **Type**: Same as embedding_table (typically Float32)
    - **Gradients**: Connected to embedding_table for backpropagation

  - `{:error, reason}` - Index out of bounds or tensor compatibility issues

  ## Examples

      # Single token lookup
      iex> vocab_size = 1000
      iex> embed_dim = 128
      iex> rng_key = Nx.Random.key(42)
      iex> {:ok, embedding_table} = Embed.random_embedding_table(vocab_size, embed_dim, rng_key)
      iex>
      iex> # Look up single token
      iex> token_id = Nx.tensor([42])  # "hello" → token 42
      iex> {:ok, token_embedding} = Embed.lookup(embedding_table, token_id)
      iex> Nx.shape(token_embedding)
      {1, 128}

      # Batch of tokens
      iex> batch_tokens = Nx.tensor([10, 25, 67, 123])  # ["the", "cat", "sat", "down"]
      iex> {:ok, batch_embeddings} = Embed.lookup(embedding_table, batch_tokens)
      iex> Nx.shape(batch_embeddings)
      {4, 128}

      # Sequence of tokens (sentence)
      iex> sentence_tokens = Nx.tensor([[1, 45, 123, 67, 2]])  # ["<start>", "hello", "world", "!", "<end>"]
      iex> {:ok, sequence_embeddings} = Embed.lookup(embedding_table, sentence_tokens)
      iex> Nx.shape(sequence_embeddings)
      {1, 5, 128}  # batch=1, sequence=5, embedding=128

      # Batch of sequences (multiple sentences)
      iex> batch_sequences = Nx.tensor([
      ...>   [1, 45, 123, 2],      # "hello world"
      ...>   [1, 67, 89, 2]        # "goodbye friend"
      ...> ])
      iex> {:ok, batch_seq_embeddings} = Embed.lookup(embedding_table, batch_sequences)
      iex> Nx.shape(batch_seq_embeddings)
      {2, 4, 128}  # batch=2, max_seq=4, embedding=128

  ## Practical Applications

  ### Transformer Language Model Input

  ```elixir
  # Complete transformer input preparation
  prepare_transformer_batch = fn sentences, vocab, embedding_table ->
    # Tokenize sentences
    tokenized = Enum.map(sentences, &tokenize(&1, vocab))

    # Pad to same length
    max_length = Enum.map(tokenized, &length/1) |> Enum.max()
    padded_tokens = Enum.map(tokenized, &pad_sequence(&1, max_length, vocab["<pad>"]))

    # Convert to tensor
    token_tensor = Nx.tensor(padded_tokens)

    # Lookup embeddings
    {:ok, token_embeddings} = Embed.lookup(embedding_table, token_tensor)

    # Add positional encoding
    {:ok, pos_encoding} = Embed.positional_encoding(max_length, embed_dim)
    pos_broadcasted = Nx.broadcast(pos_encoding, Nx.shape(token_embeddings))

    # Final transformer input
    transformer_input = Nx.add(token_embeddings, pos_broadcasted)
    transformer_input
  end

  # Usage
  sentences = ["Hello world", "How are you", "Goodbye friend"]
  transformer_input = prepare_transformer_batch(sentences, vocabulary, word_embeddings)
  ```

  ### Recommendation System Item Lookup

  ```elixir
  # E-commerce recommendation with item embeddings
  user_history = [123, 456, 789, 234]  # Product IDs user interacted with
  candidate_items = [111, 222, 333, 444, 555]  # Items to score

  # Look up embeddings for user's history
  {:ok, history_embeddings} = Embed.lookup(item_embedding_table, Nx.tensor(user_history))

  # Compute user profile as average of history
  user_profile = Nx.mean(history_embeddings, axes: [0])

  # Look up candidate item embeddings
  {:ok, candidate_embeddings} = Embed.lookup(item_embedding_table, Nx.tensor(candidate_items))

  # Compute recommendation scores via dot product
  recommendation_scores = Nx.dot(candidate_embeddings, user_profile)

  # Rank items by score
  ranked_indices = Nx.argsort(recommendation_scores, direction: :desc)
  top_recommendations = Nx.take(Nx.tensor(candidate_items), ranked_indices)
  ```

  ### Multi-Language Cross-Lingual Embeddings

  ```elixir
  # Shared embedding space for multiple languages
  english_tokens = [45, 123, 67]    # "hello world"
  spanish_tokens = [145, 223, 167]  # "hola mundo"
  french_tokens = [245, 323, 267]   # "bonjour monde"

  # All languages map to same embedding space
  {:ok, en_embeddings} = Embed.lookup(multilingual_table, Nx.tensor(english_tokens))
  {:ok, es_embeddings} = Embed.lookup(multilingual_table, Nx.tensor(spanish_tokens))
  {:ok, fr_embeddings} = Embed.lookup(multilingual_table, Nx.tensor(french_tokens))

  # Cross-lingual similarity via dot products
  en_es_similarity = Nx.dot(en_embeddings[0], es_embeddings[0])  # "hello" vs "hola"
  en_fr_similarity = Nx.dot(en_embeddings[0], fr_embeddings[0])  # "hello" vs "bonjour"
  ```

  ### Dynamic Vocabulary with OOV Handling

  ```elixir
  # Handle out-of-vocabulary tokens gracefully
  unk_token_id = 0  # Reserved for unknown tokens
  vocabulary_mapping = %{"the" => 1, "cat" => 2, "sat" => 3}

  safe_token_lookup = fn tokens, vocab_map, embedding_table ->
    # Map tokens to IDs with UNK fallback
    token_ids = Enum.map(tokens, fn token ->
      Map.get(vocab_map, token, unk_token_id)
    end)

    # Lookup embeddings
    {:ok, embeddings} = Embed.lookup(embedding_table, Nx.tensor(token_ids))

    # Track OOV rate for monitoring
    oov_count = Enum.count(token_ids, &(&1 == unk_token_id))
    oov_rate = oov_count / length(token_ids)

    {embeddings, oov_rate}
  end

  # Usage
  input_tokens = ["the", "unknown_word", "cat", "another_unknown"]
  {embeddings, oov_rate} = safe_token_lookup(input_tokens, vocabulary_mapping, embedding_table)
  IO.puts("OOV rate: \#{Float.round(oov_rate * 100, 1)}%")
  ```

  ### Hierarchical Embeddings for Structured Data

  ```elixir
  # Product category hierarchy: category → subcategory → item
  category_embeddings = create_category_embedding_table()
  subcategory_embeddings = create_subcategory_embedding_table()
  item_embeddings = create_item_embedding_table()

  # Lookup at each level
  product_data = %{category_id: 5, subcategory_id: 23, item_id: 1547}

  {:ok, cat_emb} = Embed.lookup(category_embeddings, Nx.tensor([product_data.category_id]))
  {:ok, subcat_emb} = Embed.lookup(subcategory_embeddings, Nx.tensor([product_data.subcategory_id]))
  {:ok, item_emb} = Embed.lookup(item_embeddings, Nx.tensor([product_data.item_id]))

  # Combine hierarchical information
  hierarchical_representation = Nx.concatenate([cat_emb, subcat_emb, item_emb], axis: 1)
  ```

  ## Advanced Lookup Patterns

  ### Attention-Based Embedding Aggregation

  ```elixir
  # Weighted combination of multiple embeddings
  context_tokens = [45, 67, 123, 89]  # Context words
  target_token = 156                   # Word to disambiguate

  {:ok, context_embeddings} = Embed.lookup(embedding_table, Nx.tensor(context_tokens))
  {:ok, target_embedding} = Embed.lookup(embedding_table, Nx.tensor([target_token]))

  # Compute attention weights
  attention_scores = Nx.dot(context_embeddings, Nx.transpose(target_embedding))
  attention_weights = Nx.softmax(attention_scores)

  # Weighted context representation
  weighted_context = Nx.sum(
    Nx.multiply(context_embeddings,
               Nx.broadcast(attention_weights, Nx.shape(context_embeddings))),
    axes: [0]
  )

  # Contextualized target embedding
  contextualized_target = Nx.add(target_embedding, weighted_context)
  ```

  ### Sparse Embedding Lookup (Conceptual)

  ```elixir
  # For very large vocabularies, consider sparse lookups
  sparse_embedding_lookup = fn indices, embedding_table ->
    # Only compute embeddings for unique indices to save computation
    unique_indices = Nx.unique(Nx.flatten(indices))
    {:ok, unique_embeddings} = Embed.lookup(embedding_table, unique_indices)

    # Create lookup map
    unique_to_embedding = create_index_to_embedding_map(unique_indices, unique_embeddings)

    # Map original indices to embeddings
    result_embeddings = map_indices_to_embeddings(indices, unique_to_embedding)
    result_embeddings
  end
  ```

  ## Performance Optimization

  ### Memory-Efficient Batch Processing

  ```elixir
  # Process large sequences in chunks to manage memory
  process_long_sequences = fn long_sequences, embedding_table, chunk_size ->
    chunked_results = for sequence_chunk <- Enum.chunk_every(long_sequences, chunk_size) do
      {:ok, chunk_embeddings} = Embed.lookup(embedding_table, Nx.tensor(sequence_chunk))
      chunk_embeddings
    end

    # Concatenate results
    Nx.concatenate(chunked_results, axis: 0)
  end
  ```

  ### GPU Memory Management

  ```elixir
  # For very large embedding tables on GPU
  gpu_efficient_lookup = fn indices, large_embedding_table ->
    # Move only relevant embedding rows to GPU
    unique_indices = Nx.unique(Nx.flatten(indices))
    relevant_embeddings = Nx.take(large_embedding_table, unique_indices)

    # Perform lookup on smaller tensor
    # Remap indices to smaller table
    remapped_indices = remap_to_smaller_table(indices, unique_indices)
    {:ok, embeddings} = Embed.lookup(relevant_embeddings, remapped_indices)

    embeddings
  end
  ```

  ## Error Handling and Debugging

  ### Index Validation

  ```elixir
  validate_indices = fn indices, vocab_size ->
    # Check for negative indices
    negative_mask = Nx.less(indices, 0)
    if Nx.any(negative_mask) do
      {:error, "Negative indices found"}
    else
      # Check for out-of-bounds indices
      oob_mask = Nx.greater_equal(indices, vocab_size)
      if Nx.any(oob_mask) do
        {:error, "Indices exceed vocabulary size"}
      else
        {:ok, :valid}
      end
    end
  end
  ```

  ### Embedding Quality Diagnostics

  ```elixir
  diagnose_embeddings = fn embedding_table ->
    # Check for degenerate embeddings (all zeros, all same value)
    embedding_norms = Nx.LinAlg.norm(embedding_table, axes: [1])
    zero_embeddings = Nx.equal(embedding_norms, 0) |> Nx.sum()

    # Check for extreme values
    max_abs_value = Nx.abs(embedding_table) |> Nx.max()
    extreme_values = Nx.greater(Nx.abs(embedding_table), 10.0) |> Nx.sum()

    %{
      zero_embeddings: Nx.to_number(zero_embeddings),
      max_abs_value: Nx.to_number(max_abs_value),
      extreme_values: Nx.to_number(extreme_values)
    }
  end
  ```

  ## Training Integration

  ### Gradient Flow Analysis

  ```elixir
  # Embeddings participate in backpropagation
  analyze_embedding_gradients = fn embedding_gradients ->
    # Check gradient magnitudes
    grad_norms = Nx.LinAlg.norm(embedding_gradients, axes: [1])

    # Identify embeddings with large/small gradients
    large_gradients = Nx.greater(grad_norms, 1.0) |> Nx.sum()
    small_gradients = Nx.less(grad_norms, 0.001) |> Nx.sum()

    %{
      large_gradient_count: Nx.to_number(large_gradients),
      small_gradient_count: Nx.to_number(small_gradients),
      mean_gradient_norm: Nx.mean(grad_norms) |> Nx.to_number()
    }
  end
  ```

  ### Embedding Evolution Tracking

  ```elixir
  # Monitor how embeddings change during training
  track_embedding_changes = fn old_embeddings, new_embeddings ->
    # Compute cosine similarity between old and new embeddings
    old_norms = Nx.LinAlg.norm(old_embeddings, axes: [1], keep_axes: true)
    new_norms = Nx.LinAlg.norm(new_embeddings, axes: [1], keep_axes: true)

    dot_products = Nx.sum(Nx.multiply(old_embeddings, new_embeddings), axes: [1])
    cosine_similarities = Nx.divide(dot_products, Nx.multiply(old_norms, new_norms))

    # Average cosine similarity indicates embedding stability
    avg_similarity = Nx.mean(cosine_similarities) |> Nx.to_number()

    %{average_cosine_similarity: avg_similarity}
  end
  ```

  ## Integration Points

  - **random_embedding_table/3**: Creates the embedding table used here
  - **positional_encoding/3**: Often combined with token embeddings
  - **one_hot/1**: Alternative sparse representation method
  - **Normalize.zscore_with_stats/2**: Normalize embeddings for numerical stability
  - **PCA.fit/3**: Analyze and reduce embedding dimensionality
  - **Calibration.Platt.fit/3**: Calibrate outputs from embedding-based models
  """
  @spec lookup(Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def lookup(embedding_table, indices) do
    with {:ok, embedding_table} <- Validate.tensor(embedding_table),
         {:ok, embedding_table} <- Validate.tensor_rank(embedding_table, 2),
         {:ok, indices} <- Validate.tensor(indices) do
      try do
        # Use Nx.take for embedding lookup
        embeddings = Nx.take(embedding_table, indices)
        {:ok, embeddings}
      rescue
        e -> {:error, "Embedding lookup failed: #{Exception.message(e)}"}
      end
    end
  end
end
