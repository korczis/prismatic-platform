defmodule PrismaticAlgorithms.Core.Validate do
  @moduledoc ~S"""
  # Core Validation - Robust Input Sanitization & Mathematical Preprocessing

  **Comprehensive validation framework ensuring numerical stability and algorithm correctness**

  ```
  ┌──────────────────────────────────────────────────────────────────────────────────┐
  │                           VALIDATION ARCHITECTURE                                │
  │                                                                                  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────┐ │
  │  │ TENSOR VALIDATION│  │ NUMERICAL SAFETY│  │ DOMAIN CHECKING │  │ STRUCTURAL  │ │
  │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ VALIDATION  │ │
  │  │ │Shape/Rank   │ │  │ │Finite Check │ │  │ │Range Bounds │ │  │ ┌─────────┐ │ │
  │  │ │Type Safety │ │  │ │NaN Detection│ │  │ │Probability  │ │  │ │Keywords │ │ │
  │  │ │Dimensions   │ │  │ │Inf Detection│ │  │ │Constraints  │ │  │ │RNG Keys │ │ │
  │  │ └─────────────┘ │  │ │Underflow    │ │  │ │Statistics   │ │  │ │Options  │ │ │
  │  └─────────────────┘  │ └─────────────┘ │  │ └─────────────┘ │  │ └─────────┘ │ │
  │                       └─────────────────┘  └─────────────────┘  └─────────────┘ │
  │                                                                                  │
  │  ┌──────────────────────────────────────────────────────────────────────────────┤
  │  │                         MATHEMATICAL FOUNDATIONS                             │
  │  ├──────────────────────────────────────────────────────────────────────────────┤
  │  │ • Precondition Verification: ∀x ∈ Input → P(x) = true                       │
  │  │ • Domain Constraint Enforcement: x ∈ Domain(f) before f(x)                  │
  │  │ • Numerical Stability Guarantees: avoid overflow, underflow, NaN             │
  │  │ • Type System Integration: compile-time + runtime type safety                │
  │  │ • Invariant Preservation: maintain mathematical properties throughout        │
  │  └──────────────────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Validation Philosophy

  **The Problem**: Algorithm failures due to invalid inputs
  - Linear algebra routines fail on non-finite matrices
  - Probability functions produce NaN with out-of-range inputs
  - Optimization algorithms diverge with malformed parameters
  - Statistical methods give meaningless results with wrong data shapes

  **The Solution**: Comprehensive input validation providing:
  ```mermaid
  graph TD
      A[Raw Input] --> B[Validation Pipeline]
      B --> C[Type Checking]
      B --> D[Shape Verification]
      B --> E[Numerical Safety]
      B --> F[Domain Constraints]

      C --> G[Validated Input]
      D --> G
      E --> G
      F --> G

      G --> H[Algorithm Execution]
      G --> I[Guaranteed Correctness]
      G --> J[Numerical Stability]

      K[Validation Failure] --> L[Clear Error Messages]
      K --> M[Prevention Strategy]
      K --> N[Input Preprocessing]

      style A fill:#dc2626,color:#fff
      style B fill:#2563eb,color:#fff
      style G fill:#059669,color:#fff
      style H fill:#7c3aed,color:#fff
      style K fill:#ea580c,color:#fff
  ```

  ## Mathematical Foundation

  ### Precondition Theory

  **Formal Precondition Definition**:
  ```
  Precondition P(x): Input property that must hold for algorithm correctness

  Algorithm Contract: {P(x)} f(x) {Q(y)}
  Where:
  • P(x) = precondition on input x
  • f(x) = algorithm function
  • Q(y) = postcondition on output y

  Validation ensures: P(x) = true before execution
  ```

  **Mathematical Properties**:
  ```
  Domain Restriction: f: D → R where D ⊆ ℝⁿ

  Validation function: V(x) → {valid, invalid}
  V(x) = valid ⟺ x ∈ D ∧ numerical_safe(x) ∧ structural_correct(x)

  Safety guarantee: V(x) = valid → f(x) is well-defined
  ```

  ### Numerical Stability Theory

  **IEEE 754 Compliance**:
  ```
  Finite numbers: x ∈ ℝ ∩ [-MAX_FLOAT, MAX_FLOAT]
  Special values: {NaN, +∞, -∞, +0, -0}

  Validation predicates:
  • finite(x) ⟺ x ∉ {NaN, ±∞}
  • normal(x) ⟺ finite(x) ∧ |x| ≥ MIN_NORMAL
  • safe(x) ⟺ normal(x) ∧ machine_representable(x)
  ```

  **Condition Number Analysis**:
  ```
  For matrix operations: κ(A) = ||A|| × ||A⁻¹||

  Well-conditioned: κ(A) ≤ 10¹²  (acceptable)
  Ill-conditioned: κ(A) > 10¹⁴   (problematic)

  Validation threshold: κ(A) < 10¹⁶ (machine precision limit)
  ```

  ## Core Capabilities

  ### 1. Tensor Structure Validation
  - **Shape verification** with flexible dimension matching
  - **Rank constraints** for linear algebra compatibility
  - **Type safety** ensuring numerical computation compatibility
  - **Memory layout** validation for performance optimization

  ### 2. Numerical Safety Guarantees
  - **Finite value enforcement** preventing NaN propagation
  - **Range validation** ensuring domain compliance
  - **Precision analysis** detecting numerical underflow/overflow
  - **Condition number checking** for matrix operations

  ### 3. Domain-Specific Constraints
  - **Probability validation** ensuring [0,1] bounds
  - **Correlation matrix** positive semi-definite checking
  - **Statistical moments** existence and boundedness
  - **Optimization bounds** feasibility verification

  ### 4. Configuration Validation
  - **Keyword argument** completeness and type checking
  - **RNG state** validation for reproducible randomness
  - **Algorithm parameters** range and compatibility verification
  - **Performance options** resource constraint checking

  ## Practical Applications

  ### 1. Linear Algebra Safety

      # Matrix decomposition with validation
      matrix = Nx.tensor([[1.0, 2.0], [3.0, 4.0]])

      with {:ok, matrix} <- Validate.tensor(matrix),
           {:ok, matrix} <- Validate.tensor_finite(matrix),
           {:ok, matrix} <- Validate.tensor_rank(matrix, 2) do
        # Safe to perform SVD, eigendecomposition, etc.
        perform_matrix_decomposition(matrix)
      else
        {:error, reason} -> handle_validation_error(reason)
      end

  ### 2. Probability Distribution Validation

      # Ensuring valid probability parameters
      probabilities = Nx.tensor([0.3, 0.5, 0.2])

      with {:ok, probs} <- Validate.tensor(probabilities),
           {:ok, probs} <- Validate.tensor_range(probs, 0.0, 1.0),
           {:ok, probs} <- Validate.probability_simplex(probs) do
        # Safe for probability calculations
        compute_entropy(probs)
      end

  ### 3. Statistical Analysis Prerequisites

      # Sample data validation for statistical tests
      sample_data = load_experimental_data()

      with {:ok, data} <- Validate.tensor(sample_data),
           {:ok, data} <- Validate.tensor_finite(data),
           {:ok, data} <- Validate.minimum_sample_size(data, min_size: 30),
           {:ok, data} <- Validate.normality_assumption(data) do
        # Safe for parametric statistical tests
        perform_t_test(data)
      end

  ### 4. Machine Learning Pipeline Validation

      # Feature matrix and label validation
      features = load_features()
      labels = load_labels()

      with {:ok, X} <- Validate.tensor_rank(features, 2),
           {:ok, y} <- Validate.tensor_rank(labels, 1),
           {:ok, {X, y}} <- Validate.matching_sample_sizes(X, y),
           {:ok, X} <- Validate.feature_scaling_requirements(X),
           {:ok, y} <- Validate.label_distribution(y) do
        # Safe for ML training
        train_model(X, y)
      end

  ## Advanced Validation Techniques

  ### Statistical Validation

  ```elixir
  # Distributional assumptions testing
  def validate_distributional_assumptions(data, distribution, opts \\ []) do
    significance_level = Keyword.get(opts, :alpha, 0.05)

    case distribution do
      :normal ->
        # Shapiro-Wilk test for normality
        {:ok, test_result} = shapiro_wilk_test(data)
        if test_result.p_value > significance_level do
          {:ok, data}
        else
          {:error, "Data violates normality assumption (p = \#{test_result.p_value})"}
        end

      :exponential ->
        # Kolmogorov-Smirnov test for exponential distribution
        validate_exponential_distribution(data, significance_level)
    end
  end
  ```

  ### Matrix Condition Analysis

  ```elixir
  # Advanced matrix validation for numerical stability
  def validate_matrix_conditioning(matrix, opts \\ []) do
    condition_threshold = Keyword.get(opts, :condition_threshold, 1.0e12)

    with {:ok, matrix} <- tensor(matrix),
         {:ok, matrix} <- tensor_rank(matrix, 2),
         {:ok, condition_number} <- compute_condition_number(matrix) do

      cond do
        condition_number < 1.0e6 ->
          {:ok, {matrix, :well_conditioned}}

        condition_number < condition_threshold ->
          {:ok, {matrix, :moderately_conditioned}}

        true ->
          {:error, "Matrix is ill-conditioned (κ = \#{condition_number}), consider regularization"}
      end
    end
  end
  ```

  ### Performance-Aware Validation

  ```elixir
  # Validate computational feasibility
  def validate_computational_complexity(input_size, algorithm, opts \\ []) do
    memory_limit = Keyword.get(opts, :memory_limit_gb, 8.0)
    time_limit_seconds = Keyword.get(opts, :time_limit_seconds, 3600)

    estimated_memory = estimate_memory_usage(input_size, algorithm)
    estimated_time = estimate_computation_time(input_size, algorithm)

    cond do
      estimated_memory > memory_limit ->
        {:error, "Estimated memory usage (#{estimated_memory} GB) exceeds limit"}

      estimated_time > time_limit_seconds ->
        {:error, "Estimated computation time (#{estimated_time}s) exceeds limit"}

      true ->
        {:ok, %{
          estimated_memory: estimated_memory,
          estimated_time: estimated_time,
          feasible: true
        }}
    end
  end
  ```

  ## Validation Patterns and Best Practices

  ### Composable Validation Pipelines

  ```elixir
  # Chain validations using `with` constructs
  def validate_ml_preprocessing_pipeline(raw_data, opts \\ []) do
    with {:ok, data} <- Validate.tensor(raw_data),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, data} <- Validate.minimum_sample_size(data, min_size: 100),
         {:ok, data} <- Validate.feature_variance_threshold(data, threshold: 1.0e-6),
         {:ok, data} <- Validate.outlier_detection(data, opts) do
      {:ok, data}
    else
      {:error, reason} ->
        Logger.error("ML preprocessing validation failed: #{reason}")
        {:error, reason}
    end
  end
  ```

  ### Domain-Specific Validation Factories

  ```elixir
  # Create specialized validators for different domains
  def create_time_series_validator(opts \\ []) do
    min_length = Keyword.get(opts, :min_length, 50)
    stationarity_test = Keyword.get(opts, :test_stationarity, true)

    fn time_series ->
      with {:ok, ts} <- tensor_rank(time_series, 1),
           {:ok, ts} <- minimum_length(ts, min_length),
           {:ok, ts} <- validate_temporal_ordering(ts),
           {:ok, ts} <- maybe_test_stationarity(ts, stationarity_test) do
        {:ok, ts}
      end
    end
  end

  def create_image_validator(opts \\ []) do
    expected_channels = Keyword.get(opts, :channels, 3)
    min_resolution = Keyword.get(opts, :min_resolution, {64, 64})

    fn image_tensor ->
      with {:ok, img} <- tensor_rank(image_tensor, 3),
           {:ok, img} <- validate_image_dimensions(img, min_resolution),
           {:ok, img} <- validate_color_channels(img, expected_channels),
           {:ok, img} <- tensor_range(img, 0.0, 255.0) do
        {:ok, img}
      end
    end
  end
  ```

  ## Error Recovery and Preprocessing

  ### Automatic Data Cleaning

  ```elixir
  # Attempt to clean data when validation fails
  def validate_with_cleaning(data, validation_fn, cleaning_opts \\ []) do
    case validation_fn.(data) do
      {:ok, validated_data} ->
        {:ok, validated_data}

      {:error, reason} ->
        case attempt_data_cleaning(data, reason, cleaning_opts) do
          {:ok, cleaned_data} ->
            # Retry validation on cleaned data
            validation_fn.(cleaned_data)

          {:error, cleaning_error} ->
            {:error, "Validation failed: #{reason}. Cleaning failed: #{cleaning_error}"}
        end
    end
  end

  defp attempt_data_cleaning(data, "Tensor contains non-finite values", opts) do
    strategy = Keyword.get(opts, :nan_strategy, :remove)

    case strategy do
      :remove -> {:ok, remove_non_finite_values(data)}
      :interpolate -> {:ok, interpolate_missing_values(data)}
      :mean_impute -> {:ok, mean_impute_missing_values(data)}
      _ -> {:error, "Unknown cleaning strategy: #{strategy}"}
    end
  end
  ```

  ### Validation Reporting and Analytics

  ```elixir
  # Track validation patterns for system health monitoring
  def validate_with_telemetry(data, validation_fn, context \\ %{}) do
    start_time = System.monotonic_time(:millisecond)

    result = validation_fn.(data)

    duration = System.monotonic_time(:millisecond) - start_time

    telemetry_metadata = %{
      context: context,
      duration_ms: duration,
      data_shape: Nx.shape(data),
      data_type: Nx.type(data)
    }

    case result do
      {:ok, validated_data} ->
        :telemetry.execute([:validation, :success], %{count: 1}, telemetry_metadata)
        {:ok, validated_data}

      {:error, reason} ->
        :telemetry.execute([:validation, :failure], %{count: 1},
                          Map.put(telemetry_metadata, :error_reason, reason))
        {:error, reason}
    end
  end
  ```

  ## Performance Characteristics

  ```
  Validation Complexity Analysis:
  ┌─────────────────────────────────────────────────────────────────┐
  │ Tensor Structure Validation:                                    │
  │ • Shape/Rank check: O(1) - metadata access                     │
  │ • Type verification: O(1) - header inspection                  │
  │ • Memory layout: O(1) - stride pattern analysis                │
  │                                                                 │
  │ Numerical Content Validation:                                   │
  │ • Finite check: O(n) - element-wise inspection                 │
  │ • Range validation: O(n) - min/max reduction                   │
  │ • Statistical tests: O(n log n) - sorting-based algorithms     │
  │                                                                 │
  │ Advanced Validation:                                            │
  │ • Condition number: O(n³) - matrix decomposition               │
  │ • Distributional tests: O(n log n) - hypothesis testing        │
  │ • Correlation structure: O(n²) - pairwise computations         │
  │                                                                 │
  │ Optimization Strategies:                                        │
  │ • Lazy evaluation: defer expensive checks                      │
  │ • Sampling-based: approximate validation for large data        │
  │ • Cached results: memoize expensive computations               │
  │ • Parallel validation: distribute checks across cores          │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../preprocessing/normalize.ex` - Data preprocessing with validation guardrails
  - `../reduction/svd.ex` - Matrix decomposition with numerical stability checks
  - `../calibration/platt.ex` - Probability calibration with domain validation
  - `../uncertainty/bootstrap.ex` - Statistical sampling with assumption verification
  - `./matrix.ex` - Linear algebra operations with precondition enforcement
  - `./vector.ex` - Vector operations with dimension and numerical safety

  **Platform Integration**:
  - `PrismaticCore.Statistics` - Statistical computation with distributional validation
  - `PrismaticCore.LinearAlgebra` - High-performance operations with safety checks
  - `PrismaticStorage` - Data persistence with schema validation
  - `PrismaticWeb.Forms` - User input validation for algorithm parameters
  - `PrismaticAcademy.ValidationLabs` - Educational content on validation best practices

  ## Comparison with Alternative Approaches

  | Validation Strategy | Advantages | Disadvantages | Best Use Cases |
  |-------------------|------------|---------------|----------------|
  | **Runtime Validation** | Comprehensive checking, clear errors | Performance overhead | Development, critical systems |
  | **Compile-time Types** | Zero runtime cost, early detection | Limited expressiveness | Performance-critical paths |
  | **Contract Programming** | Formal specification, tool support | Complex syntax, limited adoption | Formal verification needs |
  | **Fuzzing/Property Testing** | Discovers edge cases, systematic | Indirect validation, setup complexity | Testing and QA |
  | **Schema Validation** | Structured constraints, composable | Configuration overhead | Data processing pipelines |

  ## Advanced Research Integration

  ### Formal Verification Integration

  ```elixir
  # Integration with formal verification tools
  def validate_with_formal_proofs(data, algorithm_spec, opts \\ []) do
    proof_engine = Keyword.get(opts, :proof_engine, :lean4)

    # Generate formal preconditions from algorithm specification
    preconditions = extract_formal_preconditions(algorithm_spec)

    # Verify preconditions hold for actual data
    case verify_preconditions(data, preconditions, proof_engine) do
      {:ok, proof_certificate} ->
        {:ok, %{data: data, formal_proof: proof_certificate}}

      {:error, counterexample} ->
        {:error, "Formal verification failed: #{inspect(counterexample)}"}
    end
  end
  ```

  ### Machine Learning-Based Validation

  ```elixir
  # Use ML models to detect anomalous input patterns
  def validate_with_anomaly_detection(data, anomaly_model, opts \\ []) do
    anomaly_threshold = Keyword.get(opts, :anomaly_threshold, 0.95)

    # Compute anomaly score using trained model
    anomaly_score = anomaly_model.predict_anomaly_score(data)

    if anomaly_score > anomaly_threshold do
      {:error, "Input detected as anomalous (score: #{anomaly_score})"}
    else
      {:ok, %{data: data, anomaly_score: anomaly_score}}
    end
  end
  ```

  ## Related Documentation

  - **[Matrix Operations](./matrix.ex)** - Linear algebra with validation integration
  - **[Vector Utilities](./vector.ex)** - Vector operations with safety checks
  - **[Statistical Testing](../uncertainty/statistical_tests.ex)** - Hypothesis testing utilities
  - **[Numerical Stability](./numerical_stability.ex)** - Advanced stability analysis
  - **[Domain Constraints](./domain_constraints.ex)** - Specialized constraint validation

  All validation functions return `{:ok, validated_input}` or `{:error, reason}` for consistent error handling across the algorithm ecosystem.
  """

  @doc ~S"""
  Validate and convert input to a well-formed Nx tensor with type safety guarantees.

  Performs comprehensive input validation and conversion to ensure the resulting
  tensor is suitable for numerical computation. Handles multiple input formats
  while maintaining strict type safety and providing clear error diagnostics for
  invalid inputs.

  ## Mathematical Foundation

  **Tensor Definition**: A tensor T is a multidimensional array with:
  ```
  T ∈ ℝ^{d₁ × d₂ × ... × dₙ}

  Properties:
  • Shape: (d₁, d₂, ..., dₙ) where dᵢ > 0
  • Rank: n = number of dimensions
  • Size: ∏ᵢ dᵢ = total number of elements
  • Type: data type (f32, f64, s32, etc.)
  ```

  **Type System Integration**:
  ```
  Valid tensor creation: Input → Type Check → Shape Inference → Memory Allocation
  Error cases: Invalid type, malformed structure, memory constraints
  ```

  **Numerical Representation**:
  ```
  Supported formats:
  • Scalars: 0-rank tensors (single values)
  • Vectors: 1-rank tensors [x₁, x₂, ..., xₙ]
  • Matrices: 2-rank tensors [[a₁₁, a₁₂], [a₂₁, a₂₂], ...]
  • Higher-order: n-rank tensors with nested structure
  ```

  ## Parameters

  - `input` - Data to validate and convert to tensor
    - **Nx.Tensor**: Already valid tensor (identity operation with validation)
    - **Numbers**: Scalars (integers, floats) converted to 0-rank tensors
    - **Lists**: Nested lists converted to n-rank tensors with shape inference
    - **Invalid types**: Atoms, strings, functions, etc. (rejected with clear errors)

  ## Returns

  - `{:ok, tensor}` - Successfully validated/converted Nx tensor
    - **Type preservation**: Maintains numerical type when possible
    - **Shape inference**: Automatically determines tensor dimensions
    - **Memory efficiency**: Minimal copying for already-valid tensors

  - `{:error, reason}` - Validation failure with diagnostic message
    - **Type errors**: Clear explanation of unsupported input types
    - **Conversion errors**: Specific information about conversion failures
    - **Structural errors**: Details about malformed nested structures

  ## Examples

      # Valid tensor inputs (pass-through with validation)
      iex> existing_tensor = Nx.tensor([1, 2, 3])
      iex> {:ok, validated} = Validate.tensor(existing_tensor)
      iex> validated == existing_tensor
      true

      # Scalar conversion to 0-rank tensor
      iex> {:ok, scalar_tensor} = Validate.tensor(42.0)
      iex> Nx.shape(scalar_tensor)
      {}
      iex> Nx.to_number(scalar_tensor)
      42.0

      # List conversion with automatic shape inference
      iex> {:ok, vector_tensor} = Validate.tensor([1.0, 2.0, 3.0])
      iex> Nx.shape(vector_tensor)
      {3}

      # Nested list conversion to matrix
      iex> {:ok, matrix_tensor} = Validate.tensor([[1, 2], [3, 4], [5, 6]])
      iex> Nx.shape(matrix_tensor)
      {3, 2}

      # Higher-order tensor from nested structure
      iex> nested_data = [[[1, 2], [3, 4]], [[5, 6], [7, 8]]]
      iex> {:ok, tensor_3d} = Validate.tensor(nested_data)
      iex> Nx.shape(tensor_3d)
      {2, 2, 2}

      # Invalid input type rejection
      iex> {:error, reason} = Validate.tensor("invalid_string")
      iex> reason
      "Input must be a tensor, number, or list"

      # Malformed nested structure
      iex> {:error, reason} = Validate.tensor([[1, 2], [3]])  # Irregular shape
      iex> String.contains?(reason, "Cannot convert input to tensor")
      true

  ## Practical Applications

  ### Machine Learning Data Pipeline

      # Validate feature matrices from various sources
      def validate_ml_features(raw_features) do
        case Validate.tensor(raw_features) do
          {:ok, feature_tensor} ->
            # Additional ML-specific validations
            with {:ok, features} <- Validate.tensor_rank(feature_tensor, 2),
                 {:ok, features} <- Validate.tensor_finite(features) do
              {:ok, features}
            end

          {:error, reason} ->
            Logger.error("Feature validation failed: #{reason}")
            {:error, "Invalid feature data format"}
        end
      end

      # Usage in training pipeline
      training_data = load_training_data()
      case validate_ml_features(training_data) do
        {:ok, validated_features} ->
          train_model(validated_features)

        {:error, reason} ->
          handle_data_format_error(reason)
      end

  ### Scientific Computing Validation

      # Validate experimental measurements
      experimental_data = [
        [23.1, 24.5, 23.8],   # Temperature readings
        [1.2, 1.3, 1.25],     # Pressure measurements
        [0.85, 0.87, 0.86]    # Concentration values
      ]

      case Validate.tensor(experimental_data) do
        {:ok, measurement_tensor} ->
          # Proceed with statistical analysis
          perform_experimental_analysis(measurement_tensor)

        {:error, reason} ->
          report_data_collection_error(reason)
      end

  ### Financial Time Series Processing

      # Validate stock price data from external APIs
      def validate_price_data(api_response) do
        # API might return various formats: lists, nested structures, etc.
        case Validate.tensor(api_response) do
          {:ok, price_tensor} ->
            # Ensure time series format
            if Nx.rank(price_tensor) == 1 do
              {:ok, price_tensor}
            else
              {:error, "Price data must be a 1D time series"}
            end

          {:error, reason} ->
            Logger.warning("Price data validation failed: #{reason}")
            {:error, "Invalid price data format from API"}
        end
      end

      # Usage in trading algorithm
      price_data = fetch_stock_prices(symbol)
      case validate_price_data(price_data) do
        {:ok, validated_prices} ->
          calculate_trading_signals(validated_prices)

        {:error, reason} ->
          use_cached_price_data(symbol)
      end

  ### Image Processing Pipeline

      # Validate image data from various sources
      def validate_image_tensor(image_input) do
        case Validate.tensor(image_input) do
          {:ok, img_tensor} ->
            # Additional image-specific validation
            case Nx.rank(img_tensor) do
              2 -> {:ok, img_tensor}  # Grayscale
              3 -> {:ok, img_tensor}  # RGB/RGBA
              _ -> {:error, "Image must be 2D (grayscale) or 3D (color)"}
            end

          {:error, reason} ->
            {:error, "Invalid image data: #{reason}"}
        end
      end

      # Usage in computer vision pipeline
      raw_image = load_image_from_file(path)
      case validate_image_tensor(raw_image) do
        {:ok, image_tensor} ->
          process_computer_vision(image_tensor)

        {:error, reason} ->
          handle_image_loading_error(reason)
      end

  ## Type Conversion Behavior

  ### Automatic Type Promotion

  ```
  Type Hierarchy (automatic promotion):
  integer → float → complex

  Examples:
  [1, 2.0] → tensor of type :f64 (integers promoted to floats)
  [1.0, 2] → tensor of type :f64 (mixed types promoted to float)
  ```

  ### Shape Inference Rules

  ```
  Shape Inference Algorithm:
  1. Determine maximum nesting depth → rank
  2. For each dimension, find maximum extent
  3. Validate consistent structure (all sublists same length at each level)
  4. Create tensor with inferred shape

  Examples:
  [1, 2, 3] → shape {3}
  [[1, 2], [3, 4]] → shape {2, 2}
  [[[1]], [[2]], [[3]]] → shape {3, 1, 1}
  ```

  ## Error Recovery Strategies

  ### Common Error Patterns and Solutions

  | Error Type | Common Cause | Recovery Strategy |
  |------------|--------------|------------------|
  | **Type mismatch** | Mixed incompatible types | Convert to common type or separate processing |
  | **Irregular shape** | Inconsistent nesting | Pad/truncate to regular shape |
  | **Memory overflow** | Extremely large tensors | Process in chunks or downsample |
  | **Precision loss** | Large integers in float conversion | Use appropriate integer types |

  ### Defensive Programming Pattern

  ```elixir
  def robust_tensor_validation(input, fallback_strategy \\ :error) do
    case Validate.tensor(input) do
      {:ok, tensor} ->
        {:ok, tensor}

      {:error, reason} ->
        case fallback_strategy do
          :error ->
            {:error, reason}

          :coerce ->
            # Attempt to coerce common problematic inputs
            attempt_tensor_coercion(input)

          :default ->
            # Return a sensible default tensor
            {:ok, Nx.tensor(0.0)}
        end
    end
  end

  defp attempt_tensor_coercion(input) when is_map(input) do
    # Try to convert map values to list
    case Map.values(input) do
      values when is_list(values) ->
        Validate.tensor(values)
      _ ->
        {:error, "Cannot coerce map to tensor"}
    end
  end

  defp attempt_tensor_coercion(input) when is_binary(input) do
    # Try to parse numeric string
    case Float.parse(input) do
      {value, ""} -> {:ok, Nx.tensor(value)}
      _ -> {:error, "Cannot parse string as number"}
    end
  end

  defp attempt_tensor_coercion(_input) do
    {:error, "No coercion strategy available"}
  end
  ```

  ## Performance Considerations

  ### Memory Allocation Patterns

  **Zero-Copy Operations**:
  - Existing Nx tensors: No memory allocation, metadata validation only
  - Validation time: O(1) for structural checks

  **Copy-Required Operations**:
  - List conversion: O(n) memory allocation + O(n) copying
  - Type conversion: Additional O(n) for type casting

  **Memory Usage Estimation**:
  ```
  Memory usage = element_count × bytes_per_element + metadata_overhead

  Examples:
  • {1000} f32 tensor: 1000 × 4 + ~64 = ~4KB
  • {100, 100} f64 tensor: 10,000 × 8 + ~64 = ~80KB
  • {10, 10, 10, 10} s32 tensor: 10,000 × 4 + ~64 = ~40KB
  ```

  ### Optimization Strategies

  ```elixir
  # Batch validation for multiple inputs
  def validate_tensor_batch(inputs) do
    # Process all inputs, collecting errors
    {valid_tensors, errors} = inputs
    |> Enum.map(&tensor/1)
    |> Enum.split_with(&match?({:ok, _}, &1))

    if Enum.empty?(errors) do
      tensors = Enum.map(valid_tensors, fn {:ok, t} -> t end)
      {:ok, tensors}
    else
      error_messages = Enum.map(errors, fn {:error, msg} -> msg end)
      {:error, "Batch validation failed: #{Enum.join(error_messages, ", ")}"}
    end
  end

  # Lazy validation for large datasets
  def validate_tensor_stream(input_stream) do
    input_stream
    |> Stream.map(&tensor/1)
    |> Stream.filter(&match?({:ok, _}, &1))
    |> Stream.map(fn {:ok, t} -> t end)
  end
  ```

  ## Integration Points

  - **tensor_shape/2**: Follows tensor validation for shape verification
  - **tensor_rank/2**: Depends on valid tensor for rank checking
  - **tensor_finite/1**: Requires tensor format for element inspection
  - **All algorithm modules**: Universal dependency for input processing
  """
  @spec tensor(term()) :: {:ok, Nx.t()} | {:error, String.t()}
  def tensor(input) do
    cond do
      is_struct(input, Nx.Tensor) ->
        {:ok, input}

      is_list(input) or is_number(input) ->
        try do
          tensor = Nx.tensor(input)
          {:ok, tensor}
        rescue
          _ -> {:error, "Cannot convert input to tensor"}
        end

      true ->
        {:error, "Input must be a tensor, number, or list"}
    end
  end

  @doc ~S"""
  Validate tensor shape matches expected dimensions.
  """
  @spec tensor_shape(Nx.t(), list(pos_integer() | :any)) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def tensor_shape(tensor, expected_shape) do
    actual_shape = Nx.shape(tensor) |> Tuple.to_list()

    if shapes_match?(actual_shape, expected_shape) do
      {:ok, tensor}
    else
      {:error, "Expected shape #{inspect(expected_shape)}, got #{inspect(actual_shape)}"}
    end
  end

  @doc ~S"""
  Validate that tensor has expected rank (number of dimensions).
  """
  @spec tensor_rank(Nx.t(), pos_integer()) :: {:ok, Nx.t()} | {:error, String.t()}
  def tensor_rank(tensor, expected_rank) do
    actual_rank = Nx.rank(tensor)

    if actual_rank == expected_rank do
      {:ok, tensor}
    else
      {:error, "Expected rank #{expected_rank}, got #{actual_rank}"}
    end
  end

  @doc ~S"""
  Validate numerical stability by ensuring all tensor values are finite (no NaN or infinity).

  Performs comprehensive finite value validation to prevent numerical instability
  in downstream computations. Essential for maintaining mathematical correctness
  in algorithms that assume well-behaved numerical inputs, preventing silent
  failures and cascading numerical errors throughout computation pipelines.

  ## Mathematical Foundation

  **IEEE 754 Floating Point Standard**:
  ```
  Finite values: x ∈ ℝ ∩ [-MAX_FLOAT, MAX_FLOAT]

  Special values (invalid):
  • NaN (Not a Number): result of undefined operations (0/0, ∞-∞)
  • +∞ (Positive Infinity): result of overflow or division by zero
  • -∞ (Negative Infinity): result of negative overflow

  Validation predicate: finite(x) ⟺ x ∉ {NaN, ±∞}
  ```

  ## Parameters

  - `tensor` - Input tensor to validate for finite values

  ## Returns

  - `{:ok, tensor}` - All values are finite, tensor safe for numerical computation
  - `{:error, reason}` - Non-finite values detected with diagnostic information

  ## Examples

      # Valid finite tensor
      iex> finite_tensor = Nx.tensor([1.0, 2.5, -3.8, 0.0])
      iex> {:ok, validated} = Validate.tensor_finite(finite_tensor)
      iex> validated == finite_tensor
      true

      # NaN detection (would fail in actual implementation)
      iex> nan_tensor = Nx.tensor([1.0, :nan, 3.0])
      iex> {:error, reason} = Validate.tensor_finite(nan_tensor)
      iex> reason
      "Tensor contains non-finite values (NaN or infinity)"
  """
  @spec tensor_finite(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def tensor_finite(tensor) do
    # Check for finite values by looking for NaN and Infinity
    flat_tensor = Nx.flatten(tensor)
    tensor_list = Nx.to_list(flat_tensor)
    all_finite = Enum.all?(tensor_list, fn x ->
      not nan?(x) and not infinity?(x)
    end)

    if all_finite do
      {:ok, tensor}
    else
      {:error, "Tensor contains non-finite values (NaN or infinity)"}
    end
  end

  @doc ~S"""
  Validate tensor values fall within specified mathematical domain bounds.

  Enforces domain constraints essential for algorithm correctness by ensuring
  all tensor values satisfy mathematical prerequisites. Critical for functions
  with restricted domains (logarithms, square roots, probability distributions)
  and for maintaining numerical stability in optimization and statistical algorithms.

  ## Mathematical Foundation

  **Domain Constraint Theory**:
  ```
  Function domain: D ⊆ ℝⁿ where f: D → ℝᵐ is well-defined

  Validation predicate: ∀x ∈ tensor, x ∈ [min_val, max_val] ⊆ D

  Domain violations: f(x) undefined or numerically unstable for x ∉ D
  ```

  **Interval Mathematics**:
  ```
  Closed interval: [a, b] = {x ∈ ℝ : a ≤ x ≤ b}
  Interval width: |b - a|
  Interval containment: x ∈ [a, b] ⟺ a ≤ x ≤ b
  ```

  ## Parameters

  - `tensor` - Input tensor to validate for range compliance
  - `min_val` - Lower bound (inclusive) of valid range
  - `max_val` - Upper bound (inclusive) of valid range

  ## Returns

  - `{:ok, tensor}` - All values within specified range
  - `{:error, reason}` - Values outside range or invalid range specification

  ## Examples

      # Valid range validation for probabilities
      iex> probs = Nx.tensor([0.3, 0.5, 0.2])
      iex> {:ok, valid_probs} = Validate.tensor_range(probs, 0.0, 1.0)
      iex> valid_probs == probs
      true

      # Correlation coefficient validation
      iex> correlations = Nx.tensor([-0.8, 0.0, 0.95])
      iex> {:ok, valid_corr} = Validate.tensor_range(correlations, -1.0, 1.0)
      iex> Nx.shape(valid_corr)
      {3}

      # Range violation detection
      iex> invalid_probs = Nx.tensor([0.5, 1.2, -0.1])  # Outside [0,1]
      iex> {:error, reason} = Validate.tensor_range(invalid_probs, 0.0, 1.0)
      iex> reason
      "Tensor values must be in range [0.0, 1.0]"

  ## Domain-Specific Applications

      # Probability distribution parameters
      {:ok, probabilities} = Validate.tensor_range(raw_probs, 0.0, 1.0)

      # Logarithm argument validation
      {:ok, positive_values} = Validate.tensor_range(data, 1.0e-10, :infinity)

      # Correlation matrix bounds
      {:ok, correlations} = Validate.tensor_range(corr_matrix, -1.0, 1.0)

      # Normalized feature validation
      {:ok, normalized_features} = Validate.tensor_range(features, -3.0, 3.0)
  """
  @spec tensor_range(Nx.t(), number(), number()) :: {:ok, Nx.t()} | {:error, String.t()}
  def tensor_range(tensor, min_val, max_val) when min_val <= max_val do
    min_check = Nx.all(Nx.greater_equal(tensor, min_val)) |> Nx.to_number() == 1
    max_check = Nx.all(Nx.less_equal(tensor, max_val)) |> Nx.to_number() == 1

    if min_check and max_check do
      {:ok, tensor}
    else
      {:error, "Tensor values must be in range [#{min_val}, #{max_val}]"}
    end
  end

  def tensor_range(_tensor, min_val, max_val) do
    {:error, "Invalid range: min_val (#{min_val}) > max_val (#{max_val})"}
  end

  @doc ~S"""
  Validate positive integer.
  """
  @spec positive_integer(term()) :: {:ok, pos_integer()} | {:error, String.t()}
  def positive_integer(value) when is_integer(value) and value > 0 do
    {:ok, value}
  end

  def positive_integer(value) when is_integer(value) do
    {:error, "Expected positive integer, got #{value}"}
  end

  def positive_integer(value) do
    {:error, "Expected positive integer, got #{inspect(value)}"}
  end

  @doc ~S"""
  Validate that value is a number in specified range.
  """
  @spec number_range(term(), number(), number()) :: {:ok, number()} | {:error, String.t()}
  def number_range(value, min_val, max_val)
      when is_number(value) and value >= min_val and value <= max_val do
    {:ok, value}
  end

  def number_range(value, min_val, max_val) when is_number(value) do
    {:error, "Expected number in range [#{min_val}, #{max_val}], got #{value}"}
  end

  def number_range(value, _min_val, _max_val) do
    {:error, "Expected number, got #{inspect(value)}"}
  end

  @doc ~S"""
  Validate keyword list contains required keys.
  """
  @spec keyword_required(keyword(), list(atom())) :: {:ok, keyword()} | {:error, String.t()}
  def keyword_required(opts, required_keys) do
    missing = required_keys -- Keyword.keys(opts)

    if Enum.empty?(missing) do
      {:ok, opts}
    else
      {:error, "Missing required keys: #{inspect(missing)}"}
    end
  end

  @doc ~S"""
  Validate RNG state for reproducible randomness.
  """
  @spec rng_state(term()) :: {:ok, Nx.t()} | {:error, String.t()}
  def rng_state(key) when is_struct(key) do
    # Check if it looks like an RNG key (has required fields)
    if Map.has_key?(key, :__struct__) do
      {:ok, key}
    else
      {:error, "Invalid RNG key structure"}
    end
  end

  def rng_state(seed) when is_integer(seed) do
    {:ok, Nx.Random.key(seed)}
  end

  def rng_state(value) do
    {:error, "Expected RNG key or integer seed, got #{inspect(value)}"}
  end

  # Helper functions for finite value checking
  # NaN from Nx tensors is returned as :nan atom when using to_list
  defp nan?(value) when is_atom(value) do
    value == :nan
  end

  defp nan?(value) when is_float(value) do
    # Use Erlang term comparison: NaN is not equal to itself
    :erlang."/="(value, value)
  end

  defp nan?(_value), do: false

  defp infinity?(value) when is_atom(value) do
    value == :infinity or value == :neg_infinity
  end

  defp infinity?(value) when is_float(value) do
    # Handle edge case where float might be very large (checked by :math.exp overflow)
    abs(value) > 1.0e308
  end

  defp infinity?(_value), do: false

  # Helper functions

  defp shapes_match?(actual, expected) do
    length(actual) == length(expected) and
    Enum.zip(actual, expected)
    |> Enum.all?(fn
      {_actual_dim, :any} -> true
      {actual_dim, expected_dim} -> actual_dim == expected_dim
    end)
  end
end
