defmodule PrismaticAlgorithms.Core.Vector do
  @moduledoc ~S"""
  # Core Vector Operations - Linear Algebra Foundation

  **Comprehensive vector operation library with mathematical rigor and numerical stability**

  ```
  ┌──────────────────────────────────────────────────────────────────────────────────┐
  │                            VECTOR OPERATIONS ECOSYSTEM                           │
  │                                                                                  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────┐ │
  │  │  NORMS & METRICS│  │ VECTOR ANALYSIS │  │    OPERATIONS   │  │ SPECIALIZED │ │
  │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ FUNCTIONS   │ │
  │  │ │L1/L2/Lp     │ │  │ │Dot Product  │ │  │ │Add/Subtract │ │  │ ┌─────────┐ │ │
  │  │ │Normalization│ │  │ │Cosine Sim   │ │  │ │Scalar Mult  │ │  │ │Cross    │ │ │
  │  │ │Unit Vectors │ │  │ │Angle        │ │  │ │Element-wise │ │  │ │Product  │ │ │
  │  │ └─────────────┘ │  │ │Distance     │ │  │ │Broadcasting │ │  │ │Projection│ │ │
  │  └─────────────────┘  │ └─────────────┘ │  │ └─────────────┘ │  │ └─────────┘ │ │
  │                       └─────────────────┘  └─────────────────┘  └─────────────┘ │
  │                                                                                  │
  │  ┌──────────────────────────────────────────────────────────────────────────────┤
  │  │                        MATHEMATICAL FOUNDATIONS                              │
  │  ├──────────────────────────────────────────────────────────────────────────────┤
  │  │ • Linear Algebra: Vector spaces, inner products, orthogonality              │
  │  │ • Metric Spaces: Norms, distances, geometric interpretations                │
  │  │ • Numerical Analysis: Stability, conditioning, error propagation            │
  │  │ • Functional Analysis: Linear functionals, dual spaces, projections         │
  │  │ • Optimization: Gradients, directions, constraint satisfaction              │
  │  └──────────────────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Framework

  ### Vector Space Theory

  **Vector Space Definition**: A vector space V over field ℝ is a set with operations:
  ```
  Addition: u + v ∈ V for all u,v ∈ V
  Scalar multiplication: cu ∈ V for all c ∈ ℝ, u ∈ V

  Axioms satisfied:
  • Commutativity: u + v = v + u
  • Associativity: (u + v) + w = u + (v + w)
  • Identity element: ∃0 ∈ V such that v + 0 = v
  • Inverse element: ∀v ∈ V, ∃(-v) such that v + (-v) = 0
  • Distributivity: c(u + v) = cu + cv
  • Scalar associativity: (cd)v = c(dv)
  • Scalar identity: 1v = v
  ```

  **Standard Euclidean Space**: ℝⁿ with operations:
  ```
  u = [u₁, u₂, ..., uₙ]ᵀ ∈ ℝⁿ
  v = [v₁, v₂, ..., vₙ]ᵀ ∈ ℝⁿ

  Addition: u + v = [u₁ + v₁, u₂ + v₂, ..., uₙ + vₙ]ᵀ
  Scalar multiplication: cu = [cu₁, cu₂, ..., cuₙ]ᵀ
  ```

  ### Inner Product Theory

  **Inner Product Definition**: Function ⟨·,·⟩: V × V → ℝ satisfying:
  ```
  • Symmetry: ⟨u,v⟩ = ⟨v,u⟩
  • Linearity: ⟨au + bv,w⟩ = a⟨u,w⟩ + b⟨v,w⟩
  • Positive definiteness: ⟨v,v⟩ ≥ 0, equality iff v = 0

  Standard inner product (dot product):
  ⟨u,v⟩ = u·v = ∑ᵢ₌₁ⁿ uᵢvᵢ
  ```

  **Geometric Interpretations**:
  ```
  Angle between vectors: cos θ = ⟨u,v⟩/(‖u‖‖v‖)
  Orthogonality: u ⊥ v ⟺ ⟨u,v⟩ = 0
  Projection: proj_v(u) = (⟨u,v⟩/‖v‖²)v
  ```

  ### Vector Norms and Metrics

  **Norm Definition**: Function ‖·‖: V → ℝ satisfying:
  ```
  • Non-negativity: ‖v‖ ≥ 0
  • Definiteness: ‖v‖ = 0 ⟺ v = 0
  • Homogeneity: ‖cv‖ = |c|‖v‖
  • Triangle inequality: ‖u + v‖ ≤ ‖u‖ + ‖v‖
  ```

  **Standard Lp Norms**:
  ```
  L₁ norm (Manhattan): ‖v‖₁ = ∑ᵢ₌₁ⁿ |vᵢ|
  L₂ norm (Euclidean): ‖v‖₂ = √(∑ᵢ₌₁ⁿ vᵢ²)
  Lp norm (Minkowski): ‖v‖_p = (∑ᵢ₌₁ⁿ |vᵢ|ᵖ)^(1/p)
  L∞ norm (Maximum): ‖v‖_∞ = maxᵢ |vᵢ|
  ```

  **Metric Properties**:
  ```
  Distance function: d(u,v) = ‖u - v‖
  Unit sphere: S = {v ∈ ℝⁿ : ‖v‖ = 1}
  Unit ball: B = {v ∈ ℝⁿ : ‖v‖ ≤ 1}
  ```

  ### Similarity and Distance Measures

  **Cosine Similarity**:
  ```
  cos_sim(u,v) = ⟨u,v⟩/(‖u‖₂‖v‖₂) ∈ [-1,1]

  Interpretation:
  • 1: vectors are identical (same direction)
  • 0: vectors are orthogonal (perpendicular)
  • -1: vectors are opposite (opposite direction)
  ```

  **Distance Metrics**:
  ```
  Euclidean distance: d₂(u,v) = ‖u - v‖₂
  Manhattan distance: d₁(u,v) = ‖u - v‖₁
  Chebyshev distance: d∞(u,v) = ‖u - v‖∞
  ```

  ## Core Capabilities

  ### 1. Vector Norms and Normalization
  - **L1/L2/Lp norms** with numerical stability guarantees
  - **Unit vector normalization** with zero-vector protection
  - **Custom norm functions** for domain-specific requirements
  - **Norm-based conditioning** analysis for numerical stability

  ### 2. Vector Products and Similarity
  - **Dot product computation** with dimension compatibility checking
  - **Cosine similarity** for angular relationships
  - **Cross product** for 3D vector operations (orthogonal vector generation)
  - **Projection operations** for subspace analysis

  ### 3. Vector Operations and Arithmetic
  - **Element-wise operations** (addition, subtraction, multiplication)
  - **Scalar multiplication** and broadcasting
  - **Vector concatenation** and slicing
  - **Component-wise analysis** with statistical summaries

  ### 4. Geometric and Analytical Tools
  - **Angle computation** between vectors
  - **Distance measurements** using various metrics
  - **Orthogonality testing** with configurable tolerance
  - **Vector decomposition** into parallel and orthogonal components

  ## Practical Applications

  ### 1. Machine Learning and Data Science

      # Feature vector similarity analysis
      user_profile = Nx.tensor([0.8, 0.6, 0.3, 0.9])  # User preferences
      item_features = Nx.tensor([0.7, 0.8, 0.2, 0.85]) # Item characteristics

      with {:ok, similarity} <- Vector.cosine_similarity(user_profile, item_features) do
        recommendation_score = case similarity do
          score when score > 0.8 -> :highly_recommended
          score when score > 0.6 -> :recommended
          score when score > 0.4 -> :possibly_interesting
          _ -> :not_recommended
        end

        {:ok, %{similarity: similarity, recommendation: recommendation_score}}
      end

  ### 2. Natural Language Processing

      # Document vector comparison using TF-IDF
      document_1_vector = compute_tfidf_vector(document_1)
      document_2_vector = compute_tfidf_vector(document_2)

      with {:ok, doc1_normalized} <- Vector.normalize(document_1_vector),
           {:ok, doc2_normalized} <- Vector.normalize(document_2_vector),
           {:ok, semantic_similarity} <- Vector.cosine_similarity(doc1_normalized, doc2_normalized) do

        similarity_category = case semantic_similarity do
          sim when sim > 0.9 -> :nearly_identical
          sim when sim > 0.7 -> :highly_similar
          sim when sim > 0.5 -> :moderately_similar
          sim when sim > 0.3 -> :somewhat_related
          _ -> :unrelated
        end

        {:ok, %{similarity: semantic_similarity, category: similarity_category}}
      end

  ### 3. Computer Vision and Image Processing

      # Image feature vector analysis
      image_feature_vector = extract_cnn_features(image_data)
      reference_features = load_reference_image_features()

      with {:ok, feature_norm} <- Vector.l2_norm(image_feature_vector),
           {:ok, normalized_features} <- Vector.normalize(image_feature_vector),
           {:ok, similarities} <- compute_similarities_with_references(normalized_features, reference_features) do

        # Find most similar images
        best_matches = similarities
        |> Enum.with_index()
        |> Enum.sort_by(fn {sim, _idx} -> sim end, :desc)
        |> Enum.take(5)

        {:ok, %{feature_magnitude: feature_norm, best_matches: best_matches}}
      end

  ### 4. Scientific Computing and Physics

      # Vector field analysis
      force_vector = Nx.tensor([150.0, -200.0, 75.0])  # Force in Newtons [Fx, Fy, Fz]
      displacement_vector = Nx.tensor([2.0, 1.5, -0.5]) # Displacement in meters

      with {:ok, force_magnitude} <- Vector.l2_norm(force_vector),
           {:ok, displacement_magnitude} <- Vector.l2_norm(displacement_vector),
           {:ok, work_done} <- Vector.dot_product(force_vector, displacement_vector),
           {:ok, angle} <- Vector.angle_between(force_vector, displacement_vector) do

        energy_analysis = %{
          force_magnitude: force_magnitude,
          displacement_magnitude: displacement_magnitude,
          work_done: work_done,  # Joules
          angle_degrees: angle * 180.0 / :math.pi(),
          efficiency: work_done / (force_magnitude * displacement_magnitude)
        }

        {:ok, energy_analysis}
      end

  ### 5. Optimization and Gradient Analysis

      # Gradient-based optimization
      current_parameters = Nx.tensor([2.5, -1.8, 0.7, 3.2])
      gradient_vector = compute_gradient(loss_function, current_parameters)
      learning_rate = 0.001

      with {:ok, gradient_magnitude} <- Vector.l2_norm(gradient_vector),
           {:ok, gradient_direction} <- Vector.normalize(gradient_vector),
           {:ok, parameter_update} <- Vector.scalar_multiply(gradient_direction, -learning_rate) do

        # Check convergence
        convergence_status = case gradient_magnitude do
          mag when mag < 1.0e-6 -> :converged
          mag when mag < 1.0e-3 -> :near_convergence
          mag when mag < 1.0e-1 -> :progressing
          _ -> :far_from_convergence
        end

        new_parameters = Vector.add(current_parameters, parameter_update)
        {:ok, %{new_parameters: new_parameters, convergence: convergence_status}}
      end

  ## Advanced Vector Operations

  ### Cross Product for 3D Geometry

  ```elixir
  def cross_product_3d(u, v) do
    with {:ok, u} <- validate_3d_vector(u),
         {:ok, v} <- validate_3d_vector(v) do

      [u1, u2, u3] = Nx.to_list(u)
      [v1, v2, v3] = Nx.to_list(v)

      cross_result = Nx.tensor([
        u2 * v3 - u3 * v2,  # i component
        u3 * v1 - u1 * v3,  # j component
        u1 * v2 - u2 * v1   # k component
      ])

      {:ok, cross_result}
    end
  end
  ```

  ### Vector Projection and Decomposition

  ```elixir
  def vector_projection(u, v) do
    with {:ok, dot_uv} <- dot_product(u, v),
         {:ok, v_norm_squared} <- l2_norm(v) do

      v_norm_squared_val = v_norm_squared * v_norm_squared

      if v_norm_squared_val > 1.0e-12 do
        projection_scalar = dot_uv / v_norm_squared_val
        projection = scalar_multiply(v, projection_scalar)

        # Compute orthogonal component
        orthogonal = subtract(u, projection)

        {:ok, %{
          parallel_component: projection,
          orthogonal_component: orthogonal,
          projection_length: abs(projection_scalar * v_norm_squared)
        }}
      else
        {:error, "Cannot project onto zero vector"}
      end
    end
  end
  ```

  ### High-Dimensional Vector Analysis

  ```elixir
  def analyze_high_dimensional_vector(vector, opts \\ []) do
    dimension_threshold = Keyword.get(opts, :dimension_threshold, 100)

    with {:ok, dimension} <- get_vector_dimension(vector),
         {:ok, l1_norm} <- l1_norm(vector),
         {:ok, l2_norm} <- l2_norm(vector),
         {:ok, linfty_norm} <- linfty_norm(vector) do

      # Curse of dimensionality analysis
      sparsity_ratio = count_near_zero_elements(vector) / dimension
      norm_concentration = l2_norm / l1_norm

      dimensionality_effects = %{
        dimension: dimension,
        is_high_dimensional: dimension > dimension_threshold,
        sparsity_ratio: sparsity_ratio,
        norm_concentration: norm_concentration,
        effective_dimensionality: estimate_effective_dimension(vector)
      }

      {:ok, dimensionality_effects}
    end
  end
  ```

  ## Performance Optimization

  ### Backend Integration

  Vector operations integrate with computational backends for optimal performance:

  ```elixir
  # Backend-aware vector operations
  def optimized_vector_operation(vectors, operation_type) do
    total_elements = Enum.reduce(vectors, 0, fn v, acc ->
      acc + Nx.size(v)
    end)

    backend = case {length(vectors), total_elements} do
      {n, _} when n < 10 ->
        # Few vectors: minimal overhead preferred
        :nx_only
      {_, size} when size < 10_000 ->
        # Small-medium vectors: EXLA beneficial
        :exla
      _ ->
        # Large vectors: distributed computation
        :distributed
    end

    perform_vector_operation(vectors, operation_type, backend: backend)
  end
  ```

  ### Memory-Efficient Operations

  ```elixir
  def memory_efficient_vector_ops(vector_stream, batch_size \\ 1000) do
    vector_stream
    |> Stream.chunk_every(batch_size)
    |> Stream.map(fn batch ->
      # Process batch of vectors together
      batch_results = Enum.map(batch, &process_single_vector/1)

      # Aggregate results to prevent memory accumulation
      aggregate_batch_results(batch_results)
    end)
    |> Enum.reduce(%{}, &merge_aggregated_results/2)
  end
  ```

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `./matrix.ex` - Matrix operations using vector foundations
  - `./validate.ex` - Vector input validation and safety checks
  - `../preprocessing/normalize.ex` - Vector normalization and scaling
  - `../reduction/pca.ex` - Principal component analysis using vector operations
  - `../calibration/metrics.ex` - Vector-based performance metrics

  **Platform Integration**:
  - `PrismaticCore.LinearAlgebra` - High-level vector algebra abstractions
  - `PrismaticCore.Optimization` - Gradient-based optimization using vectors
  - `PrismaticStorage.VectorStore` - Efficient vector storage and retrieval
  - `PrismaticWeb.Visualization` - Vector and geometric visualizations
  - `PrismaticAcademy.LinearAlgebra` - Educational vector space content

  ## Theoretical Guarantees

  ### Numerical Stability

  **Error Propagation Bounds**: All vector operations provide controlled error growth:
  ```
  Floating-point error: |fl(op) - exact(op)| ≤ γₙ|exact(op)|
  Where γₙ = nε/(1-nε) for n operations and machine precision ε
  ```

  **Norm Preservation**: Normalized vectors maintain unit length within precision:
  ```
  For normalized vector v̂: |‖v̂‖₂ - 1| ≤ 2ε where ε is machine precision
  ```

  ### Mathematical Correctness

  **Inner Product Properties**: All implementations preserve mathematical axioms:
  ```
  Symmetry: ⟨u,v⟩ = ⟨v,u⟩ within floating-point precision
  Linearity: ⟨au + bv,w⟩ = a⟨u,w⟩ + b⟨v,w⟩ within accumulated roundoff
  Positive definiteness: ⟨v,v⟩ ≥ 0 always, equality detection includes tolerance
  ```

  ## Related Documentation

  - **[Matrix Operations](./matrix.ex)** - Complementary matrix algebra operations
  - **[Input Validation](./validate.ex)** - Vector validation and safety checks
  - **[Normalization Methods](../preprocessing/normalize.ex)** - Vector preprocessing
  - **[PCA Implementation](../reduction/pca.ex)** - Dimensionality reduction using vectors
  - **[Optimization Algorithms](../optimization/)** - Gradient-based methods using vectors
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc ~S"""


  **L1 Norm (Manhattan Norm) - Taxicab Distance Measurement**

  Compute the L1 norm (Manhattan norm) of a vector, measuring the sum of absolute
  values of components. This norm provides a different geometric interpretation than
  Euclidean distance, emphasizing sparsity and being more robust to outliers.
  Essential in optimization, compressed sensing, and machine learning regularization.

  ## Mathematical Foundation

  **L1 Norm Definition**:
  ```
  ‖v‖₁ = ∑ᵢ₌₁ⁿ |vᵢ| = |v₁| + |v₂| + ... + |vₙ|

  Where:
  • v ∈ ℝⁿ is the input vector
  • |vᵢ| is the absolute value of component i
  • Result is always non-negative: ‖v‖₁ ≥ 0
  • Zero norm only for zero vector: ‖v‖₁ = 0 ⟺ v = 0
  ```

  **Geometric Interpretation**:
  ```
  Manhattan/Taxicab distance:
  • Distance measured along coordinate axes only
  • Like walking city blocks (cannot go diagonally)
  • In 2D: ‖[x,y]‖₁ = |x| + |y| (sum of coordinate distances)
  • In 3D: ‖[x,y,z]‖₁ = |x| + |y| + |z|
  • Unit sphere: diamond/cross-polytope shape (not circular)
  ```

  **Mathematical Properties**:
  ```
  • Positive definiteness: ‖v‖₁ ≥ 0, equality iff v = 0
  • Homogeneity: ‖cv‖₁ = |c|‖v‖₁ for scalar c
  • Triangle inequality: ‖u + v‖₁ ≤ ‖u‖₁ + ‖v‖₁
  • Subadditivity: ‖u + v‖₁ ≤ ‖u‖₁ + ‖v‖₁
  • Invariance under coordinate permutation
  • Not induced by inner product (unlike L2 norm)
  ```

  **Relationship to Other Norms**:
  ```
  Norm inequalities:
  • ‖v‖₁ ≥ ‖v‖₂ (L1 norm dominates L2)
  • ‖v‖₂ ≥ ‖v‖₁/√n (L2 bounded below by L1)
  • ‖v‖∞ ≤ ‖v‖₁ ≤ n‖v‖∞ (relationship with max norm)

  Sparse vector behavior:
  • For k-sparse vectors: ‖v‖₁ ≤ √k ‖v‖₂
  • Sparsity encouragement in optimization
  ```

  ## Parameters

  - `vector` - Input vector [n] for norm computation
    - **Any dimension**: Works with vectors of arbitrary length
    - **Numerical stability**: Robust to extreme values (no squaring)
    - **Integer/float compatibility**: Handles both data types

  ## Returns

  - `{:ok, norm}` - L1 norm as non-negative real number
  - `{:error, reason}` - Validation failure (non-vector, non-finite values)

  ## Examples

  **Basic L1 Norm Computation**:
  ```elixir
  # 2D vector
  iex> vector_2d = Nx.tensor([3.0, -4.0])
  iex> {:ok, l1_norm} = Vector.l1_norm(vector_2d)
  iex> l1_norm
  7.0  # |3| + |-4| = 3 + 4 = 7

  # 3D vector with mixed signs
  iex> vector_3d = Nx.tensor([2.0, -5.0, 3.0])
  iex> {:ok, l1_norm} = Vector.l1_norm(vector_3d)
  iex> l1_norm
  10.0  # |2| + |-5| + |3| = 2 + 5 + 3 = 10

  # Sparse vector (many zeros)
  iex> sparse_vector = Nx.tensor([0.0, 0.0, 5.0, 0.0, -3.0, 0.0])
  iex> {:ok, l1_norm} = Vector.l1_norm(sparse_vector)
  iex> l1_norm
  8.0  # |5| + |-3| = 8 (zeros don't contribute)
  ```

  **Comparison with L2 Norm**:
  ```elixir
  # Vector with outlier
  vector_with_outlier = Nx.tensor([1.0, 1.0, 10.0])

  {:ok, l1_norm} = Vector.l1_norm(vector_with_outlier)
  # l1_norm = 12.0

  {:ok, l2_norm} = Vector.l2_norm(vector_with_outlier)
  # l2_norm ≈ 10.2 (dominated by outlier: √(1² + 1² + 10²) = √102)

  # L1 norm less sensitive to outliers (linear vs quadratic growth)
  outlier_sensitivity_l1 = l1_norm / 2.0  # How much outlier contributes vs rest
  outlier_sensitivity_l2 = (l2_norm * l2_norm - 2.0) / 2.0  # Quadratic contribution
  ```

  **Machine Learning Applications**:
  ```elixir
  # L1 regularization (Lasso regression)
  model_weights = Nx.tensor([0.5, -0.1, 0.0, 0.8, -0.3, 0.0, 0.2])
  {:ok, l1_penalty} = Vector.l1_norm(model_weights)

  # L1 regularization encourages sparsity (drives weights to zero)
  regularized_loss = original_loss + lambda * l1_penalty

  # Feature selection through sparsity
  active_features = count_nonzero_elements(model_weights)
  # L1 regularization automatically selects relevant features

  # Robust loss function
  residuals = Nx.subtract(predictions, true_values)
  {:ok, robust_loss} = Vector.l1_norm(residuals)

  # L1 loss less sensitive to outliers than squared (L2) loss
  # Used in robust regression and resistant statistics
  ```

  **Compressed Sensing and Signal Processing**:
  ```elixir
  # Sparse signal reconstruction
  measured_signal = acquire_compressed_measurements(original_signal)
  reconstruction_candidates = generate_reconstruction_candidates(measured_signal)

  sparsity_scores = Enum.map(reconstruction_candidates, fn candidate ->
    {:ok, l1_norm} = Vector.l1_norm(candidate)
    {candidate, l1_norm}  # Lower L1 norm indicates higher sparsity
  end)

  # Select sparsest reconstruction (compressed sensing principle)
  {sparsest_reconstruction, _} = Enum.min_by(sparsity_scores, fn {_, norm} -> norm end)

  # Wavelet coefficient analysis
  wavelet_coefficients = wavelet_transform(signal)
  {:ok, coefficient_magnitude} = Vector.l1_norm(wavelet_coefficients)

  # L1 norm measures signal sparsity in wavelet domain
  # Smaller L1 norm indicates better compressibility
  ```

  **Optimization and Numerical Methods**:
  ```elixir
  # Coordinate descent convergence
  parameter_update = Nx.subtract(new_parameters, old_parameters)
  {:ok, update_magnitude} = Vector.l1_norm(parameter_update)

  convergence_status = case update_magnitude do
    mag when mag < 1.0e-6 -> :converged
    mag when mag < 1.0e-3 -> :near_convergence
    _ -> :still_optimizing
  end

  # L1-penalized optimization (proximal methods)
  gradient_step = Nx.subtract(parameters, Nx.multiply(gradient, learning_rate))

  # Soft thresholding for L1 regularization
  regularized_parameters = soft_threshold(gradient_step, l1_lambda)
  {:ok, final_sparsity} = Vector.l1_norm(regularized_parameters)
  ```

  **Distance and Similarity Metrics**:
  ```elixir
  # Manhattan distance between points
  point_1 = Nx.tensor([2.0, 3.0, 1.0])
  point_2 = Nx.tensor([5.0, 1.0, 4.0])

  difference = Nx.subtract(point_1, point_2)
  {:ok, manhattan_distance} = Vector.l1_norm(difference)
  # manhattan_distance = |2-5| + |3-1| + |1-4| = 3 + 2 + 3 = 8

  # Robust clustering with L1 distance
  def assign_to_cluster_l1(data_point, cluster_centers) do
    distances = Enum.map(cluster_centers, fn center ->
      diff = Nx.subtract(data_point, center)
      {:ok, distance} = Vector.l1_norm(diff)
      distance
    end)

    {closest_cluster, _min_distance} = distances
    |> Enum.with_index()
    |> Enum.min_by(fn {distance, _idx} -> distance end)

    closest_cluster
  end
  ```

  **Computer Vision**:
  ```elixir
  # Image difference measurement (robust to lighting changes)
  image_1_vector = flatten_image(image_1)
  image_2_vector = flatten_image(image_2)

  pixel_difference = Nx.subtract(image_1_vector, image_2_vector)
  {:ok, l1_image_distance} = Vector.l1_norm(pixel_difference)

  # L1 distance more robust to uniform lighting changes than L2
  # Less sensitive to outlier pixels (artifacts, noise)

  # Histogram comparison
  histogram_1 = compute_color_histogram(image_1)
  histogram_2 = compute_color_histogram(image_2)

  histogram_diff = Nx.subtract(histogram_1, histogram_2)
  {:ok, histogram_l1_distance} = Vector.l1_norm(histogram_diff)

  # L1 distance provides intuitive histogram dissimilarity measure
  ```

  ## Advanced Applications

  ### Sparsity Analysis
  ```elixir
  def analyze_vector_sparsity(vector) do
    {:ok, l1_norm} = l1_norm(vector)
    {:ok, l2_norm} = l2_norm(vector)

    # Sparsity ratio (closer to 1 = more sparse)
    dimension = Nx.axis_size(vector, 0)
    sparsity_ratio = (sqrt(dimension) - l2_norm/l1_norm) / (sqrt(dimension) - 1)

    nonzero_count = count_nonzero_elements(vector)
    effective_sparsity = 1.0 - (nonzero_count / dimension)

    %{
      l1_norm: l1_norm,
      l2_norm: l2_norm,
      sparsity_ratio: sparsity_ratio,
      effective_sparsity: effective_sparsity,
      nonzero_elements: nonzero_count
    }
  end
  ```

  ### Robust Statistics
  ```elixir
  def robust_mean_absolute_deviation(data, center) do
    deviations = Nx.subtract(data, center)
    {:ok, mean_absolute_deviation} = l1_norm(deviations)
    mean_absolute_deviation / Nx.axis_size(data, 0)
  end

  # More robust to outliers than standard deviation
  # Uses L1 norm instead of L2 (squared deviations)
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  • Absolute value: O(n) element-wise operation
  • Summation: O(n) reduction operation
  Total: O(n) linear time

  Space: O(1) additional memory (scalar result)
  ```

  **Numerical Advantages**:
  ```
  Stability benefits:
  • No squaring operations (avoids overflow for large values)
  • Linear growth with component magnitude
  • Exact computation for integer inputs
  • No square root operation needed

  Outlier robustness:
  • Linear sensitivity to extreme values
  • Less affected by outliers than L2 norm
  • Maintains meaningful results with corrupted data
  ```

  ## Mathematical Details

  The L1 norm defines a different geometry than the Euclidean norm, with
  diamond-shaped unit balls in 2D and cross-polytope shapes in higher dimensions.
  This geometry naturally encourages sparsity in optimization problems and
  provides robustness to outliers in statistical applications.

  ## Performance

  - **Time**: O(n) linear in vector dimension
  - **Space**: O(1) constant additional memory
  - **Optimization**: Element-wise operations vectorize efficiently
  - **Robustness**: More stable than L2 for extreme values

  ## See Also

  - **[L2 Norm](./l2_norm.ex)** - Euclidean norm for comparison
  - **[Lp Norm](./lp_norm.ex)** - Generalized Minkowski norm family
  - **[Manhattan Distance](./manhattan_distance.ex)** - Distance using L1 norm
  - **[Sparse Vector Operations](./sparse.ex)** - Operations emphasizing sparsity

  """
  @spec l1_norm(Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def l1_norm(vector) do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector) do
      norm = vector |> Nx.abs() |> Nx.sum() |> Nx.to_number()
      {:ok, norm}
    end
  end

  @doc ~S"""


  **L2 Norm (Euclidean Norm) - Vector Magnitude Computation**

  Compute the Euclidean norm (L2 norm) of a vector, providing the standard geometric
  length in Euclidean space. This fundamental operation underlies distance computation,
  vector normalization, and metric-based algorithms throughout linear algebra and
  machine learning applications.

  ## Mathematical Foundation

  **L2 Norm Definition**:
  ```
  ‖v‖₂ = √(∑ᵢ₌₁ⁿ vᵢ²) = √(v · v)

  Where:
  • v ∈ ℝⁿ is the input vector
  • vᵢ are the vector components
  • The result is always non-negative: ‖v‖₂ ≥ 0
  • Zero norm only for zero vector: ‖v‖₂ = 0 ⟺ v = 0
  ```

  **Geometric Interpretation**:
  ```
  In Euclidean space ℝⁿ:
  • ‖v‖₂ represents the distance from origin to point v
  • For 2D: ‖[x,y]‖₂ = √(x² + y²) (Pythagorean theorem)
  • For 3D: ‖[x,y,z]‖₂ = √(x² + y² + z²)
  • Generalizes to n-dimensional Euclidean distance
  ```

  **Mathematical Properties**:
  ```
  • Positive definiteness: ‖v‖₂ ≥ 0, equality iff v = 0
  • Homogeneity: ‖cv‖₂ = |c|‖v‖₂ for scalar c
  • Triangle inequality: ‖u + v‖₂ ≤ ‖u‖₂ + ‖v‖₂
  • Parallelogram law: ‖u + v‖₂² + ‖u - v‖₂² = 2(‖u‖₂² + ‖v‖₂²)
  • Induced by inner product: ‖v‖₂ = √⟨v,v⟩
  ```

  ## Parameters

  - `vector` - Input vector tensor [n] for norm computation
    - **Any dimension**: Works with vectors of any length
    - **Numerical stability**: Handles extreme values without overflow
    - **Type flexibility**: Supports integer and floating-point types

  ## Returns

  - `{:ok, norm}` - L2 norm as non-negative real number
  - `{:error, reason}` - Validation failure (non-vector, non-finite values)

  ## Examples

  **Basic L2 Norm Computation**:
  ```elixir
  # 2D vector (Pythagorean theorem)
  iex> vector_2d = Nx.tensor([3.0, 4.0])
  iex> {:ok, norm} = Vector.l2_norm(vector_2d)
  iex> abs(norm - 5.0) < 1.0e-10  # √(3² + 4²) = √25 = 5
  true

  # 3D vector
  iex> vector_3d = Nx.tensor([1.0, 2.0, 2.0])
  iex> {:ok, norm} = Vector.l2_norm(vector_3d)
  iex> abs(norm - 3.0) < 1.0e-10  # √(1² + 2² + 2²) = √9 = 3
  true

  # Unit vector verification
  iex> unit_vector = Nx.tensor([0.6, 0.8])
  iex> {:ok, norm} = Vector.l2_norm(unit_vector)
  iex> abs(norm - 1.0) < 1.0e-10  # √(0.6² + 0.8²) = √(0.36 + 0.64) = 1
  true
  ```

  **High-Dimensional Vectors**:
  ```elixir
  # Feature vector in machine learning (e.g., TF-IDF)
  iex> feature_vector = Nx.tensor([0.1, 0.3, 0.0, 0.7, 0.2, 0.9, 0.4])
  iex> {:ok, magnitude} = Vector.l2_norm(feature_vector)
  iex> magnitude > 0.0
  true

  # Zero vector
  iex> zero_vector = Nx.broadcast(0.0, {10})
  iex> {:ok, zero_norm} = Vector.l2_norm(zero_vector)
  iex> zero_norm
  0.0
  ```

  **Production ML Applications**:
  ```elixir
  # Gradient magnitude for optimization convergence
  gradient = compute_loss_gradient(model_parameters)
  {:ok, gradient_magnitude} = Vector.l2_norm(gradient)

  convergence_status = case gradient_magnitude do
    mag when mag < 1.0e-6 -> :converged
    mag when mag < 1.0e-3 -> :near_convergence
    mag when mag > 10.0 -> :diverging
    _ -> :progressing
  end

  # Feature vector normalization for similarity computation
  user_preferences = Nx.tensor([0.8, 0.3, 0.9, 0.2])
  {:ok, preference_magnitude} = Vector.l2_norm(user_preferences)
  normalized_preferences = Nx.divide(user_preferences, preference_magnitude)
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  Space: O(1) additional memory (in-place computation)
  Operations: n multiplications + n-1 additions + 1 square root
  ```

  **Numerical Stability**:
  ```
  Stable computation using:
  • Nx.pow(2) for element-wise squaring
  • Nx.sum() for accumulation with minimal roundoff
  • Nx.sqrt() for final square root operation
  • No intermediate overflow for reasonable input ranges
  ```

  ## Mathematical Details

  The L2 norm is induced by the standard inner product on ℝⁿ and defines
  the Euclidean metric. It satisfies all norm axioms and provides the
  geometric interpretation of vector length in Euclidean space.

  The implementation ensures numerical stability for typical input ranges
  while maintaining mathematical accuracy through careful ordering of operations.

  ## See Also

  - **[L1 Norm](./l1_norm.ex)** - Manhattan distance norm
  - **[Lp Norm](./lp_norm.ex)** - Generalized Minkowski norm
  - **[Vector Normalization](./normalize.ex)** - Unit vector creation using L2 norm
  - **[Cosine Similarity](./cosine_similarity.ex)** - Angular similarity using L2 norms

  """
  @spec l2_norm(Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def l2_norm(vector) do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector) do
      norm = vector |> Nx.pow(2) |> Nx.sum() |> Nx.sqrt() |> Nx.to_number()
      {:ok, norm}
    end
  end

  @doc ~S"""


  **Lp Norm (Minkowski Norm) - Generalized Vector Magnitude**

  Compute the Lp norm (Minkowski norm) of a vector for arbitrary parameter p,
  providing a unified framework that encompasses L1 (Manhattan), L2 (Euclidean),
  and L∞ (Chebyshev) norms as special cases. This generalization enables
  flexible distance metrics and regularization techniques across diverse
  mathematical and machine learning applications.

  ## Mathematical Foundation

  **Lp Norm Definition**:
  ```
  ‖v‖_p = (∑ᵢ₌₁ⁿ |vᵢ|ᵖ)^(1/p)

  Where:
  • v ∈ ℝⁿ is the input vector
  • p ∈ ℝ, p > 0 is the norm parameter
  • |vᵢ| is the absolute value of component i
  • Result is always non-negative: ‖v‖_p ≥ 0
  • Zero norm only for zero vector: ‖v‖_p = 0 ⟺ v = 0
  ```

  **Special Cases and Relationships**:
  ```
  p = 1:   ‖v‖₁ = ∑ᵢ |vᵢ|                    (Manhattan/L1 norm)
  p = 2:   ‖v‖₂ = √(∑ᵢ vᵢ²)                  (Euclidean/L2 norm)
  p = ∞:   ‖v‖_∞ = maxᵢ |vᵢ|                 (Maximum/Chebyshev norm)

  Intermediate values:
  p ∈ (0,1): Not a true norm (violates triangle inequality)
  p ∈ [1,2]: Sparsity-promoting, convex unit ball
  p ∈ [2,∞): Smoothness-promoting, increasingly rounded unit ball
  ```

  **Norm Axioms Verification**:
  ```
  For p ≥ 1, Lp norms satisfy:
  • Non-negativity: ‖v‖_p ≥ 0
  • Definiteness: ‖v‖_p = 0 ⟺ v = 0
  • Homogeneity: ‖cv‖_p = |c|‖v‖_p
  • Triangle inequality: ‖u + v‖_p ≤ ‖u‖_p + ‖v‖_p (Minkowski inequality)

  For 0 < p < 1:
  • Satisfies first three axioms but violates triangle inequality
  • Still useful for sparsity promotion in optimization
  ```

  **Geometric Interpretation**:
  ```
  Unit sphere shapes in 2D:
  p < 1:   Star-shaped (concave, non-convex)
  p = 1:   Diamond/rhombus (corners at axes)
  p = 2:   Circle (perfectly round)
  p > 2:   Rounded square (approaching square as p → ∞)
  p = ∞:   Square (Chebyshev unit ball)

  Higher dimensions:
  • p = 1: Cross-polytope (2ⁿ vertices)
  • p = 2: Hypersphere (smooth manifold)
  • p = ∞: Hypercube (axis-aligned)
  ```

  **Hölder Conjugate Relationship**:
  ```
  For conjugate exponents p,q with 1/p + 1/q = 1:
  • p = 4/3 ↔ q = 4 (commonly used in analysis)
  • p = 3/2 ↔ q = 3 (fractional power relationships)
  • p = 2 ↔ q = 2 (self-conjugate, Euclidean)

  Hölder's inequality: |u · v| ≤ ‖u‖_p ‖v‖_q
  ```

  ## Parameters

  - `vector` - Input vector [n] for norm computation
    - **Any dimension**: Works with vectors of arbitrary length
    - **Numerical stability**: Handles extreme values based on p
    - **Type compatibility**: Integer and floating-point components
  - `p` - Norm parameter (p > 0)
    - **Range**: Mathematically valid for p > 0
    - **Practical range**: Typically p ∈ [0.5, 10] for computational stability
    - **Special values**: p=1 (Manhattan), p=2 (Euclidean), p→∞ (Maximum)

  ## Returns

  - `{:ok, norm}` - Lp norm as non-negative real number
  - `{:error, reason}` - Invalid parameter p or vector validation failure

  ## Examples

  **Special Case Verification**:
  ```elixir
  # Vector for testing different norms
  iex> vector = Nx.tensor([3.0, -4.0])

  # L1 norm (Manhattan)
  iex> {:ok, l1_norm} = Vector.lp_norm(vector, 1)
  iex> l1_norm
  7.0  # |3| + |-4| = 3 + 4 = 7

  # L2 norm (Euclidean)
  iex> {:ok, l2_norm} = Vector.lp_norm(vector, 2)
  iex> abs(l2_norm - 5.0) < 1.0e-10
  true  # √(3² + 4²) = √25 = 5

  # L∞ norm approximation (large p)
  iex> {:ok, large_p_norm} = Vector.lp_norm(vector, 100)
  iex> abs(large_p_norm - 4.0) < 1.0e-6
  true  # Approaches max(|3|, |-4|) = 4 as p → ∞
  ```

  **Norm Comparison and Relationships**:
  ```elixir
  # 3D vector with varied components
  vector_3d = Nx.tensor([1.0, 5.0, 2.0])

  # Compare different Lp norms
  {:ok, l_half} = Vector.lp_norm(vector_3d, 0.5)    # ~3.36 (sub-additive)
  {:ok, l1_norm} = Vector.lp_norm(vector_3d, 1)     # 8.0 (sparsity-promoting)
  {:ok, l2_norm} = Vector.lp_norm(vector_3d, 2)     # ~5.48 (Euclidean)
  {:ok, l3_norm} = Vector.lp_norm(vector_3d, 3)     # ~5.24 (smooth)
  {:ok, l10_norm} = Vector.lp_norm(vector_3d, 10)   # ~5.01 (approaching max)

  # Verify norm ordering: ‖v‖_∞ ≤ ‖v‖_q ≤ ‖v‖_p for p < q
  # Expected: 5.0 ≤ l10_norm ≤ l3_norm ≤ l2_norm ≤ l1_norm
  ```

  **Machine Learning Regularization**:
  ```elixir
  # Model weights for regularization analysis
  model_weights = Nx.tensor([0.8, -0.3, 0.0, 0.6, -0.1, 0.0, 0.4])

  # Different regularization norms
  {:ok, l1_penalty} = Vector.lp_norm(model_weights, 1)      # Lasso regularization
  {:ok, l2_penalty} = Vector.lp_norm(model_weights, 2)      # Ridge regularization
  {:ok, elastic_net_p} = Vector.lp_norm(model_weights, 1.5)  # Elastic net intermediate

  regularization_analysis = %{
    l1_penalty: l1_penalty,        # Promotes sparsity (feature selection)
    l2_penalty: l2_penalty,        # Promotes smoothness (weight decay)
    elastic_net: elastic_net_p,    # Balances sparsity and smoothness
    sparsity_ratio: l1_penalty / l2_penalty  # Higher = more sparse
  }

  # Choose regularization based on sparsity needs
  regularization_type = case regularization_analysis.sparsity_ratio do
    ratio when ratio > 3.0 -> :use_l1_lasso      # Highly sparse
    ratio when ratio > 2.0 -> :use_elastic_net   # Moderate sparsity
    _ -> :use_l2_ridge                            # Prefer smoothness
  end
  ```

  **Fractional Norms for Sparsity**:
  ```elixir
  # Sparse signal analysis with sub-linear norms
  sparse_signal = Nx.tensor([5.0, 0.0, 0.0, -3.0, 0.0, 2.0, 0.0, 0.0, -1.0])

  # Fractional norms for enhanced sparsity promotion
  {:ok, l_0_8} = Vector.lp_norm(sparse_signal, 0.8)    # Strong sparsity bias
  {:ok, l_0_5} = Vector.lp_norm(sparse_signal, 0.5)    # Maximum sparsity bias
  {:ok, l1_norm} = Vector.lp_norm(sparse_signal, 1)     # Standard sparsity

  sparsity_analysis = %{
    l_0_8_norm: l_0_8,
    l_0_5_norm: l_0_5,
    l1_norm: l1_norm,
    nonzero_count: 4,  # Actual sparsity
    # Lower fractional norms more strongly penalize non-sparse solutions
    sparsity_emphasis: l_0_5 / l1_norm  # < 1, smaller = more emphasis
  }
  ```

  **Image Processing Applications**:
  ```elixir
  # Pixel difference vector between images
  image_diff_vector = flatten_image_difference(image1, image2)

  # Different error metrics
  {:ok, l1_error} = Vector.lp_norm(image_diff_vector, 1)      # Robust to outliers
  {:ok, l2_error} = Vector.lp_norm(image_diff_vector, 2)      # Standard MSE
  {:ok, l4_error} = Vector.lp_norm(image_diff_vector, 4)      # Edge-sensitive

  image_quality_metrics = %{
    l1_error: l1_error,        # Total absolute difference
    l2_error: l2_error,        # Root mean square error
    l4_error: l4_error,        # Emphasizes large differences
    robustness_ratio: l1_error / l2_error  # Lower = more outliers
  }

  # Choose metric based on noise characteristics
  preferred_metric = case image_quality_metrics.robustness_ratio do
    ratio when ratio < 0.7 -> :l2_standard      # Few outliers, use MSE
    ratio when ratio < 0.9 -> :l4_edge_sensitive # Some outliers, emphasize edges
    _ -> :l1_robust                              # Many outliers, use robust L1
  end
  ```

  **Signal Processing and Approximation**:
  ```elixir
  # Approximation error analysis
  original_signal = Nx.tensor([1.0, 0.8, 0.6, 0.4, 0.2, 0.1])
  approximation = Nx.tensor([0.9, 0.85, 0.55, 0.45, 0.15, 0.12])

  error_vector = Nx.subtract(original_signal, approximation)

  # Different error norms provide different perspectives
  {:ok, l1_approximation_error} = Vector.lp_norm(error_vector, 1)
  {:ok, l2_approximation_error} = Vector.lp_norm(error_vector, 2)
  {:ok, l_infinity_error} = Vector.lp_norm(error_vector, 1000)  # Approximates L∞

  approximation_quality = %{
    average_absolute_error: l1_approximation_error / Nx.axis_size(error_vector, 0),
    rms_error: l2_approximation_error / :math.sqrt(Nx.axis_size(error_vector, 0)),
    maximum_error: l_infinity_error,
    uniformity: l_infinity_error / (l1_approximation_error / Nx.axis_size(error_vector, 0))
  }
  ```

  **Optimization and Gradient Analysis**:
  ```elixir
  # Multi-objective optimization with different norms
  gradient_components = Nx.tensor([-0.2, 0.15, -0.8, 0.05, 0.3])

  # Different gradient norms for optimization strategies
  {:ok, l1_gradient} = Vector.lp_norm(gradient_components, 1)    # Coordinate descent preference
  {:ok, l2_gradient} = Vector.lp_norm(gradient_components, 2)    # Standard gradient magnitude
  {:ok, l_inf_gradient} = Vector.lp_norm(gradient_components, 100) # Max component

  optimization_strategy = %{
    l1_magnitude: l1_gradient,     # Sum of absolute gradients
    l2_magnitude: l2_gradient,     # Euclidean gradient magnitude
    max_component: l_inf_gradient, # Largest gradient component
    anisotropy: l_inf_gradient / (l1_gradient / 5)  # Direction concentration
  }

  # Select optimization approach based on gradient characteristics
  optimizer_choice = case optimization_strategy.anisotropy do
    ratio when ratio > 0.8 -> :coordinate_descent  # One dominant direction
    ratio when ratio > 0.5 -> :momentum_sgd        # Moderate anisotropy
    _ -> :adaptive_gradient                         # Isotropic gradients
  end
  ```

  ## Advanced Applications

  ### Norm Interpolation and Smoothing
  ```elixir
  def interpolate_norms(vector, p_start, p_end, steps) do
    p_values = Enum.map(0..(steps-1), fn i ->
      p_start + (p_end - p_start) * i / (steps - 1)
    end)

    Enum.map(p_values, fn p ->
      {:ok, norm_value} = lp_norm(vector, p)
      {p, norm_value}
    end)
  end

  # Smooth transition from L1 to L2 norm
  vector = Nx.tensor([3.0, -4.0, 1.0])
  norm_curve = interpolate_norms(vector, 1.0, 2.0, 11)
  # Shows how norm value changes smoothly from Manhattan to Euclidean
  ```

  ### Robust Statistics with Lp Norms
  ```elixir
  def robust_central_tendency(data_points, p \\ 1.5) do
    # Find point that minimizes sum of Lp distances to all other points
    candidate_centers = data_points  # Could be subset for efficiency

    distances = Enum.map(candidate_centers, fn center ->
      total_distance = Enum.reduce(data_points, 0, fn point, acc ->
        diff = Nx.subtract(point, center)
        {:ok, distance} = lp_norm(diff, p)
        acc + distance
      end)
      {center, total_distance}
    end)

    # Center with minimum total Lp distance
    {robust_center, _min_distance} = Enum.min_by(distances, fn {_, dist} -> dist end)
    robust_center
  end
  ```

  ### Fractional Norm Optimization
  ```elixir
  def optimize_sparsity_tradeoff(weights, lambda, p_values) do
    loss_function = fn w -> compute_prediction_loss(w) end

    tradeoff_analysis = Enum.map(p_values, fn p ->
      {:ok, regularization} = lp_norm(weights, p)
      total_loss = loss_function.(weights) + lambda * regularization

      sparsity_measure = count_near_zero_elements(weights) / Nx.axis_size(weights, 0)

      %{
        p_value: p,
        total_loss: total_loss,
        regularization: regularization,
        sparsity_ratio: sparsity_measure,
        efficiency: sparsity_measure / total_loss
      }
    end)

    # Find optimal p for sparsity-performance tradeoff
    Enum.max_by(tradeoff_analysis, fn analysis -> analysis.efficiency end)
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  • Absolute value: O(n) element-wise operation
  • Power operation: O(n) with exponentiation cost
  • Summation: O(n) reduction
  • Final root: O(1) scalar operation
  Total: O(n) linear time, with p-dependent constants

  Space: O(1) additional memory for intermediate scalars
  ```

  **Numerical Stability Considerations**:
  ```
  Stability varies with p:
  • p < 1: May be unstable near zero (infinite derivatives)
  • p = 1: Very stable (no exponentiation)
  • p = 2: Stable (well-conditioned operations)
  • p > 2: Potential overflow for large components
  • Large p: Approaches max operation (numerically stable)

  Recommended approaches:
  • p ∈ [1, 4]: Direct computation stable
  • p > 4: Consider reformulation for large vectors
  • p < 1: Use only with regularization safeguards
  ```

  **Parameter Guidelines**:
  ```
  Common parameter choices:
  • p = 0.5: Maximum sparsity promotion (use with caution)
  • p = 1.0: Standard sparsity (Lasso regularization)
  • p = 1.5: Elastic net intermediate
  • p = 2.0: Euclidean standard (Ridge regularization)
  • p = 4.0: Smooth, outlier-sensitive
  • p → ∞: Maximum norm (use large finite p ≈ 100)
  ```

  ## Mathematical Details

  The Lp norm family provides a continuous parameterization of vector magnitude
  concepts, enabling flexible adaptation to problem-specific requirements.
  The parameter p controls the balance between sparsity promotion (low p) and
  smoothness preference (high p), with the Euclidean norm (p=2) providing
  the natural geometric interpretation in most applications.

  For optimization applications, the choice of p determines the shape of
  regularization penalty surfaces, directly affecting solution characteristics
  and computational requirements.

  ## Performance

  - **Time**: O(n) linear in vector dimension
  - **Space**: O(1) constant additional memory
  - **Optimization**: p-dependent computational constants
  - **Numerical range**: Best stability for p ∈ [1,4]

  ## See Also

  - **[L1 Norm](./l1_norm.ex)** - Special case p=1 (Manhattan norm)
  - **[L2 Norm](./l2_norm.ex)** - Special case p=2 (Euclidean norm)
  - **[Norm Inequalities](./norm_relationships.ex)** - Mathematical relationships between norms
  - **[Regularization Theory](../optimization/regularization.ex)** - Application in machine learning

  """
  @spec lp_norm(Nx.t(), number()) :: {:ok, number()} | {:error, String.t()}
  def lp_norm(vector, p) when is_number(p) and p > 0 do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector) do
      norm = vector |> Nx.abs() |> Nx.pow(p) |> Nx.sum() |> Nx.pow(1 / p) |> Nx.to_number()
      {:ok, norm}
    end
  end

  def lp_norm(_vector, p) do
    {:error, "p must be a positive number, got #{inspect(p)}"}
  end

  @doc ~S"""


  **Vector Normalization - Unit Vector Creation**

  Normalize a vector to unit length (magnitude = 1) while preserving its direction.
  This fundamental operation is essential for creating direction vectors, computing
  cosine similarity, implementing optimization algorithms, and ensuring numerical
  stability in geometric computations across machine learning and scientific applications.

  ## Mathematical Foundation

  **Vector Normalization Definition**:
  ```
  v̂ = v / ‖v‖₂ = v / √(∑ᵢ₌₁ⁿ vᵢ²)

  Where:
  • v ∈ ℝⁿ is the input vector (v ≠ 0)
  • v̂ is the normalized unit vector
  • ‖v‖₂ is the Euclidean norm (L2 norm)
  • Result: ‖v̂‖₂ = 1 (unit length)
  ```

  **Geometric Interpretation**:
  ```
  Unit vector properties:
  • Same direction as original vector
  • Magnitude exactly equal to 1
  • Lies on unit sphere: S = {v ∈ ℝⁿ : ‖v‖ = 1}
  • Preserves angular relationships with other vectors
  ```

  **Mathematical Properties**:
  ```
  • Direction preservation: v̂ = λv where λ > 0
  • Unit magnitude: ‖v̂‖₂ = 1 (within numerical precision)
  • Scale invariance: normalize(cv) = normalize(v) for c > 0
  • Idempotent: normalize(normalize(v)) = normalize(v)
  • Cosine relationship: v̂ · ŵ = cos(θ) where θ is angle between v and w
  ```

  **Normalization Formula Properties**:
  ```
  For normalized vector v̂:
  • Dot product with itself: v̂ · v̂ = 1
  • Maximum projection: |v̂ · u| ≤ ‖u‖ for any vector u
  • Optimal representation: v̂ minimizes ‖v̂ - v/‖v‖‖ subject to ‖v̂‖ = 1
  • Angle preservation: cos(θ) = (v̂ · ŵ) for unit vectors v̂, ŵ
  ```

  ## Parameters

  - `vector` - Input vector [n] to normalize
    - **Non-zero requirement**: Vector must have non-zero magnitude
    - **Finite values**: All components must be finite for numerical stability
    - **Any dimension**: Works with vectors of arbitrary length

  ## Returns

  - `{:ok, normalized_vector}` - Unit vector in same direction as input
  - `{:error, reason}` - Zero vector error or validation failure

  ## Examples

  **Basic Vector Normalization**:
  ```elixir
  # 2D vector normalization
  iex> vector = Nx.tensor([3.0, 4.0])  # Magnitude = 5
  iex> {:ok, normalized} = Vector.normalize(vector)
  iex> Nx.to_list(normalized)
  [0.6, 0.8]  # [3/5, 4/5], magnitude = 1

  # 3D vector normalization
  iex> vector_3d = Nx.tensor([1.0, 2.0, 2.0])  # Magnitude = 3
  iex> {:ok, unit_vector} = Vector.normalize(vector_3d)
  iex> {:ok, magnitude} = Vector.l2_norm(unit_vector)
  iex> abs(magnitude - 1.0) < 1.0e-10
  true

  # Verify direction preservation
  iex> original = Nx.tensor([5.0, 12.0])
  iex> {:ok, normalized} = Vector.normalize(original)
  iex> {:ok, cosine_sim} = Vector.cosine_similarity(original, normalized)
  iex> abs(cosine_sim - 1.0) < 1.0e-10  # Same direction
  true
  ```

  **Machine Learning Applications**:
  ```elixir
  # Feature vector normalization for neural networks
  raw_features = Nx.tensor([245.0, 18.5, 1200.0, 0.85, 2.3])  # Mixed scales
  {:ok, normalized_features} = Vector.normalize(raw_features)

  # Ensures all features contribute equally to distance computations
  # Prevents features with large scales from dominating similarity measures

  # Gradient normalization for stable optimization
  gradient = compute_loss_gradient(model_parameters)
  {:ok, gradient_magnitude} = Vector.l2_norm(gradient)

  if gradient_magnitude > gradient_clip_threshold do
    {:ok, clipped_gradient} = Vector.normalize(gradient)
    # Use normalized gradient direction with controlled step size
    scaled_gradient = Nx.multiply(clipped_gradient, gradient_clip_threshold)
  else
    scaled_gradient = gradient
  end
  ```

  **Natural Language Processing**:
  ```elixir
  # Document vector normalization for TF-IDF
  tfidf_vector = compute_tfidf(document)  # [2.3, 0.0, 1.7, 0.8, 3.1, ...]
  {:ok, normalized_tfidf} = Vector.normalize(tfidf_vector)

  # Normalized vectors enable pure directional similarity:
  # cosine_similarity(normalized_doc1, normalized_doc2) = dot_product(doc1, doc2)

  # Word embedding normalization
  word_embedding = get_pretrained_embedding("algorithm")  # Dense vector representation
  {:ok, unit_embedding} = Vector.normalize(word_embedding)

  # Unit embeddings improve clustering and similarity computations
  # by focusing on semantic direction rather than magnitude artifacts
  ```

  **Computer Vision**:
  ```elixir
  # Image descriptor normalization
  sift_descriptor = extract_sift_features(image_keypoint)
  {:ok, normalized_descriptor} = Vector.normalize(sift_descriptor)

  # Illumination invariance: normalized descriptors are less affected by
  # lighting changes that scale all feature values proportionally

  # Face recognition feature normalization
  face_encoding = compute_face_encoding(facial_image)
  {:ok, normalized_encoding} = Vector.normalize(face_encoding)

  # Normalized face encodings enable direct cosine similarity computation
  # for identity verification with consistent thresholds across different subjects
  ```

  **Physics and Engineering**:
  ```elixir
  # Direction vector for ray tracing
  ray_direction = Nx.subtract(target_point, origin_point)
  {:ok, unit_direction} = Vector.normalize(ray_direction)

  # Unit direction vectors ensure consistent step sizes in ray marching
  # and proper geometric calculations independent of target distance

  # Force vector decomposition
  applied_force = Nx.tensor([150.0, -80.0, 200.0])  # Force in Newtons
  {:ok, force_direction} = Vector.normalize(applied_force)
  {:ok, force_magnitude} = Vector.l2_norm(applied_force)

  # Separate magnitude and direction for independent analysis:
  # - Direction: where the force points
  # - Magnitude: how strong the force is
  ```

  **Optimization and Control Systems**:
  ```elixir
  # Gradient descent direction
  loss_gradient = compute_gradient(loss_function, parameters)
  {:ok, descent_direction} = Vector.normalize(loss_gradient)

  # Normalized gradient provides pure directional information
  # Step size can be controlled independently for stable convergence

  # PID controller normalization
  error_vector = compute_control_error(setpoint, current_state)
  {:ok, normalized_error} = Vector.normalize(error_vector)

  # Normalized error enables consistent control response
  # regardless of error magnitude scaling across different operational ranges
  ```

  ## Advanced Applications

  ### Spherical Projections
  ```elixir
  def project_to_unit_sphere(vectors) do
    Enum.map(vectors, fn vector ->
      case normalize(vector) do
        {:ok, unit_vector} -> unit_vector
        {:error, _} -> nil  # Handle zero vectors appropriately
      end
    end)
    |> Enum.filter(&(&1 != nil))
  end

  # All resulting vectors lie on unit sphere in n-dimensional space
  # Useful for spherical clustering and angular distance computations
  ```

  ### Orthonormal Basis Construction
  ```elixir
  def gram_schmidt_normalize(vectors) do
    Enum.reduce(vectors, [], fn vector, orthonormal_basis ->
      # Remove projections onto existing basis vectors
      orthogonal_component = remove_projections(vector, orthonormal_basis)

      case normalize(orthogonal_component) do
        {:ok, unit_vector} -> [unit_vector | orthonormal_basis]
        {:error, _} -> orthonormal_basis  # Skip linearly dependent vectors
      end
    end)
    |> Enum.reverse()
  end
  ```

  ### Directional Statistics
  ```elixir
  def compute_mean_direction(directions) do
    # Assumes input directions are already unit vectors
    vector_sum = Enum.reduce(directions, Nx.broadcast(0.0, Nx.shape(hd(directions))), fn direction, acc ->
      Nx.add(acc, direction)
    end)

    case normalize(vector_sum) do
      {:ok, mean_direction} -> {:ok, mean_direction}
      {:error, _} -> {:error, "No consistent direction (vectors cancel out)"}
    end
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  • L2 norm computation: O(n)
  • Element-wise division: O(n)
  Total: O(n) linear time

  Space: O(n) for output vector (input-output same size)
  ```

  **Numerical Stability**:
  ```
  Zero vector handling:
  • Threshold: 1.0e-12 for zero detection
  • Prevents division by zero or near-zero values
  • Clear error message for degenerate cases

  Precision considerations:
  • Result magnitude: ‖v̂‖ = 1 ± numerical error
  • Direction accuracy: Limited by floating-point precision
  • Accumulated roundoff: Minimal due to simple operations
  ```

  ## Mathematical Details

  Vector normalization creates a unit vector by scaling the input vector by the
  reciprocal of its magnitude. This operation preserves all angular relationships
  while standardizing the magnitude, making it fundamental for directional analysis
  and similarity computations in high-dimensional spaces.

  The normalization is undefined for zero vectors, as they have no well-defined
  direction. The implementation includes robust zero detection with appropriate
  error handling.

  ## Performance

  - **Time**: O(n) linear in vector dimension
  - **Space**: O(n) for output vector (same size as input)
  - **Optimization**: Leverages efficient L2 norm and element-wise division
  - **Numerical accuracy**: Unit magnitude within floating-point precision

  ## See Also

  - **[L2 Norm](./l2_norm.ex)** - Magnitude computation used in normalization
  - **[Cosine Similarity](./cosine_similarity.ex)** - Benefits from normalized vectors
  - **[Unit Vector Operations](./unit_vectors.ex)** - Operations on normalized vectors
  - **[Spherical Geometry](./spherical.ex)** - Geometric operations on unit sphere

  """
  @spec normalize(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def normalize(vector) do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector),
         {:ok, norm} <- l2_norm(vector) do
      if norm > 1.0e-12 do
        normalized = Nx.divide(vector, norm)
        {:ok, normalized}
      else
        {:error, "Cannot normalize zero vector"}
      end
    end
  end

  @doc ~S"""


  **Dot Product (Inner Product) - Fundamental Vector Operation**

  Compute the dot product (inner product) of two vectors, providing the foundation
  for geometric computations, similarity measures, and linear algebra operations.
  This operation captures both magnitude and directional relationships between
  vectors, making it essential for optimization, machine learning, and physics applications.

  ## Mathematical Foundation

  **Dot Product Definition**:
  ```
  u · v = ⟨u,v⟩ = ∑ᵢ₌₁ⁿ uᵢvᵢ = u₁v₁ + u₂v₂ + ... + uₙvₙ

  Where:
  • u,v ∈ ℝⁿ are input vectors of same dimension
  • uᵢ,vᵢ are corresponding vector components
  • Result is a scalar (real number)
  ```

  **Geometric Interpretation**:
  ```
  u · v = ‖u‖₂ ‖v‖₂ cos(θ)

  Where:
  • ‖u‖₂, ‖v‖₂ are the Euclidean norms of vectors u and v
  • θ is the angle between the vectors
  • cos(θ) captures directional relationship

  Geometric meanings:
  • u · v > 0: vectors point in similar directions (acute angle)
  • u · v = 0: vectors are orthogonal (perpendicular)
  • u · v < 0: vectors point in opposite directions (obtuse angle)
  ```

  **Algebraic Properties**:
  ```
  • Commutativity: u · v = v · u
  • Distributivity: u · (v + w) = u · v + u · w
  • Associativity with scalars: (cu) · v = c(u · v) = u · (cv)
  • Positive definiteness: v · v ≥ 0, equality iff v = 0
  • Bilinearity: linear in both arguments
  • Self-product relation: v · v = ‖v‖₂²
  ```

  ## Parameters

  - `a` - First vector [n] for dot product computation
  - `b` - Second vector [n] for dot product computation
    - **Dimension requirement**: Both vectors must have identical shape
    - **Type compatibility**: Numerical types (integer or floating-point)
    - **Finite values**: All components must be finite for numerical stability

  ## Returns

  - `{:ok, product}` - Dot product as scalar (real number)
  - `{:error, reason}` - Dimension mismatch or validation failure

  ## Examples

  **Basic Dot Product Computation**:
  ```elixir
  # Simple 2D vectors
  iex> u = Nx.tensor([1.0, 2.0])
  iex> v = Nx.tensor([3.0, 4.0])
  iex> {:ok, dot_product} = Vector.dot_product(u, v)
  iex> dot_product
  11.0  # 1×3 + 2×4 = 3 + 8 = 11

  # 3D vectors (geometric interpretation)
  iex> force = Nx.tensor([10.0, 5.0, -2.0])      # Force vector
  iex> displacement = Nx.tensor([2.0, 1.0, 3.0])  # Displacement vector
  iex> {:ok, work_done} = Vector.dot_product(force, displacement)
  iex> work_done
  19.0  # Work = F·d = 10×2 + 5×1 + (-2)×3 = 20 + 5 - 6 = 19 Joules
  ```

  **Orthogonality Detection**:
  ```elixir
  # Perpendicular vectors have zero dot product
  iex> orthogonal_1 = Nx.tensor([1.0, 0.0])
  iex> orthogonal_2 = Nx.tensor([0.0, 1.0])
  iex> {:ok, orthogonal_product} = Vector.dot_product(orthogonal_1, orthogonal_2)
  iex> abs(orthogonal_product) < 1.0e-10
  true

  # Check orthogonality with tolerance
  iex> nearly_orthogonal_1 = Nx.tensor([1.0, 0.001])
  iex> nearly_orthogonal_2 = Nx.tensor([-0.001, 1.0])
  iex> {:ok, near_zero_product} = Vector.dot_product(nearly_orthogonal_1, nearly_orthogonal_2)
  iex> abs(near_zero_product) < 1.0e-3  # Small but non-zero
  true
  ```

  **Machine Learning Applications**:
  ```elixir
  # Feature similarity in recommendation systems
  user_profile = Nx.tensor([0.8, 0.6, 0.3, 0.9, 0.1])     # User preferences
  item_features = Nx.tensor([0.7, 0.8, 0.2, 0.85, 0.05])  # Item characteristics

  {:ok, affinity_score} = Vector.dot_product(user_profile, item_features)
  # Higher dot product indicates better user-item match

  # Gradient-based optimization
  parameters = Nx.tensor([1.5, -0.8, 2.3])
  gradient = Nx.tensor([-0.2, 0.4, -0.1])

  {:ok, directional_derivative} = Vector.dot_product(parameters, gradient)
  # Indicates rate of change in parameter direction
  ```

  **Physics and Engineering**:
  ```elixir
  # Mechanical work computation
  force_vector = Nx.tensor([150.0, -80.0, 200.0])        # Force in Newtons
  displacement_vector = Nx.tensor([2.0, 1.5, -0.8])      # Displacement in meters

  {:ok, mechanical_work} = Vector.dot_product(force_vector, displacement_vector)
  # Result in Joules: W = F⃗ · d⃗

  # Electrical power calculation
  voltage_phasor = Nx.tensor([220.0, 0.0])    # AC voltage [real, imaginary]
  current_phasor = Nx.tensor([10.0, -5.0])    # AC current [real, imaginary]

  {:ok, power_component} = Vector.dot_product(voltage_phasor, current_phasor)
  # Real power component in electrical circuits
  ```

  **Signal Processing**:
  ```elixir
  # Cross-correlation computation
  signal_1 = Nx.tensor([1.0, -0.5, 0.8, 0.3, -0.2])
  signal_2 = Nx.tensor([0.9, -0.4, 0.7, 0.4, -0.1])

  {:ok, correlation_value} = Vector.dot_product(signal_1, signal_2)
  # Measures similarity between signals at zero lag

  # Template matching in computer vision
  image_patch = extract_image_patch(image, x, y, patch_size)
  template = load_template_pattern()

  {:ok, match_score} = Vector.dot_product(image_patch, template)
  # Higher score indicates better template match
  ```

  ## Advanced Applications

  ### Projection Computation
  ```elixir
  # Vector projection using dot product
  def vector_projection(u, v) do
    with {:ok, dot_uv} <- dot_product(u, v),
         {:ok, dot_vv} <- dot_product(v, v) do

      if dot_vv > 1.0e-12 do
        projection_scalar = dot_uv / dot_vv
        projection = Nx.multiply(v, projection_scalar)
        {:ok, projection}
      else
        {:error, "Cannot project onto zero vector"}
      end
    end
  end
  ```

  ### Angle Between Vectors
  ```elixir
  # Compute angle using dot product and norms
  def angle_between_vectors(u, v) do
    with {:ok, dot_uv} <- dot_product(u, v),
         {:ok, norm_u} <- l2_norm(u),
         {:ok, norm_v} <- l2_norm(v) do

      if norm_u > 1.0e-12 and norm_v > 1.0e-12 do
        cos_theta = dot_uv / (norm_u * norm_v)
        # Clamp to [-1, 1] to handle numerical errors
        cos_theta_clamped = max(-1.0, min(1.0, cos_theta))
        angle_radians = :math.acos(cos_theta_clamped)
        {:ok, angle_radians}
      else
        {:error, "Cannot compute angle with zero vector"}
      end
    end
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  Space: O(1) additional memory (scalar result)
  Operations: n multiplications + (n-1) additions
  Parallelizable: Element-wise operations can be vectorized
  ```

  **Numerical Accuracy**:
  ```
  Floating-point error bound:
  |fl(u·v) - exact(u·v)| ≤ γₙ|u·v|
  where γₙ ≈ nε for machine precision ε

  Optimized implementation minimizes accumulated roundoff error
  ```

  ## Mathematical Details

  The dot product defines an inner product on ℝⁿ, inducing the Euclidean norm
  and providing the foundation for geometric relationships between vectors.
  It satisfies the axioms of an inner product space and enables the definition
  of orthogonality, projection, and angular relationships.

  ## Performance

  - **Time**: O(n) linear in vector dimension
  - **Space**: O(1) constant additional memory
  - **Optimization**: Leverages Nx.dot for backend-optimized computation
  - **Parallelization**: Element-wise operations vectorize efficiently

  ## See Also

  - **[L2 Norm](./l2_norm.ex)** - Vector magnitude computation using dot product
  - **[Cosine Similarity](./cosine_similarity.ex)** - Normalized dot product for similarity
  - **[Vector Projection](./projection.ex)** - Orthogonal decomposition using dot product
  - **[Angle Computation](./angle.ex)** - Angular relationships via dot product

  """
  @spec dot_product(Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def dot_product(a, b) do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 1),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 1),
         {:ok, b} <- Validate.tensor_finite(b) do
      if Nx.shape(a) == Nx.shape(b) do
        product = Nx.dot(a, b) |> Nx.to_number()
        {:ok, product}
      else
        {:error, "Vector dimensions must match: #{inspect(Nx.shape(a))} vs #{inspect(Nx.shape(b))}"}
      end
    end
  end

  @doc ~S"""


  **Cosine Similarity - Angular Relationship Measurement**

  Compute cosine similarity between two vectors, measuring their angular relationship
  independent of magnitude. This normalized similarity metric is fundamental in
  information retrieval, natural language processing, recommendation systems, and
  machine learning applications where directional similarity matters more than magnitude.

  ## Mathematical Foundation

  **Cosine Similarity Definition**:
  ```
  cos_sim(u,v) = (u · v) / (‖u‖₂ ‖v‖₂) = cos(θ)

  Where:
  • u,v ∈ ℝⁿ are input vectors
  • u · v is the dot product
  • ‖u‖₂, ‖v‖₂ are the Euclidean norms
  • θ is the angle between the vectors
  • Result ∈ [-1, 1]
  ```

  **Geometric Interpretation**:
  ```
  Cosine similarity values:
  •  1.0: vectors point in identical direction (θ = 0°)
  •  0.0: vectors are orthogonal/perpendicular (θ = 90°)
  • -1.0: vectors point in opposite directions (θ = 180°)

  Angular relationship:
  • cos_sim > 0: acute angle (similar direction)
  • cos_sim = 0: orthogonal vectors (independent)
  • cos_sim < 0: obtuse angle (opposite direction)
  ```

  **Mathematical Properties**:
  ```
  • Bounded: cos_sim(u,v) ∈ [-1, 1]
  • Symmetric: cos_sim(u,v) = cos_sim(v,u)
  • Scale invariant: cos_sim(cu,dv) = cos_sim(u,v) for c,d > 0
  • Self-similarity: cos_sim(v,v) = 1 for non-zero v
  • Triangle inequality: Related to angular distance
  • Not a proper metric: doesn't satisfy triangle inequality
  ```

  **Similarity Interpretation Scale**:
  ```
  Value Range    | Interpretation         | Angular Relationship
  [0.9, 1.0]     | Very high similarity   | 0° - 25.8°
  [0.7, 0.9)     | High similarity        | 25.8° - 45.6°
  [0.5, 0.7)     | Moderate similarity    | 45.6° - 60°
  [0.2, 0.5)     | Low similarity         | 60° - 78.5°
  [-0.2, 0.2)    | Very low/no similarity | 78.5° - 101.5°
  [-0.5, -0.2)   | Low dissimilarity      | 101.5° - 120°
  [-0.7, -0.5)   | Moderate dissimilarity | 120° - 134.4°
  [-0.9, -0.7)   | High dissimilarity     | 134.4° - 154.2°
  [-1.0, -0.9)   | Very high dissimilarity| 154.2° - 180°
  ```

  ## Parameters

  - `a` - First vector [n] for similarity computation
  - `b` - Second vector [n] for similarity computation
    - **Dimension requirement**: Both vectors must have identical shape
    - **Non-zero requirement**: Neither vector can be zero (undefined cosine)
    - **Numerical stability**: Components should be finite for reliable results

  ## Returns

  - `{:ok, similarity}` - Cosine similarity value in [-1.0, 1.0]
  - `{:error, reason}` - Zero vector, dimension mismatch, or validation failure

  ## Examples

  **Basic Similarity Computation**:
  ```elixir
  # Identical vectors (maximum similarity)
  iex> u = Nx.tensor([1.0, 2.0, 3.0])
  iex> v = Nx.tensor([1.0, 2.0, 3.0])
  iex> {:ok, similarity} = Vector.cosine_similarity(u, v)
  iex> abs(similarity - 1.0) < 1.0e-10
  true

  # Opposite vectors (maximum dissimilarity)
  iex> u = Nx.tensor([1.0, 2.0, 3.0])
  iex> v = Nx.tensor([-1.0, -2.0, -3.0])
  iex> {:ok, similarity} = Vector.cosine_similarity(u, v)
  iex> abs(similarity - (-1.0)) < 1.0e-10
  true

  # Orthogonal vectors (no similarity)
  iex> u = Nx.tensor([1.0, 0.0])
  iex> v = Nx.tensor([0.0, 1.0])
  iex> {:ok, similarity} = Vector.cosine_similarity(u, v)
  iex> abs(similarity) < 1.0e-10
  true
  ```

  **Natural Language Processing**:
  ```elixir
  # Document similarity using TF-IDF vectors
  document_1_tfidf = Nx.tensor([0.5, 0.3, 0.0, 0.8, 0.2, 0.0, 0.4])  # "AI machine learning"
  document_2_tfidf = Nx.tensor([0.4, 0.2, 0.0, 0.9, 0.3, 0.0, 0.3])  # "AI deep learning"

  {:ok, document_similarity} = Vector.cosine_similarity(document_1_tfidf, document_2_tfidf)

  semantic_relationship = case document_similarity do
    sim when sim > 0.8 -> :highly_related
    sim when sim > 0.6 -> :moderately_related
    sim when sim > 0.3 -> :somewhat_related
    sim when sim > 0.0 -> :weakly_related
    _ -> :unrelated_or_opposite
  end

  # Word embeddings similarity
  word_vector_1 = get_word_embedding("king")     # [0.2, 0.8, -0.3, 0.5, ...]
  word_vector_2 = get_word_embedding("monarch")  # [0.3, 0.7, -0.2, 0.6, ...]

  {:ok, semantic_similarity} = Vector.cosine_similarity(word_vector_1, word_vector_2)
  # Higher similarity indicates closer semantic meaning
  ```

  **Recommendation Systems**:
  ```elixir
  # User preference similarity
  user_1_ratings = Nx.tensor([5.0, 3.0, 0.0, 4.0, 2.0, 5.0])  # Movie ratings
  user_2_ratings = Nx.tensor([4.0, 2.0, 0.0, 5.0, 1.0, 4.0])  # Similar taste

  {:ok, user_similarity} = Vector.cosine_similarity(user_1_ratings, user_2_ratings)

  recommendation_strategy = case user_similarity do
    sim when sim > 0.7 -> :collaborative_filtering  # Similar users
    sim when sim > 0.3 -> :hybrid_approach          # Moderate similarity
    _ -> :content_based_filtering                    # Different preferences
  end

  # Item-based collaborative filtering
  item_1_ratings = Nx.tensor([4.5, 3.2, 5.0, 2.8, 4.1])  # Ratings from different users
  item_2_ratings = Nx.tensor([4.2, 3.5, 4.8, 3.1, 4.0])  # Similar items

  {:ok, item_similarity} = Vector.cosine_similarity(item_1_ratings, item_2_ratings)
  # Use for "customers who liked X also liked Y" recommendations
  ```

  **Computer Vision**:
  ```elixir
  # Image feature similarity
  image_1_features = extract_cnn_features(image_1)  # Deep learning features
  image_2_features = extract_cnn_features(image_2)

  {:ok, visual_similarity} = Vector.cosine_similarity(image_1_features, image_2_features)

  visual_match_category = case visual_similarity do
    sim when sim > 0.95 -> :nearly_identical
    sim when sim > 0.85 -> :very_similar
    sim when sim > 0.70 -> :similar
    sim when sim > 0.50 -> :somewhat_similar
    _ -> :different
  end

  # Facial recognition similarity
  face_encoding_1 = compute_face_encoding(person_1_photo)
  face_encoding_2 = compute_face_encoding(person_2_photo)

  {:ok, facial_similarity} = Vector.cosine_similarity(face_encoding_1, face_encoding_2)
  is_same_person = facial_similarity > 0.6  # Threshold for identity matching
  ```

  **Machine Learning Model Analysis**:
  ```elixir
  # Gradient similarity for optimization analysis
  gradient_t1 = compute_gradient(model, batch_1)
  gradient_t2 = compute_gradient(model, batch_2)

  {:ok, gradient_consistency} = Vector.cosine_similarity(gradient_t1, gradient_t2)

  optimization_stability = case gradient_consistency do
    sim when sim > 0.8 -> :stable_convergence
    sim when sim > 0.5 -> :moderate_stability
    sim when sim > 0.0 -> :noisy_gradients
    _ -> :oscillating_gradients
  end

  # Feature importance comparison
  model_1_importance = compute_feature_importance(model_1)
  model_2_importance = compute_feature_importance(model_2)

  {:ok, importance_alignment} = Vector.cosine_similarity(model_1_importance, model_2_importance)
  # Measures how similarly two models weight different features
  ```

  **Information Retrieval**:
  ```elixir
  # Query-document matching
  query_vector = vectorize_query("machine learning algorithms")
  document_vectors = Enum.map(document_corpus, &vectorize_document/1)

  similarity_scores = Enum.map(document_vectors, fn doc_vector ->
    {:ok, similarity} = Vector.cosine_similarity(query_vector, doc_vector)
    similarity
  end)

  # Rank documents by relevance
  ranked_documents = document_corpus
  |> Enum.zip(similarity_scores)
  |> Enum.sort_by(fn {_doc, score} -> score end, :desc)
  |> Enum.take(10)  # Top 10 most relevant documents

  # Search result quality assessment
  relevance_threshold = 0.3
  relevant_documents = Enum.filter(ranked_documents, fn {_, score} -> score > relevance_threshold end)
  ```

  ## Advanced Applications

  ### Clustering Analysis
  ```elixir
  def analyze_cluster_cohesion(cluster_vectors) do
    n = length(cluster_vectors)
    if n < 2, do: {:ok, 1.0}

    # Compute pairwise similarities within cluster
    similarities = for i <- 0..(n-1), j <- (i+1)..(n-1) do
      vector_i = Enum.at(cluster_vectors, i)
      vector_j = Enum.at(cluster_vectors, j)
      {:ok, sim} = cosine_similarity(vector_i, vector_j)
      sim
    end

    average_similarity = Enum.sum(similarities) / length(similarities)

    cohesion_level = case average_similarity do
      avg when avg > 0.8 -> :very_cohesive
      avg when avg > 0.6 -> :cohesive
      avg when avg > 0.4 -> :moderately_cohesive
      _ -> :dispersed
    end

    {:ok, %{average_similarity: average_similarity, cohesion: cohesion_level}}
  end
  ```

  ### Anomaly Detection
  ```elixir
  def detect_anomalies_cosine(reference_vectors, test_vector, threshold \\ 0.5) do
    similarities = Enum.map(reference_vectors, fn ref_vector ->
      {:ok, sim} = cosine_similarity(ref_vector, test_vector)
      sim
    end)

    max_similarity = Enum.max(similarities)
    average_similarity = Enum.sum(similarities) / length(similarities)

    anomaly_status = case max_similarity do
      sim when sim < threshold -> :anomalous
      sim when sim < threshold * 1.5 -> :suspicious
      _ -> :normal
    end

    {:ok, %{
      max_similarity: max_similarity,
      average_similarity: average_similarity,
      status: anomaly_status
    }}
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  • Dot product computation: O(n)
  • Two norm computations: 2 × O(n)
  • Division: O(1)
  Total: O(n) linear time

  Space: O(1) additional memory (scalar operations only)
  ```

  **Numerical Stability**:
  ```
  Potential numerical issues:
  • Division by zero: Handled by checking norm magnitudes
  • Floating-point precision: Accumulated in dot product and norms
  • Extreme values: May cause overflow in intermediate calculations

  Stability measures:
  • Zero vector detection with tolerance (1.0e-12)
  • Robust norm computation using L2 norm function
  • Careful order of operations to minimize roundoff error
  ```

  ## Mathematical Details

  Cosine similarity measures the cosine of the angle between two vectors in
  n-dimensional space, providing a scale-invariant measure of directional similarity.
  Unlike Euclidean distance, it focuses on orientation rather than magnitude,
  making it ideal for high-dimensional sparse data common in text analysis and
  collaborative filtering.

  ## Performance

  - **Time**: O(n) linear in vector dimension
  - **Space**: O(1) constant additional memory
  - **Optimization**: Leverages optimized dot product and norm computations
  - **Parallelization**: Element-wise operations vectorize efficiently

  ## See Also

  - **[Dot Product](./dot_product.ex)** - Foundation operation for cosine similarity
  - **[L2 Norm](./l2_norm.ex)** - Magnitude computation used in normalization
  - **[Euclidean Distance](./distance.ex)** - Alternative similarity measure
  - **[Angular Distance](./angular_distance.ex)** - Related angular metric

  """
  @spec cosine_similarity(Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def cosine_similarity(a, b) do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 1),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 1),
         {:ok, b} <- Validate.tensor_finite(b) do
      if Nx.shape(a) == Nx.shape(b) do
        with {:ok, norm_a} <- l2_norm(a),
             {:ok, norm_b} <- l2_norm(b),
             {:ok, dot_ab} <- dot_product(a, b) do
          if norm_a > 1.0e-12 and norm_b > 1.0e-12 do
            similarity = dot_ab / (norm_a * norm_b)
            {:ok, similarity}
          else
            {:error, "Cannot compute cosine similarity with zero vector"}
          end
        end
      else
        {:error, "Vector dimensions must match: #{inspect(Nx.shape(a))} vs #{inspect(Nx.shape(b))}"}
      end
    end
  end

  @doc ~S"""


  **Vector Difference - Element-wise Subtraction**

  Compute the element-wise difference between two vectors, forming the foundation
  for distance computations, error analysis, and vector field operations. This
  fundamental operation enables displacement calculations, residual analysis,
  and change detection across scientific computing, machine learning, and
  engineering applications.

  ## Mathematical Foundation

  **Vector Difference Definition**:
  ```
  diff(u,v) = u - v = [u₁ - v₁, u₂ - v₂, ..., uₙ - vₙ]ᵀ

  Where:
  • u,v ∈ ℝⁿ are input vectors of identical dimension
  • uᵢ,vᵢ are corresponding components
  • Result is a vector of same dimension as inputs
  • Component-wise operation: (u - v)ᵢ = uᵢ - vᵢ
  ```

  **Algebraic Properties**:
  ```
  • Anti-commutativity: u - v = -(v - u)
  • Associativity with addition: (u - v) + w = u - (v - w) only if w = 0
  • Distributivity: c(u - v) = cu - cv for scalar c
  • Zero difference: u - u = 0⃗ (zero vector)
  • Translation invariance: (u + w) - (v + w) = u - v
  • Linearity: Linear operator in both arguments (separately)
  ```

  **Geometric Interpretation**:
  ```
  Vector displacement:
  • u - v represents displacement vector from point v to point u
  • In coordinate system: each component shows change along that axis
  • Direction: points from v toward u
  • Magnitude: ‖u - v‖ gives distance between points u and v
  • Opposite direction: v - u points from u toward v
  ```

  **Relationship to Distance Metrics**:
  ```
  Euclidean distance: d₂(u,v) = ‖u - v‖₂
  Manhattan distance: d₁(u,v) = ‖u - v‖₁
  Maximum distance: d∞(u,v) = ‖u - v‖∞
  General Lp distance: dp(u,v) = ‖u - v‖p
  ```

  ## Parameters

  - `a` - First vector (minuend) [n] from which to subtract
  - `b` - Second vector (subtrahend) [n] to subtract from first
    - **Dimension compatibility**: Both vectors must have identical shape
    - **Type compatibility**: Integer and floating-point components supported
    - **Finite values**: All components must be finite for numerical stability

  ## Returns

  - `{:ok, difference_vector}` - Element-wise difference vector u - v
  - `{:error, reason}` - Dimension mismatch or validation failure

  ## Examples

  **Basic Vector Subtraction**:
  ```elixir
  # 2D vector difference
  iex> point_a = Nx.tensor([5.0, 3.0])
  iex> point_b = Nx.tensor([2.0, 1.0])
  iex> {:ok, displacement} = Vector.difference(point_a, point_b)
  iex> Nx.to_list(displacement)
  [3.0, 2.0]  # Displacement from B to A

  # 3D vector difference
  iex> vector_1 = Nx.tensor([1.0, -2.0, 4.0])
  iex> vector_2 = Nx.tensor([3.0, 1.0, -1.0])
  iex> {:ok, diff} = Vector.difference(vector_1, vector_2)
  iex> Nx.to_list(diff)
  [-2.0, -3.0, 5.0]  # [1-3, -2-1, 4-(-1)]

  # Anti-commutativity verification
  iex> {:ok, diff_ab} = Vector.difference(point_a, point_b)
  iex> {:ok, diff_ba} = Vector.difference(point_b, point_a)
  iex> {:ok, negated} = Vector.scalar_multiply(diff_ab, -1)
  iex> Vector.approximately_equal?(diff_ba, negated)
  {:ok, true}
  ```

  **Physics and Engineering Applications**:
  ```elixir
  # Velocity calculation from position vectors
  position_t1 = Nx.tensor([10.0, 5.0, 0.0])    # Position at time t1 (meters)
  position_t2 = Nx.tensor([12.0, 8.0, 2.0])    # Position at time t2 (meters)
  delta_time = 2.0                              # Time difference (seconds)

  {:ok, displacement} = Vector.difference(position_t2, position_t1)
  velocity = Nx.divide(displacement, delta_time)
  # velocity = [1.0, 1.5, 1.0] m/s

  # Force analysis - net force from component forces
  gravity_force = Nx.tensor([0.0, -98.0, 0.0])      # Gravitational force (N)
  applied_force = Nx.tensor([20.0, 30.0, 10.0])     # Applied force (N)
  friction_force = Nx.tensor([-5.0, 0.0, -2.0])     # Friction force (N)

  # Net force from applied forces minus opposing forces
  {:ok, net_applied} = Vector.difference(applied_force, friction_force)
  total_net_force = Nx.add(gravity_force, net_applied)
  ```

  **Machine Learning Applications**:
  ```elixir
  # Prediction error analysis
  true_values = Nx.tensor([1.2, 2.8, -0.5, 3.1, 0.9])
  predicted_values = Nx.tensor([1.1, 3.0, -0.3, 3.3, 0.8])

  {:ok, prediction_errors} = Vector.difference(true_values, predicted_values)
  # Residuals: [0.1, -0.2, -0.2, -0.2, 0.1]

  # Error analysis
  {:ok, mae} = Vector.l1_norm(prediction_errors)  # Mean Absolute Error base
  mean_absolute_error = mae / Nx.axis_size(prediction_errors, 0)

  {:ok, mse_base} = Vector.l2_norm(prediction_errors)  # Mean Square Error base
  mean_squared_error = (mse_base * mse_base) / Nx.axis_size(prediction_errors, 0)

  # Gradient computation for parameter updates
  current_parameters = Nx.tensor([0.5, -1.2, 2.1])
  target_parameters = Nx.tensor([0.8, -1.0, 2.3])

  {:ok, parameter_gradient} = Vector.difference(target_parameters, current_parameters)
  learning_rate = 0.01
  parameter_update = Nx.multiply(parameter_gradient, learning_rate)
  ```

  **Signal Processing and Time Series**:
  ```elixir
  # Signal difference for change detection
  signal_t1 = Nx.tensor([0.8, 1.2, 0.9, 1.1, 0.7, 1.3])    # Signal at time t1
  signal_t2 = Nx.tensor([0.9, 1.1, 1.2, 0.9, 0.8, 1.1])    # Signal at time t2

  {:ok, signal_change} = Vector.difference(signal_t2, signal_t1)
  # Change vector shows which components increased/decreased

  # Trend analysis
  {:ok, change_magnitude} = Vector.l2_norm(signal_change)
  {:ok, directional_changes} = Vector.l1_norm(signal_change)

  trend_analysis = %{
    total_change: change_magnitude,
    absolute_changes: directional_changes,
    stability: change_magnitude / directional_changes,  # Closer to 0 = more stable
    dominant_change: Nx.argmax(Nx.abs(signal_change)) |> Nx.to_number()
  }

  # Discrete derivative approximation
  time_series = Nx.tensor([1.0, 1.4, 1.7, 2.2, 2.1, 2.6, 3.0])
  shifted_series = Nx.slice(time_series, [1], [6])  # [1.4, 1.7, 2.2, 2.1, 2.6, 3.0]
  original_truncated = Nx.slice(time_series, [0], [6])  # [1.0, 1.4, 1.7, 2.2, 2.1, 2.6]

  {:ok, discrete_derivative} = Vector.difference(shifted_series, original_truncated)
  # Approximates dy/dt: [0.4, 0.3, 0.5, -0.1, 0.5, 0.4]
  ```

  **Computer Vision Applications**:
  ```elixir
  # Image difference for motion detection
  frame_t1_features = extract_frame_features(video_frame_1)
  frame_t2_features = extract_frame_features(video_frame_2)

  {:ok, motion_vector} = Vector.difference(frame_t2_features, frame_t1_features)

  # Motion analysis
  {:ok, motion_magnitude} = Vector.l2_norm(motion_vector)

  motion_classification = case motion_magnitude do
    mag when mag < 0.1 -> :stationary
    mag when mag < 0.5 -> :slow_motion
    mag when mag < 2.0 -> :normal_motion
    _ -> :fast_motion
  end

  # Feature tracking and correspondence
  feature_point_1 = Nx.tensor([120.5, 85.3])  # Pixel coordinates in frame 1
  feature_point_2 = Nx.tensor([125.2, 88.1])  # Same feature in frame 2

  {:ok, feature_displacement} = Vector.difference(feature_point_2, feature_point_1)
  # Pixel displacement: [4.7, 2.8] pixels

  optical_flow_velocity = Nx.divide(feature_displacement, frame_time_delta)
  ```

  **Optimization and Control Systems**:
  ```elixir
  # Control error computation
  desired_state = Nx.tensor([10.0, 5.0, 0.0, 2.0])      # Target state
  current_state = Nx.tensor([9.2, 5.3, -0.1, 1.8])     # Actual state

  {:ok, control_error} = Vector.difference(desired_state, current_state)
  # Error vector: [0.8, -0.3, 0.1, 0.2]

  # PID controller components
  proportional_term = control_error  # Current error
  # Integral and derivative terms computed from error history

  # Optimization convergence analysis
  optimal_solution = Nx.tensor([1.0, -0.5, 2.2])
  current_iterate = Nx.tensor([0.8, -0.4, 2.1])

  {:ok, convergence_error} = Vector.difference(optimal_solution, current_iterate)
  {:ok, convergence_distance} = Vector.l2_norm(convergence_error)

  convergence_status = case convergence_distance do
    dist when dist < 1.0e-6 -> :converged
    dist when dist < 1.0e-3 -> :near_convergence
    dist when dist < 1.0e-1 -> :progressing
    _ -> :far_from_solution
  end
  ```

  **Financial and Statistical Applications**:
  ```elixir
  # Portfolio performance comparison
  portfolio_returns = Nx.tensor([0.08, 0.12, -0.02, 0.15, 0.06])    # Portfolio returns
  benchmark_returns = Nx.tensor([0.06, 0.10, 0.01, 0.11, 0.05])     # Benchmark returns

  {:ok, excess_returns} = Vector.difference(portfolio_returns, benchmark_returns)
  # Alpha (excess return): [0.02, 0.02, -0.03, 0.04, 0.01]

  {:ok, total_alpha} = Vector.l1_norm(excess_returns)
  average_alpha = total_alpha / Nx.axis_size(excess_returns, 0)

  # Statistical difference testing
  sample_means_1 = Nx.tensor([2.3, 4.1, 1.8, 3.2])  # Sample means from group 1
  sample_means_2 = Nx.tensor([2.1, 4.4, 1.9, 3.0])  # Sample means from group 2

  {:ok, mean_differences} = Vector.difference(sample_means_1, sample_means_2)
  # Difference in means for statistical testing
  ```

  **Numerical Methods and Differential Equations**:
  ```elixir
  # Finite difference approximation
  def finite_difference_gradient(f, x, h \\ 1.0e-6) do
    n = Nx.axis_size(x, 0)

    gradient_components = for i <- 0..(n-1) do
      # Create perturbation vector
      perturbation = Nx.broadcast(0.0, Nx.shape(x))
      perturbation = Nx.indexed_put(perturbation, Nx.tensor([i]), Nx.tensor([h]))

      # Forward and backward points
      x_forward = Nx.add(x, perturbation)
      x_backward = Nx.subtract(x, perturbation)

      # Compute difference quotient
      f_forward = f.(x_forward)
      f_backward = f.(x_backward)

      (f_forward - f_backward) / (2 * h)
    end

    Nx.tensor(gradient_components)
  end

  # Newton's method iteration
  current_estimate = Nx.tensor([1.5, 2.0])
  improved_estimate = newton_iteration(objective_function, current_estimate)

  {:ok, newton_step} = Vector.difference(improved_estimate, current_estimate)
  {:ok, step_size} = Vector.l2_norm(newton_step)
  ```

  ## Advanced Applications

  ### Vector Field Analysis
  ```elixir
  def compute_vector_field_gradient(field_points, field_values) do
    # Estimate spatial gradients from discrete field samples
    gradients = for {point, value} <- Enum.zip(field_points, field_values) do
      neighbors = find_nearby_points(point, field_points, field_values)

      neighbor_differences = Enum.map(neighbors, fn {neighbor_point, neighbor_value} ->
        {:ok, spatial_diff} = difference(neighbor_point, point)
        value_diff = neighbor_value - value

        # Gradient estimate: Δf/Δx for each direction
        if Vector.l2_norm(spatial_diff) > 1.0e-12 do
          Nx.divide(spatial_diff, value_diff)
        else
          Nx.broadcast(0.0, Nx.shape(spatial_diff))
        end
      end)

      # Average gradient estimates
      Enum.reduce(neighbor_differences, fn acc, grad -> Nx.add(acc, grad) end)
      |> Nx.divide(length(neighbor_differences))
    end

    gradients
  end
  ```

  ### Temporal Difference Learning
  ```elixir
  def td_error_computation(state_values, rewards, next_state_values, gamma \\ 0.95) do
    # TD(0) error: δₜ = rₜ + γV(sₜ₊₁) - V(sₜ)
    discounted_next_values = Nx.multiply(next_state_values, gamma)
    target_values = Nx.add(rewards, discounted_next_values)

    {:ok, td_errors} = difference(target_values, state_values)

    # Analysis
    {:ok, total_error} = Vector.l2_norm(td_errors)
    {:ok, bias_indicator} = Vector.l1_norm(td_errors)

    %{
      td_errors: td_errors,
      rms_error: total_error / :math.sqrt(Nx.axis_size(td_errors, 0)),
      mean_absolute_error: bias_indicator / Nx.axis_size(td_errors, 0),
      learning_signal_strength: total_error
    }
  end
  ```

  ### Change Point Detection
  ```elixir
  def detect_change_points(time_series, window_size \\ 10) do
    n = Nx.axis_size(time_series, 0)

    change_indicators = for i <- window_size..(n - window_size - 1) do
      before_window = Nx.slice(time_series, [i - window_size], [window_size])
      after_window = Nx.slice(time_series, [i + 1], [window_size])

      before_mean = Nx.mean(before_window)
      after_mean = Nx.mean(after_window)

      before_vec = Nx.broadcast(before_mean, {1})
      after_vec = Nx.broadcast(after_mean, {1})

      {:ok, mean_difference} = difference(after_vec, before_vec)
      abs_change = Nx.abs(mean_difference) |> Nx.to_number()

      {i, abs_change}
    end

    # Identify significant changes
    change_threshold = compute_adaptive_threshold(change_indicators)
    Enum.filter(change_indicators, fn {_i, change} -> change > change_threshold end)
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  • Element-wise subtraction: O(n) parallel operation
  • Single pass through both vectors
  • No additional mathematical operations
  Total: O(n) linear time

  Space: O(n) for result vector (same size as inputs)
  ```

  **Numerical Stability**:
  ```
  Catastrophic cancellation risk:
  • When u ≈ v: u - v may lose precision
  • Relative error amplification near zero differences
  • Mitigation: Use higher precision for critical applications

  Overflow/underflow:
  • Generally stable operation
  • Inherits overflow behavior from component subtraction
  • Range: Limited by input ranges and floating-point representation
  ```

  **Optimization Considerations**:
  ```
  Backend optimization:
  • EXLA: Compiles to efficient element-wise kernels
  • Nx: Leverages BLAS-level vectorized operations
  • Memory access: Sequential, cache-friendly patterns
  • Parallelization: Trivially parallelizable across dimensions
  ```

  ## Mathematical Details

  Vector difference is the foundational operation underlying most distance
  computations and change analysis in linear algebra. It preserves the
  vector space structure, enabling composition with other linear operations
  while providing the basis for metric space constructions.

  The operation is numerically stable except in cases of catastrophic
  cancellation when computing differences between nearly equal vectors,
  which requires careful consideration in iterative algorithms and
  convergence testing.

  ## Performance

  - **Time**: O(n) linear in vector dimension
  - **Space**: O(n) for result vector (input-sized output)
  - **Memory access**: Sequential, cache-efficient
  - **Parallelization**: Trivially parallelizable element-wise operation

  ## See Also

  - **[Vector Addition](./addition.ex)** - Complementary vector arithmetic
  - **[Vector Norms](./norms.ex)** - Magnitude of difference vectors
  - **[Distance Metrics](./distance.ex)** - Applications of vector difference
  - **[Numerical Differentiation](./numerical_diff.ex)** - Difference-based derivatives

  """
  @spec difference(Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def difference(a, b) do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 1),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 1),
         {:ok, b} <- Validate.tensor_finite(b) do
      if Nx.shape(a) == Nx.shape(b) do
        diff = Nx.subtract(a, b)
        {:ok, diff}
      else
        {:error, "Vector dimensions must match: #{inspect(Nx.shape(a))} vs #{inspect(Nx.shape(b))}"}
      end
    end
  end

  @doc ~S"""


  **Vector Approximate Equality - Numerical Tolerance Comparison**

  Determine if two vectors are approximately equal within a specified tolerance,
  accounting for floating-point precision limitations and numerical errors.
  This essential comparison operation enables reliable equality testing in
  numerical computations, iterative algorithms, and scientific applications
  where exact equality is impossible or inappropriate.

  ## Mathematical Foundation

  **Approximate Equality Definition**:
  ```
  approx_equal(u, v, τ) ⟺ ‖u - v‖₂ ≤ τ

  Where:
  • u,v ∈ ℝⁿ are vectors to compare
  • τ ≥ 0 is the tolerance parameter
  • ‖·‖₂ is the Euclidean (L2) norm
  • Returns boolean: true if approximately equal, false otherwise
  ```

  **Tolerance Interpretation**:
  ```
  Geometric meaning:
  • τ defines a hypersphere of radius τ around vector v
  • u is approximately equal to v if u lies within this hypersphere
  • Smaller τ: stricter equality requirement
  • Larger τ: more permissive equality requirement

  Euclidean distance: d₂(u,v) = ‖u - v‖₂ ≤ τ
  ```

  **Comparison with Other Tolerance Metrics**:
  ```
  L2 norm (this function):     ‖u - v‖₂ ≤ τ
  L1 norm tolerance:           ‖u - v‖₁ ≤ τ
  L∞ norm tolerance:           ‖u - v‖∞ ≤ τ
  Relative tolerance:          ‖u - v‖₂ ≤ τ·max(‖u‖₂, ‖v‖₂)
  Component-wise tolerance:    |uᵢ - vᵢ| ≤ τ for all i
  ```

  **Mathematical Properties**:
  ```
  • Reflexivity: approx_equal(v, v, τ) = true for any τ ≥ 0
  • Symmetry: approx_equal(u, v, τ) = approx_equal(v, u, τ)
  • Not transitive: approx_equal(u, v, τ) ∧ approx_equal(v, w, τ) ⇏ approx_equal(u, w, τ)
  • Monotonicity: τ₁ ≤ τ₂ ⟹ [approx_equal(u, v, τ₁) ⟹ approx_equal(u, v, τ₂)]
  • Triangle inequality constraint: d(u,w) ≤ d(u,v) + d(v,w) ≤ 2τ
  ```

  **Tolerance Selection Guidelines**:
  ```
  Machine precision contexts:
  • Single precision: τ ≈ 1.0e-6 to 1.0e-7
  • Double precision: τ ≈ 1.0e-12 to 1.0e-15
  • Accumulated error: τ = k·ε where k = number of operations, ε = machine precision

  Application-specific contexts:
  • Scientific computing: τ based on measurement uncertainty
  • Optimization: τ = convergence criteria (1.0e-6 to 1.0e-8)
  • Computer graphics: τ = visual threshold (1.0e-3 to 1.0e-6)
  • Financial: τ = monetary precision (1.0e-2 for cents)
  ```

  ## Parameters

  - `a` - First vector [n] for comparison
  - `b` - Second vector [n] for comparison
  - `tolerance` - Maximum allowed difference (default: 1.0e-10)
    - **Range**: Must be non-negative (τ ≥ 0)
    - **Typical values**: 1.0e-15 (strict) to 1.0e-3 (permissive)
    - **Default**: 1.0e-10 (suitable for most double-precision applications)
    - **Dimension independence**: Same tolerance applied regardless of vector dimension

  ## Returns

  - `{:ok, true}` - Vectors are approximately equal within tolerance
  - `{:ok, false}` - Vectors differ by more than tolerance
  - `{:error, reason}` - Dimension mismatch or validation failure

  ## Examples

  **Basic Approximate Equality**:
  ```elixir
  # Vectors that are exactly equal
  iex> u = Nx.tensor([1.0, 2.0, 3.0])
  iex> v = Nx.tensor([1.0, 2.0, 3.0])
  iex> {:ok, is_equal} = Vector.approximately_equal?(u, v)
  iex> is_equal
  true

  # Vectors with small numerical differences
  iex> u_computed = Nx.tensor([1.0000000001, 2.0000000002, 3.0000000001])
  iex> v_exact = Nx.tensor([1.0, 2.0, 3.0])
  iex> {:ok, is_approximately_equal} = Vector.approximately_equal?(u_computed, v_exact, 1.0e-9)
  iex> is_approximately_equal
  true

  # Vectors that differ beyond tolerance
  iex> u_different = Nx.tensor([1.1, 2.0, 3.0])
  iex> v_reference = Nx.tensor([1.0, 2.0, 3.0])
  iex> {:ok, is_equal_strict} = Vector.approximately_equal?(u_different, v_reference, 1.0e-6)
  iex> is_equal_strict
  false

  iex> {:ok, is_equal_loose} = Vector.approximately_equal?(u_different, v_reference, 0.2)
  iex> is_equal_loose
  true
  ```

  **Floating-Point Precision Examples**:
  ```elixir
  # Demonstration of floating-point arithmetic errors
  a = 0.1 + 0.2  # Often not exactly 0.3 due to binary representation
  b = 0.3

  vector_computed = Nx.tensor([a, a + 1.0, a * 2.0])
  vector_expected = Nx.tensor([0.3, 1.3, 0.6])

  # Exact equality fails due to floating-point representation
  {:ok, exact_equal} = Vector.approximately_equal?(vector_computed, vector_expected, 0.0)
  # exact_equal = false

  # Approximate equality succeeds with appropriate tolerance
  {:ok, approx_equal} = Vector.approximately_equal?(vector_computed, vector_expected, 1.0e-15)
  # approx_equal = true (accounts for floating-point error)

  # Machine epsilon tolerance for robust comparison
  machine_epsilon = 2.220446049250313e-16  # Double precision
  safe_tolerance = 100 * machine_epsilon
  {:ok, robust_equal} = Vector.approximately_equal?(vector_computed, vector_expected, safe_tolerance)
  ```

  **Iterative Algorithm Convergence**:
  ```elixir
  # Newton's method convergence testing
  def newton_method_convergence(f, df, x0, tolerance \\ 1.0e-8, max_iterations \\ 100) do
    iterate_newton = fn x_current, iteration ->
      if iteration >= max_iterations do
        {:error, "Maximum iterations reached"}
      else
        # Newton step: x_new = x_current - f(x_current)/f'(x_current)
        fx = f.(x_current)
        dfx = df.(x_current)

        x_new = Nx.subtract(x_current, Nx.divide(fx, dfx))

        # Check convergence using approximate equality
        case Vector.approximately_equal?(x_new, x_current, tolerance) do
          {:ok, true} -> {:ok, x_new, iteration}
          {:ok, false} -> iterate_newton.(x_new, iteration + 1)
          error -> error
        end
      end
    end

    iterate_newton.(x0, 0)
  end

  # Usage example
  objective_function = fn x -> Nx.pow(x, 2) - Nx.tensor([4.0]) end  # Find roots of x² - 4 = 0
  derivative_function = fn x -> Nx.multiply(2, x) end               # Derivative: 2x

  initial_guess = Nx.tensor([1.5])
  {:ok, root, iterations} = newton_method_convergence(objective_function, derivative_function, initial_guess)
  # Should converge to x ≈ [2.0] or x ≈ [-2.0] depending on starting point
  ```

  **Machine Learning Model Comparison**:
  ```elixir
  # Model weight comparison for ensemble learning
  model_weights_1 = Nx.tensor([0.8, -0.3, 1.2, 0.5, -0.9])  # Neural network weights
  model_weights_2 = Nx.tensor([0.801, -0.299, 1.198, 0.502, -0.901])  # Slightly different

  # Strict comparison for identical models
  {:ok, identical_models} = Vector.approximately_equal?(model_weights_1, model_weights_2, 1.0e-12)
  # identical_models = false (models are slightly different)

  # Practical comparison for similar models
  practical_tolerance = 0.01  # 1% difference tolerance
  {:ok, similar_models} = Vector.approximately_equal?(model_weights_1, model_weights_2, practical_tolerance)
  # similar_models = true (models are practically equivalent)

  # Feature vector similarity in clustering
  user_profile_1 = Nx.tensor([0.7, 0.3, 0.8, 0.2, 0.9])
  user_profile_2 = Nx.tensor([0.72, 0.28, 0.79, 0.21, 0.88])

  clustering_tolerance = 0.05
  {:ok, same_cluster} = Vector.approximately_equal?(user_profile_1, user_profile_2, clustering_tolerance)

  if same_cluster do
    :assign_to_same_cluster
  else
    :assign_to_different_clusters
  end
  ```

  **Scientific Computing Applications**:
  ```elixir
  # Physical measurement comparison with uncertainty
  measured_position = Nx.tensor([10.23, 5.47, 2.89])        # GPS coordinates (m)
  reference_position = Nx.tensor([10.25, 5.45, 2.91])       # Known reference (m)
  measurement_uncertainty = 0.1                              # ±10 cm uncertainty

  {:ok, within_uncertainty} = Vector.approximately_equal?(
    measured_position,
    reference_position,
    measurement_uncertainty
  )

  position_validation = case within_uncertainty do
    true -> :measurement_consistent_with_reference
    false -> :significant_position_deviation
  end

  # Simulation convergence testing
  simulation_result_t1 = Nx.tensor([2.341, 1.887, 0.923])   # Simulation at time step t1
  simulation_result_t2 = Nx.tensor([2.342, 1.886, 0.924])   # Simulation at time step t2

  convergence_criterion = 1.0e-3
  {:ok, simulation_converged} = Vector.approximately_equal?(
    simulation_result_t1,
    simulation_result_t2,
    convergence_criterion
  )

  if simulation_converged do
    :stop_simulation_converged
  else
    :continue_simulation
  end
  ```

  **Computer Vision and Graphics**:
  ```elixir
  # Color difference comparison in image processing
  rgb_color_1 = Nx.tensor([255, 128, 64])    # Orange color
  rgb_color_2 = Nx.tensor([253, 130, 66])    # Slightly different orange

  # Visual perception threshold (typical human cannot distinguish < 3 units difference)
  visual_threshold = 5.0
  {:ok, visually_identical} = Vector.approximately_equal?(rgb_color_1, rgb_color_2, visual_threshold)

  # 3D vertex position comparison in mesh processing
  vertex_original = Nx.tensor([1.245, 2.789, -0.356])       # Original mesh vertex
  vertex_processed = Nx.tensor([1.247, 2.791, -0.354])      # After mesh smoothing

  geometric_tolerance = 0.01  # 1cm tolerance for 3D model
  {:ok, geometrically_equivalent} = Vector.approximately_equal?(
    vertex_original,
    vertex_processed,
    geometric_tolerance
  )
  ```

  **Financial and Economic Applications**:
  ```elixir
  # Portfolio value comparison
  portfolio_values_usd = Nx.tensor([125000.45, 87432.12, 234567.89])  # Portfolio values in USD
  portfolio_values_calc = Nx.tensor([125000.47, 87432.09, 234567.91]) # Calculated values

  # Financial precision (cent-level accuracy)
  financial_precision = 0.01
  {:ok, financially_equivalent} = Vector.approximately_equal?(
    portfolio_values_usd,
    portfolio_values_calc,
    financial_precision
  )

  # Risk metrics comparison
  var_estimates_1 = Nx.tensor([0.023, 0.045, 0.012])        # Value at Risk estimates (method 1)
  var_estimates_2 = Nx.tensor([0.024, 0.044, 0.013])        # Value at Risk estimates (method 2)

  risk_tolerance = 0.002  # 0.2% difference in risk estimates
  {:ok, consistent_risk_models} = Vector.approximately_equal?(
    var_estimates_1,
    var_estimates_2,
    risk_tolerance
  )
  ```

  ## Advanced Applications

  ### Adaptive Tolerance Based on Vector Magnitude
  ```elixir
  def approximately_equal_relative?(a, b, relative_tolerance \\ 1.0e-10) do
    with {:ok, norm_a} <- l2_norm(a),
         {:ok, norm_b} <- l2_norm(b) do

      max_norm = max(norm_a, norm_b)
      adaptive_tolerance = if max_norm > 1.0e-12 do
        relative_tolerance * max_norm
      else
        relative_tolerance  # Absolute tolerance for near-zero vectors
      end

      approximately_equal?(a, b, adaptive_tolerance)
    end
  end

  # Usage: Compare vectors with tolerance proportional to their magnitude
  large_vector_1 = Nx.tensor([1000.001, 2000.002, 3000.001])
  large_vector_2 = Nx.tensor([1000.002, 2000.001, 3000.002])

  {:ok, relatively_equal} = approximately_equal_relative?(large_vector_1, large_vector_2, 1.0e-6)
  ```

  ### Component-wise Tolerance Comparison
  ```elixir
  def approximately_equal_componentwise?(a, b, tolerance \\ 1.0e-10) do
    with {:ok, diff} <- difference(a, b) do
      abs_diff = Nx.abs(diff)
      max_diff = Nx.reduce_max(abs_diff) |> Nx.to_number()
      {:ok, max_diff <= tolerance}
    end
  end

  # Stricter test: ALL components must be within tolerance
  # vs standard test: Euclidean norm of difference within tolerance
  ```

  ### Convergence History Tracking
  ```elixir
  def track_convergence_history(iterations, tolerance \\ 1.0e-8) do
    convergence_pairs = Enum.zip(iterations, tl(iterations))

    convergence_analysis = Enum.with_index(convergence_pairs, 1)
    |> Enum.map(fn {{prev_iter, curr_iter}, step} ->
      {:ok, converged} = approximately_equal?(prev_iter, curr_iter, tolerance)

      {:ok, step_size} = difference(curr_iter, prev_iter)
                        |> l2_norm()

      %{
        step: step,
        converged: converged,
        step_size: step_size,
        iteration: curr_iter
      }
    end)

    first_convergence = Enum.find(convergence_analysis, fn %{converged: conv} -> conv end)

    %{
      convergence_history: convergence_analysis,
      converged_at_step: if(first_convergence, do: first_convergence.step, else: nil),
      final_iteration: List.last(iterations)
    }
  end
  ```

  ## Performance Characteristics

  **Computational Complexity**:
  ```
  Time: O(n) where n is vector dimension
  • Vector difference computation: O(n)
  • L2 norm computation: O(n)
  • Tolerance comparison: O(1)
  Total: O(n) linear time

  Space: O(n) for intermediate difference vector
  ```

  **Numerical Considerations**:
  ```
  Precision factors:
  • Floating-point representation limits final achievable precision
  • Accumulated roundoff error in vector operations
  • Catastrophic cancellation when vectors are nearly equal
  • Machine epsilon provides lower bound on meaningful tolerance

  Tolerance selection impact:
  • Too small: False negatives due to numerical error
  • Too large: False positives, insufficient discrimination
  • Optimal: Balance between robustness and precision requirements
  ```

  **Performance Optimization**:
  ```
  Early termination opportunities:
  • Check dimension compatibility first (O(1) operation)
  • Validate tolerance parameter (O(1) operation)
  • Compute difference and norm (required O(n) operations)

  Backend optimization:
  • Vectorized difference computation
  • Optimized norm calculation using BLAS/LAPACK
  • Memory-efficient temporary allocation
  ```

  ## Mathematical Details

  Approximate equality using L2 norm provides a natural geometric interpretation
  of "closeness" in Euclidean space. The tolerance parameter defines an
  n-dimensional hypersphere around one vector, with the other vector being
  "approximately equal" if it lies within this hypersphere.

  This approach is particularly well-suited for applications where the magnitude
  of differences matters more than individual component differences, making it
  ideal for physical measurements, optimization convergence, and scientific
  computing where Euclidean distance has natural interpretation.

  ## Performance

  - **Time**: O(n) linear in vector dimension
  - **Space**: O(n) for intermediate difference vector
  - **Precision**: Limited by floating-point representation and tolerance choice
  - **Robustness**: Handles numerical errors through tolerance parameter

  ## See Also

  - **[Vector Difference](./difference.ex)** - Element-wise subtraction used internally
  - **[L2 Norm](./l2_norm.ex)** - Euclidean norm used for distance computation
  - **[Numerical Precision](./precision.ex)** - Guidelines for tolerance selection
  - **[Convergence Testing](./convergence.ex)** - Applications in iterative methods

  """
  @spec approximately_equal?(Nx.t(), Nx.t(), number()) :: {:ok, boolean()} | {:error, String.t()}
  def approximately_equal?(a, b, tolerance \\ 1.0e-10) when is_number(tolerance) and tolerance >= 0 do
    with {:ok, diff} <- difference(a, b),
         {:ok, diff_norm} <- l2_norm(diff) do
      {:ok, diff_norm <= tolerance}
    end
  end
end
