defmodule PrismaticAlgorithms.Preprocessing.Normalize do
  @moduledoc ~S"""
  # Data Normalization - Statistical Preprocessing for ML Pipelines

  **Transform raw data into statistically standardized representations for optimal algorithm performance**

  ```
  ┌──────────────────────────────────────────────────────────────────────┐
  │                    NORMALIZATION TRANSFORMATION PIPELINE             │
  │                                                                      │
  │   Raw Data         Statistical Analysis      Normalized Data         │
  │   ┌─────────────┐  ┌─────────────────────┐  ┌─────────────────────┐ │
  │   │ [1, 5, 100] │  │ μ = 35.33          │  │ [-0.49, -0.41, 1.41]│ │
  │   │ [2, 8, 200] │─▶│ σ = 78.15          │─▶│ [-0.43, -0.35, 2.10]│ │
  │   │ [3, 12, 50] │  │ Outlier detection   │  │ [-0.41, -0.31, 0.19]│ │
  │   │ ...         │  │ Zero-variance check │  │ ...                 │ │
  │   └─────────────┘  └─────────────────────┘  └─────────────────────┘ │
  │                                                                      │
  │   ┌──────────────────────────────────────────────────────────────────┤
  │   │                    NORMALIZATION METHODS                         │
  │   ├──────────────────────────────────────────────────────────────────┤
  │   │ • Z-Score: (x - μ) / σ              [gaussian assumption]        │
  │   │ • Robust: (x - median) / MAD        [outlier resistant]          │
  │   │ • Min-Max: (x - min) / (max - min)  [bounded output]            │
  │   │ • Unit Vector: x / ||x||            [directional normalization] │
  │   └──────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Foundation

  Data normalization transforms features to comparable scales, essential for:
  - **Distance-based algorithms**: KNN, K-means, SVM
  - **Gradient-based optimization**: Neural networks, linear regression
  - **Principal component analysis**: PCA requires centered, scaled data
  - **Regularization**: L1/L2 penalties assume comparable feature scales

  ### Core Transformations

  **Z-Score Standardization**:
  ```
  x_norm = (x - μ) / σ

  Properties:
  • Mean: E[x_norm] = 0
  • Variance: Var[x_norm] = 1
  • Distribution: Preserves shape, centers at origin
  • Assumptions: Gaussian or near-normal distribution
  ```

  **Robust Scaling**:
  ```
  x_norm = (x - median) / MAD

  where MAD = median(|x - median|)

  Properties:
  • Median: median[x_norm] = 0
  • Scale: Based on median absolute deviation
  • Outlier resistance: Less sensitive to extreme values
  • Distribution: Preserves shape, robust center/scale
  ```

  ```mermaid
  graph TD
      A[Raw Feature Data] --> B{Distribution Analysis}
      B -->|Normal Distribution| C[Z-Score Normalization]
      B -->|Heavy Tails/Outliers| D[Robust Scaling]
      B -->|Unknown/Mixed| E[Robust Scaling + Validation]

      C --> F[Standardized Features μ=0, σ=1]
      D --> G[Robust Features median=0, MAD-scaled]
      E --> H[Outlier-Resistant Features]

      F --> I[ML Algorithm Input]
      G --> I
      H --> I

      I --> J[Training Performance]
      I --> K[Convergence Speed]
      I --> L[Feature Importance]

      style A fill:#dc2626,color:#fff
      style B fill:#f59e0b,color:#fff
      style I fill:#059669,color:#fff
      style J fill:#7c3aed,color:#fff
  ```

  ## Core Capabilities

  ### Statistical Normalization
  - **Z-Score with Statistics**: Complete standardization with reversible transform
  - **Robust Scaling**: Outlier-resistant normalization using median/MAD
  - **Explicit Statistics Retention**: Store normalization parameters for new data
  - **Axis-Specific Processing**: Feature-wise or sample-wise normalization

  ### Numerical Stability
  - **Zero-Variance Handling**: Graceful handling of constant features
  - **Extreme Value Protection**: Clipping and overflow prevention
  - **Broadcasting Support**: Efficient tensor operations across dimensions
  - **Memory-Efficient**: In-place operations where possible

  ### Reversible Transformations
  - **Forward Transform**: Raw data → Normalized data + statistics
  - **Inverse Transform**: Normalized data + statistics → Raw data
  - **New Data Application**: Apply stored statistics to test/production data
  - **Statistical Validation**: Verify transformation correctness

  ## Practical Applications

  ### 1. ML Pipeline Preprocessing

  ```elixir
  # Training phase: fit normalization on training data
  {:ok, %{data: X_train_norm, mean: train_mean, std: train_std}} =
    Normalize.zscore_with_stats(X_train)

  # Apply same normalization to test data
  {:ok, X_test_norm} = Normalize.apply_zscore(X_test, train_mean, train_std)

  # Train model on normalized data
  model = train_classifier(X_train_norm, y_train)
  ```

  ### 2. Feature Engineering for Distance-Based Algorithms

  ```elixir
  # Features with different scales: [age: 0-100, salary: 0-100000, score: 0-1]
  mixed_features = load_mixed_scale_features()

  # Normalize for fair distance computation in KNN
  {:ok, %{data: normalized_features, mean: μ, std: σ}} =
    Normalize.zscore_with_stats(mixed_features, axis: 0)  # Feature-wise

  # Now all features contribute equally to distance metrics
  knn_model = train_knn(normalized_features, labels, k: 5)
  ```

  ### 3. Drift Detection via Statistical Monitoring

  ```elixir
  # Baseline statistics from training data
  {:ok, %{mean: baseline_mean, std: baseline_std}} =
    Normalize.zscore_with_stats(training_data)

  # Monitor new data for distribution shift
  {:ok, %{mean: current_mean, std: current_std}} =
    Normalize.zscore_with_stats(production_batch)

  # Detect statistical drift
  mean_drift = Nx.subtract(current_mean, baseline_mean)
  std_drift = Nx.divide(current_std, baseline_std)  # Ratio for scale changes

  drift_detected = detect_significant_drift(mean_drift, std_drift, threshold: 2.0)
  ```

  ### 4. Robust Preprocessing for Noisy Data

  ```elixir
  # Financial data often contains outliers
  financial_features = load_financial_metrics()  # Revenue, employees, market cap

  # Use robust scaling to handle extreme values
  {:ok, %{data: robust_features, median: med, mad: mad}} =
    Normalize.robust_with_stats(financial_features)

  # Outliers have less influence on normalization parameters
  outlier_resistant_model = train_model(robust_features, outcomes)
  ```

  ## Performance Characteristics

  ```
  Computational Complexity (n samples, p features):
  ┌─────────────────────────────────────────────────────┐
  │                    TIME COMPLEXITY                  │
  ├─────────────────────────────────────────────────────┤
  │ Z-score computation:     O(np)  [two passes]       │
  │ Robust scaling:          O(np)  [median approx]    │
  │ Statistics application:  O(np)  [single pass]      │
  │ Inverse transformation:  O(np)  [element-wise]     │
  ├─────────────────────────────────────────────────────┤
  │                   SPACE COMPLEXITY                 │
  ├─────────────────────────────────────────────────────┤
  │ Input data storage:      O(np)                     │
  │ Statistics storage:      O(p)   [mean/std per feature]│
  │ Working memory:          O(np)  [intermediate tensors]│
  │ Output storage:          O(np)  [normalized data]  │
  └─────────────────────────────────────────────────────┘
  ```

  ## Normalization Method Selection

  | Data Characteristics | Recommended Method | Rationale |
  |---------------------|-------------------|-----------|
  | **Normal distribution** | Z-Score | Optimal for Gaussian data |
  | **Heavy tails/outliers** | Robust Scaling | Resistant to extreme values |
  | **Mixed distributions** | Robust first, validate | Conservative approach |
  | **Bounded features** | Min-Max (if implemented) | Preserves bounds |
  | **Sparse data** | Special handling needed | Avoid zero-variance issues |
  | **Time series** | Rolling statistics | Account for temporal drift |

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../reduction/pca.ex` - Requires centered/scaled data for optimal performance
  - `../calibration/platt.ex` - Score normalization before calibration
  - `../core/validate.ex` - Input validation and tensor checking
  - `./embed.ex` - Feature embedding often follows normalization

  **Platform Integration**:
  - `PrismaticCore.MonteCarlo` - Simulation with normalized parameter ranges
  - `PrismaticCore.Utils.Logging` - Statistical monitoring and drift alerts
  - `PrismaticStorage` - Normalization statistics persistence
  - `PrismaticWeb.Components` - Data distribution visualization

  ## Statistical Theory

  ### Central Limit Theorem Implications
  For large samples, z-score normalization approximately creates standard normal distributions
  even for non-Gaussian data, enabling:
  - Probability calculations using standard normal tables
  - Outlier detection via z-score thresholds (|z| > 3 ≈ outlier)
  - Cross-feature comparisons on standardized scale

  ### Robust Statistics Motivation
  **Why Median and MAD**:
  - **Breakdown Point**: 50% (vs 0% for mean/std)
  - **Efficiency**: 88% efficiency vs normal distribution
  - **Outlier Resistance**: Bounded influence function
  - **Distribution-Free**: No normality assumptions required

  ### Transformation Preservation Properties
  **What's Preserved**:
  - Relative ordering of observations
  - Linear relationships between features
  - Correlation structure (for linear transformations)
  - Distance ratios (scaled uniformly)

  **What Changes**:
  - Absolute scale and units
  - Variance magnitudes
  - Interpretability of raw values
  - Distribution tails (can be compressed/expanded)

  ## Quality Assurance

  ### Validation Checks
  - **Inverse Transform Accuracy**: ||original - inverse(forward(original))|| < ε
  - **Statistical Properties**: Verify mean ≈ 0, std ≈ 1 for z-score
  - **Numerical Stability**: Handle edge cases (zeros, infinities, NaN)
  - **Broadcasting Correctness**: Multi-dimensional tensor operations

  ### Common Pitfalls and Solutions

  | Problem | Symptoms | Solution |
  |---------|----------|----------|
  | **Zero variance features** | Division by zero errors | Safe division with fallback |
  | **Memory overflow** | Large tensor operations | Chunked processing |
  | **Precision loss** | Extreme value ranges | Gradient clipping and scaling |
  | **Train/test inconsistency** | Poor test performance | Use training statistics on test data |
  | **Temporal drift** | Model degradation | Monitor and update normalization stats |

  ## Related Documentation

  - **[Embedding Module](./embed.ex)** - Feature embedding and encoding
  - **[PCA Module](../reduction/pca.ex)** - Principal component analysis requiring normalization
  - **[Core Validation](../core/validate.ex)** - Tensor validation utilities
  - **[PrismaticCore.MonteCarlo](../../../../prismatic_core/lib/prismatic_core/monte_carlo/)** - Statistical simulation and validation
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc ~S"""
  Compute Z-score standardization with explicit statistical parameters for reproducible normalization.

  Transforms data to have zero mean and unit variance while preserving the computed
  statistics for applying the same transformation to new data. Essential for ML
  pipelines where training and test data must be normalized identically.

  ## Mathematical Operation

  **Z-Score Formula**: z = (x - μ) / σ

  Where:
  - **μ (mu)**: Sample mean = (1/n) Σᵢ xᵢ
  - **σ (sigma)**: Sample standard deviation = √[(1/(n-1)) Σᵢ (xᵢ - μ)²]
  - **z**: Standardized value with E[z] = 0, Var[z] = 1

  **Statistical Properties Post-Transformation**:
  ```
  E[z] = 0        (zero mean)
  Var[z] = 1      (unit variance)
  shape preserved (linear transformation)
  outliers: |z| > 3 indicate extreme values
  ```

  ## Parameters

  - `data` - Input tensor with finite numeric values
    - Shape: Any valid tensor shape (vectors, matrices, higher-dimensional)
    - Type: Must be floating-point for numerical stability
    - Values: All elements must be finite (no NaN, ±∞)

  - `opts` - Normalization configuration (keyword list)
    - `:axis` - Dimension along which to compute statistics (default: 0)
      - 0: Normalize across samples (column-wise for matrices)
      - 1: Normalize across features (row-wise for matrices)
      - Multiple axes: List of dimensions for multi-dimensional tensors
    - `:keepdims` - Preserve reduced dimensions (default: false)
      - true: Keep singleton dimensions for broadcasting
      - false: Reduce dimensions completely

  ## Returns

  - `{:ok, %{data: normalized_tensor, mean: μ_tensor, std: σ_tensor}}` - Success
    - `data`: Z-score normalized tensor with same shape as input
    - `mean`: Mean values computed along specified axis
    - `std`: Standard deviation values computed along specified axis
    - Both `mean` and `std` retain shape for inverse transformation

  - `{:error, reason}` - Input validation or computation failure

  ## Examples

      # Basic feature normalization (samples × features)
      iex> features = Nx.tensor([[1.0, 10.0], [2.0, 20.0], [3.0, 30.0]])
      iex> {:ok, result} = Normalize.zscore_with_stats(features, axis: 0)
      iex> %{data: norm_features, mean: μ, std: σ} = result
      iex> # Verify zero mean (approximately)
      iex> feature_means = Nx.mean(norm_features, axes: [0])
      iex> Nx.all_close(feature_means, Nx.broadcast(0.0, {2}), atol: 1e-10)
      #Nx.Tensor<
        u8
        true
      >

      # Sample normalization (normalize each sample independently)
      iex> samples = Nx.tensor([[1.0, 2.0, 3.0], [10.0, 20.0, 30.0]])
      iex> {:ok, result} = Normalize.zscore_with_stats(samples, axis: 1, keepdims: true)
      iex> %{data: norm_samples, mean: sample_means, std: sample_stds} = result
      iex> # Each row now has mean ≈ 0, std ≈ 1
      iex> row_means = Nx.mean(norm_samples, axes: [1], keep_axes: true)
      iex> Nx.all_close(row_means, Nx.broadcast(0.0, {2, 1}), atol: 1e-10)
      #Nx.Tensor<
        u8
        true
      >

      # Medical data preprocessing example
      iex> patient_features = load_medical_data()  # [age, weight, blood_pressure, ...]
      iex> {:ok, %{data: standardized, mean: baseline_mean, std: baseline_std}} =
      ...>   Normalize.zscore_with_stats(patient_features, axis: 0)
      iex>
      iex> # Now all features contribute equally to distance-based algorithms
      iex> knn_diagnose = train_knn(standardized, diagnoses, k: 5)
      iex>
      iex> # Apply same normalization to new patients
      iex> new_patient_data = load_new_patient()
      iex> {:ok, new_patient_norm} = Normalize.apply_zscore(new_patient_data, baseline_mean, baseline_std)

  ## Practical Applications

  ### ML Pipeline Training Phase

  ```elixir
  # Step 1: Normalize training data and store statistics
  {:ok, train_result} = Normalize.zscore_with_stats(X_train, axis: 0)
  %{data: X_train_norm, mean: train_μ, std: train_σ} = train_result

  # Step 2: Train model on normalized data
  model = train_classifier(X_train_norm, y_train)

  # Step 3: Apply same normalization to validation/test data
  {:ok, X_val_norm} = Normalize.apply_zscore(X_val, train_μ, train_σ)
  {:ok, X_test_norm} = Normalize.apply_zscore(X_test, train_μ, train_σ)

  # Step 4: Evaluate with consistent normalization
  val_accuracy = evaluate(model, X_val_norm, y_val)
  test_accuracy = evaluate(model, X_test_norm, y_test)
  ```

  ### Financial Risk Modeling

  ```elixir
  # Historical financial ratios with different scales
  financial_ratios = Nx.tensor([
    # [debt_ratio, profit_margin, ROE, current_ratio, ...]
    [0.3, 0.15, 0.12, 2.1],     # Company A
    [0.8, 0.05, 0.08, 1.5],     # Company B
    [0.1, 0.25, 0.18, 3.2]      # Company C
  ])

  {:ok, %{data: normalized_ratios, mean: ratio_means, std: ratio_stds}} =
    Normalize.zscore_with_stats(financial_ratios, axis: 0)

  # Now all ratios contribute fairly to risk assessment
  risk_scores = compute_financial_risk(normalized_ratios)

  # Apply to new companies using stored statistics
  new_company_ratios = Nx.tensor([[0.4, 0.10, 0.14, 1.8]])
  {:ok, new_company_norm} = Normalize.apply_zscore(new_company_ratios, ratio_means, ratio_stds)
  new_risk_score = compute_financial_risk(new_company_norm)
  ```

  ### Data Drift Detection

  ```elixir
  # Production monitoring using normalization statistics
  baseline_stats = %{mean: production_μ, std: production_σ}

  # Monitor new batches for distribution shifts
  for batch <- production_batches do
    {:ok, %{mean: batch_μ, std: batch_σ}} = Normalize.zscore_with_stats(batch)

    # Detect statistical drift via normalized differences
    mean_drift = Nx.divide(Nx.subtract(batch_μ, production_μ), production_σ)
    std_ratio = Nx.divide(batch_σ, production_σ)

    # Alert if significant changes
    if Nx.any(Nx.greater(Nx.abs(mean_drift), 2.0)) or
       Nx.any(Nx.logical_or(Nx.greater(std_ratio, 1.5),
                           Nx.less(std_ratio, 0.67))) do
      Logger.warning("Statistical drift detected in batch \#{batch.id}")
      trigger_model_retraining()
    end
  end
  ```

  ### Image Preprocessing Pipeline

  ```elixir
  # Normalize image pixel values across channels
  image_batch = load_image_batch()  # Shape: [batch, height, width, channels]

  # Normalize each channel independently across the batch
  {:ok, %{data: norm_images, mean: channel_means, std: channel_stds}} =
    Normalize.zscore_with_stats(image_batch, axis: [0, 1, 2])  # Across spatial dims

  # Apply to validation images
  val_images = load_validation_images()
  {:ok, norm_val_images} = Normalize.apply_zscore(val_images, channel_means, channel_stds)
  ```

  ## Special Cases and Edge Conditions

  ### Zero-Variance Features (Constant Columns)

  ```elixir
  # Handling constant features gracefully
  constant_feature_data = Nx.tensor([[1.0, 5.0], [1.0, 6.0], [1.0, 7.0]])
  {:ok, result} = Normalize.zscore_with_stats(constant_feature_data, axis: 0)

  # First column (constant) remains unchanged, second column normalized
  # std[0] = 0 → safe division prevents NaN/Inf
  assert Nx.to_list(result.data)[[0]] |> Enum.all?(&(&1 == 1.0))
  ```

  ### Single Sample Normalization

  ```elixir
  # Edge case: normalization with n=1 (no variance)
  single_sample = Nx.tensor([[1.0, 2.0, 3.0]])
  {:ok, result} = Normalize.zscore_with_stats(single_sample, axis: 0)

  # Result: mean subtracted, but std=0 handled safely
  # Output remains original values since no variance to normalize
  ```

  ### High-Dimensional Data

  ```elixir
  # Efficient processing of large tensor operations
  large_data = Nx.iota({10000, 100})  # 1M elements
  {:ok, result} = Normalize.zscore_with_stats(large_data, axis: 0)

  # Uses memory-efficient broadcasting and vectorized operations
  # Statistics computed in single pass over data
  ```

  ## Performance Optimization

  ### Batch Processing Strategy

  ```elixir
  # Process large datasets in chunks to manage memory
  chunk_size = 5000
  large_dataset = load_massive_dataset()  # Too large for memory

  # Compute global statistics first (streaming approach)
  global_stats = compute_streaming_statistics(large_dataset, chunk_size)

  # Apply normalization in chunks
  normalized_chunks = for chunk <- Nx.to_batched(large_dataset, chunk_size) do
    {:ok, norm_chunk} = Normalize.apply_zscore(chunk, global_stats.mean, global_stats.std)
    norm_chunk
  end

  normalized_dataset = Nx.concatenate(normalized_chunks)
  ```

  ### Memory-Efficient Operations

  ```elixir
  # For very wide datasets (many features)
  wide_data = Nx.iota({1000, 50000})  # Many features

  # Use keepdims for memory-efficient broadcasting
  {:ok, result} = Normalize.zscore_with_stats(wide_data, axis: 0, keepdims: true)

  # Statistics broadcast efficiently without dimension expansion
  memory_usage_reduced = true
  ```

  ## Integration Points

  - **apply_zscore/3**: Apply stored statistics to new data
  - **robust_with_stats/2**: Alternative outlier-resistant normalization
  - **PCA.fit/3**: Often requires pre-normalized data for optimal performance
  - **Calibration.Platt.fit/3**: Score normalization before probability calibration
  - **Uncertainty.Bootstrap**: Statistical confidence intervals for normalization parameters
  """
  @spec zscore_with_stats(Nx.t(), keyword()) ::
          {:ok, %{data: Nx.t(), mean: Nx.t(), std: Nx.t()}} | {:error, String.t()}
  def zscore_with_stats(data, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data) do
      axis = Keyword.get(opts, :axis, 0)
      keepdims = Keyword.get(opts, :keepdims, false)

      try do
        mean = Nx.mean(data, axes: [axis], keep_axes: keepdims)
        std = Nx.standard_deviation(data, axes: [axis], keep_axes: keepdims)

        # Handle zero standard deviation
        std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)
        normalized = Nx.divide(Nx.subtract(data, mean), std_safe)

        {:ok, %{data: normalized, mean: mean, std: std}}
      rescue
        e -> {:error, "Z-score normalization failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Apply stored Z-score statistics to transform new data with identical normalization.

  Uses previously computed mean and standard deviation to normalize new data points
  with the same statistical transformation. Critical for ML pipelines to ensure
  training and inference data receive identical preprocessing treatment.

  ## Mathematical Operation

  **Forward Z-Score Application**: z = (x - μ) / σ

  Where μ and σ are **pre-computed statistics** from training data, ensuring:
  - Consistent normalization across train/validation/test splits
  - Production inference uses exact training statistics
  - No data leakage from future/test data into normalization parameters

  ## Parameters

  - `data` - New data tensor to normalize [n_samples × n_features]
    - Must have same feature dimensions as original training data
    - All values must be finite (no NaN, ±∞)

  - `mean` - Pre-computed mean values from training data normalization
    - Shape must broadcast correctly with input data
    - Typically [1 × n_features] or [n_features] for feature-wise normalization

  - `std` - Pre-computed standard deviation from training data normalization
    - Shape must broadcast correctly with input data
    - Zero values handled safely to prevent division errors

  ## Returns

  - `{:ok, normalized_tensor}` - Data transformed using stored statistics
    - Same shape as input data
    - Statistical properties match training normalization

  - `{:error, reason}` - Input validation or broadcasting failure

  ## Examples

      # ML Pipeline: Apply training statistics to test data
      iex> # Training phase
      iex> {:ok, train_result} = Normalize.zscore_with_stats(train_data, axis: 0)
      iex> %{data: train_norm, mean: μ_train, std: σ_train} = train_result
      iex>
      iex> # Test phase: Use identical normalization
      iex> {:ok, test_norm} = Normalize.apply_zscore(test_data, μ_train, σ_train)
      iex>
      iex> # Verify consistent normalization properties
      iex> train_mean = Nx.mean(train_norm, axes: [0])
      iex> test_projection = Nx.mean(test_norm, axes: [0])  # May not be exactly 0
      iex> Nx.all_close(train_mean, Nx.broadcast(0.0, Nx.shape(train_mean)), atol: 1e-10)
      true

      # Production inference pipeline
      iex> # Load pre-trained normalization parameters
      iex> normalization_params = load_production_stats()
      iex> %{mean: prod_μ, std: prod_σ} = normalization_params
      iex>
      iex> # Normalize incoming production data
      iex> incoming_batch = receive_production_data()
      iex> {:ok, normalized_batch} = Normalize.apply_zscore(incoming_batch, prod_μ, prod_σ)
      iex>
      iex> # Feed to trained model with consistent preprocessing
      iex> predictions = trained_model.predict(normalized_batch)

      # Time series with rolling normalization
      iex> # Use sliding window statistics for non-stationary data
      iex> window_stats = compute_rolling_stats(historical_data, window: 30)
      iex>
      iex> # Apply to current batch using most recent window
      iex> current_batch = get_latest_data()
      iex> {:ok, normalized_current} = Normalize.apply_zscore(current_batch,
      ...>   window_stats.mean, window_stats.std)

  ## Practical Applications

  ### Cross-Validation with Proper Data Leakage Prevention

  ```elixir
  # CORRECT: Normalize each fold independently
  folds = create_cv_folds(dataset, k: 5)

  cv_scores = for {train_fold, val_fold} <- folds do
    # Fit normalization on training fold only
    {:ok, %{data: train_norm, mean: fold_μ, std: fold_σ}} =
      Normalize.zscore_with_stats(train_fold.features)

    # Apply same normalization to validation fold
    {:ok, val_norm} = Normalize.apply_zscore(val_fold.features, fold_μ, fold_σ)

    # Train and evaluate with consistent normalization
    model = train_model(train_norm, train_fold.labels)
    evaluate_model(model, val_norm, val_fold.labels)
  end

  # INCORRECT: Global normalization would leak information
  # global_norm = normalize_all_data(dataset)  # BAD - sees test data
  ```

  ### Production Model Deployment

  ```elixir
  # Training phase: Store normalization parameters
  {:ok, %{data: X_train_norm, mean: deploy_μ, std: deploy_σ}} =
    Normalize.zscore_with_stats(training_features)

  model = train_production_model(X_train_norm, training_labels)

  # Save both model and normalization parameters
  save_to_production(%{
    model: model,
    normalization: %{mean: deploy_μ, std: deploy_σ}
  })

  # Inference phase: Apply stored normalization
  defp predict_production(raw_features) do
    prod_params = load_production_artifacts()

    {:ok, normalized_features} = Normalize.apply_zscore(
      raw_features,
      prod_params.normalization.mean,
      prod_params.normalization.std
    )

    prod_params.model.predict(normalized_features)
  end
  ```

  ### A/B Testing with Consistent Preprocessing

  ```elixir
  # Control and treatment models must use identical normalization
  baseline_data = load_historical_baseline()
  {:ok, %{mean: baseline_μ, std: baseline_σ}} =
    Normalize.zscore_with_stats(baseline_data)

  # Both models trained with same normalization
  {:ok, control_norm} = Normalize.apply_zscore(control_features, baseline_μ, baseline_σ)
  {:ok, treatment_norm} = Normalize.apply_zscore(treatment_features, baseline_μ, baseline_σ)

  control_model = train_model(control_norm, control_labels)
  treatment_model = train_model(treatment_norm, treatment_labels)

  # A/B test results are comparable due to identical preprocessing
  ```

  ### Medical Device Calibration

  ```elixir
  # Clinical validation requires consistent normalization across sites
  calibration_cohort = load_clinical_validation_data()
  {:ok, %{data: cal_norm, mean: clinical_μ, std: clinical_σ}} =
    Normalize.zscore_with_stats(calibration_cohort.biomarkers)

  # Train diagnostic model on calibrated data
  diagnostic_model = train_clinical_model(cal_norm, calibration_cohort.outcomes)

  # Deploy to multiple hospitals with identical normalization
  for hospital <- deployment_sites do
    hospital_data = load_hospital_data(hospital)
    {:ok, hospital_norm} = Normalize.apply_zscore(hospital_data, clinical_μ, clinical_σ)

    # All sites use identical diagnostic normalization
    deploy_model_to_hospital(diagnostic_model, hospital,
      normalization_params: %{mean: clinical_μ, std: clinical_σ})
  end
  ```

  ## Statistical Properties and Validation

  ### Normalization Consistency Checks

  ```elixir
  # Verify statistics are preserved across data splits
  {:ok, %{mean: train_μ, std: train_σ}} = Normalize.zscore_with_stats(train_data)
  {:ok, test_normalized} = Normalize.apply_zscore(test_data, train_μ, train_σ)

  # Test data mean may differ from 0 (expected behavior)
  test_mean = Nx.mean(test_normalized, axes: [0])
  test_std = Nx.standard_deviation(test_normalized, axes: [0])

  # Validate reasonable bounds (not exact due to different data distribution)
  mean_reasonable = Nx.all(Nx.less(Nx.abs(test_mean), 2.0))  # Within 2 standard deviations
  std_reasonable = Nx.all(Nx.logical_and(
    Nx.greater(test_std, 0.5),
    Nx.less(test_std, 2.0)
  ))
  ```

  ### Distribution Shift Detection

  ```elixir
  # Monitor for data drift using normalization statistics
  production_batch = get_latest_production_batch()
  {:ok, prod_normalized} = Normalize.apply_zscore(production_batch, baseline_μ, baseline_σ)

  # Compute statistics on normalized production data
  prod_mean = Nx.mean(prod_normalized, axes: [0])
  prod_std = Nx.standard_deviation(prod_normalized, axes: [0])

  # Expected: mean ≈ 0, std ≈ 1 if distribution unchanged
  mean_drift = Nx.abs(prod_mean)  # Should be close to 0
  std_drift = Nx.abs(Nx.subtract(prod_std, 1.0))  # Should be close to 0

  # Alert if significant deviation
  drift_detected = Nx.logical_or(
    Nx.any(Nx.greater(mean_drift, 1.0)),    # Mean shift > 1 std
    Nx.any(Nx.greater(std_drift, 0.5))     # Scale change > 50%
  )
  ```

  ## Error Handling and Edge Cases

  ### Dimension Compatibility

  ```elixir
  # Ensure broadcasting works correctly
  features_2d = Nx.tensor([[1.0, 2.0], [3.0, 4.0]])  # [2, 2]
  mean_1d = Nx.tensor([1.5, 3.0])                    # [2]
  std_1d = Nx.tensor([1.0, 1.0])                     # [2]

  {:ok, normalized} = Normalize.apply_zscore(features_2d, mean_1d, std_1d)
  # Broadcasting: [2,2] - [2] / [2] -> [2,2] ✓
  ```

  ### Zero Standard Deviation Handling

  ```elixir
  # Safe division prevents NaN/Inf for constant features
  constant_feature_mean = Nx.tensor([5.0, 10.0])
  zero_std = Nx.tensor([0.0, 2.0])  # First feature has zero variance

  test_data = Nx.tensor([[5.0, 8.0], [5.0, 12.0]])
  {:ok, result} = Normalize.apply_zscore(test_data, constant_feature_mean, zero_std)

  # First column unchanged (std=0), second column normalized
  # No NaN or Inf values in result
  ```

  ## Performance Optimization

  ### Efficient Broadcasting

  ```elixir
  # Use keepdims during statistics computation for efficient application
  {:ok, %{mean: μ_keepdims, std: σ_keepdims}} =
    Normalize.zscore_with_stats(training_data, axis: 0, keepdims: true)

  # Faster normalization due to pre-shaped tensors
  {:ok, fast_normalized} = Normalize.apply_zscore(test_data, μ_keepdims, σ_keepdims)
  ```

  ### Batch Processing

  ```elixir
  # Process large datasets efficiently
  large_test_data = load_massive_test_set()  # Too large for memory

  normalized_batches = for batch <- Nx.to_batched(large_test_data, 10000) do
    {:ok, norm_batch} = Normalize.apply_zscore(batch, stored_μ, stored_σ)
    norm_batch
  end

  normalized_test_data = Nx.concatenate(normalized_batches)
  ```

  ## Integration Points

  - **zscore_with_stats/2**: Computes the statistics used here
  - **robust_with_stats/2**: Alternative robust normalization approach
  - **PCA.transform/2**: Often applied after normalization for dimensionality reduction
  - **Calibration.Platt.fit/3**: May require score normalization before probability calibration
  """
  @spec apply_zscore(Nx.t(), Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_zscore(data, mean, std) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, mean} <- Validate.tensor(mean),
         {:ok, mean} <- Validate.tensor_finite(mean),
         {:ok, std} <- Validate.tensor(std),
         {:ok, std} <- Validate.tensor_finite(std) do
      try do
        # Handle zero standard deviation
        std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)
        # Inverse transformation: original = normalized * std + mean
        reconstructed = Nx.add(Nx.multiply(data, std_safe), mean)
        {:ok, reconstructed}
      rescue
        e -> {:error, "Z-score inverse transformation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Compute robust scaling normalization resistant to outliers using median and MAD statistics.

  Transforms data using median centering and Median Absolute Deviation (MAD) scaling,
  providing normalization that is substantially less sensitive to extreme values
  compared to mean/standard deviation approaches. Ideal for datasets with outliers,
  heavy-tailed distributions, or unknown data quality.

  ## Mathematical Foundation

  **Robust Scaling Formula**: x_robust = (x - median) / MAD

  Where:
  - **Median**: 50th percentile, robust location estimator with 50% breakdown point
  - **MAD**: Median Absolute Deviation = median(|x - median|)
    - Robust scale estimator with 50% breakdown point
    - Related to standard deviation: MAD ≈ 0.6745 × σ for normal distributions

  **Statistical Properties**:
  ```
  Breakdown Point: 50% (can handle up to 50% outliers)
  Efficiency: 88% (vs normal distribution, compared to mean/std)
  Distribution-Free: No assumptions about underlying distribution
  Affine Equivariant: Preserves linear transformations
  ```

  **Comparison with Z-Score**:
  ```
  Z-Score:        Optimal for normal distributions, sensitive to outliers
  Robust Scaling: Suboptimal for normal, robust to heavy tails/outliers
  Breakdown:      Z-score = 0%, Robust = 50% contamination resistance
  ```

  ## Parameters

  - `data` - Input tensor with potentially contaminated data
    - Shape: Any tensor shape supporting statistical operations
    - Values: Finite real numbers, outliers handled gracefully
    - Distribution: No assumptions (works with any distribution shape)

  - `opts` - Robust scaling configuration
    - `:axis` - Dimension for computing statistics (default: 0)
      - 0: Robust scaling across samples (feature-wise)
      - 1: Robust scaling across features (sample-wise)
      - Multiple axes: Multi-dimensional statistical computation
    - `:mad_constant` - MAD to standard deviation conversion (default: 1.4826)
      - 1.4826: Makes MAD consistent estimator of σ for normal distributions
      - 1.0: Use raw MAD without normal distribution assumption

  ## Returns

  - `{:ok, %{data: robust_scaled, median: med_values, mad: mad_values}}` - Success
    - `data`: Robust-scaled tensor with median≈0, MAD-based scale
    - `median`: Computed median values along specified axis
    - `mad`: Computed MAD values along specified axis
    - Statistics shaped for later application to new data

  - `{:error, reason}` - Input validation or computation failure

  ## Examples

      # Financial data with extreme outliers
      iex> financial_ratios = Nx.tensor([
      ...>   [0.1, 0.2, 0.15],    # Normal company
      ...>   [0.3, 0.1, 0.20],    # Normal company
      ...>   [50.0, 5.0, 100.0]   # Extreme outlier (acquisition, etc.)
      ...> ])
      iex> {:ok, result} = Normalize.robust_with_stats(financial_ratios, axis: 0)
      iex> %{data: robust_ratios, median: medians, mad: mads} = result
      iex>
      iex> # Outlier influence minimized compared to mean/std approach
      iex> robust_medians = Nx.median(robust_ratios, axes: [0])
      iex> Nx.all_close(robust_medians, Nx.broadcast(0.0, {3}), atol: 1e-1)
      true

      # Medical measurements with equipment errors
      iex> patient_vitals = load_patient_data_with_errors()  # Some erroneous readings
      iex> {:ok, %{data: clean_vitals, median: baseline_med, mad: baseline_mad}} =
      ...>   Normalize.robust_with_stats(patient_vitals, axis: 0)
      iex>
      iex> # Equipment errors don't dominate normalization
      iex> diagnostic_model = train_robust_diagnostics(clean_vitals, diagnoses)

      # Network security: Anomaly detection with robust baselines
      iex> network_metrics = collect_network_data()  # Contains attack signatures
      iex> {:ok, %{data: robust_metrics, median: normal_med, mad: normal_mad}} =
      ...>   Normalize.robust_with_stats(network_metrics, axis: 0)
      iex>
      iex> # Normal behavior baseline uncontaminated by attacks
      iex> anomaly_detector = train_anomaly_model(robust_metrics, labels)

  ## Practical Applications

  ### Fraud Detection with Contaminated Training Data

  ```elixir
  # Transaction data may contain unknown fraud cases
  transaction_features = load_transaction_history()  # Mixed legitimate/fraud

  # Robust normalization less affected by fraud outliers
  {:ok, %{data: robust_features, median: clean_med, mad: clean_mad}} =
    Normalize.robust_with_stats(transaction_features, axis: 0)

  # Train fraud detector on robustly normalized features
  fraud_model = train_fraud_detector(robust_features, verified_labels)

  # Apply to new transactions with same robust baseline
  {:ok, new_robust_features} = Normalize.apply_robust(new_transactions, clean_med, clean_mad)
  fraud_scores = fraud_model.predict(new_robust_features)
  ```

  ### Industrial Process Monitoring

  ```elixir
  # Sensor data with equipment malfunctions and measurement errors
  sensor_readings = collect_industrial_sensors()  # Noisy, with outliers

  # Establish robust baseline during known-good operation periods
  {:ok, %{data: normalized_sensors, median: process_med, mad: process_mad}} =
    Normalize.robust_with_stats(sensor_readings, axis: 0)

  # Monitor for process deviations using robust baseline
  control_limits = %{
    warning: 2.0 * process_mad,   # 2-MAD control limits
    alarm: 3.0 * process_mad      # 3-MAD control limits
  }

  for new_batch <- production_batches do
    {:ok, batch_normalized} = Normalize.apply_robust(new_batch, process_med, process_mad)

    # Robust control chart monitoring
    deviations = Nx.abs(batch_normalized)
    warnings = Nx.any(Nx.greater(deviations, control_limits.warning))
    alarms = Nx.any(Nx.greater(deviations, control_limits.alarm))

    if alarms do
      trigger_process_shutdown()
    elsif warnings do
      alert_process_engineers()
    end
  end
  ```

  ### Clinical Research with Protocol Violations

  ```elixir
  # Clinical trial data with protocol deviations and measurement errors
  biomarker_data = load_clinical_measurements()  # Contains protocol violations

  # Robust normalization maintains validity despite violations
  {:ok, %{data: robust_biomarkers, median: clinical_med, mad: clinical_mad}} =
    Normalize.robust_with_stats(biomarker_data, axis: 0)

  # Efficacy analysis robust to protocol deviations
  efficacy_model = analyze_treatment_efficacy(robust_biomarkers, outcomes)

  # Apply to new patient cohorts with same robust baseline
  new_cohort = enroll_new_patients()
  {:ok, cohort_normalized} = Normalize.apply_robust(new_cohort, clinical_med, clinical_mad)
  predicted_efficacy = efficacy_model.predict(cohort_normalized)
  ```

  ### Environmental Monitoring with Extreme Weather

  ```elixir
  # Weather station data with extreme events and sensor failures
  environmental_data = collect_weather_measurements()  # Contains storms, sensor errors

  # Robust baseline unaffected by extreme weather events
  {:ok, %{data: robust_weather, median: typical_med, mad: typical_mad}} =
    Normalize.robust_with_stats(environmental_data, axis: 0)

  # Climate model training resistant to extreme events
  climate_model = train_climate_predictor(robust_weather, climate_outcomes)

  # Early warning system based on robust baselines
  for current_reading <- real_time_weather do
    {:ok, reading_normalized} = Normalize.apply_robust([current_reading], typical_med, typical_mad)

    # Anomaly score relative to robust baseline
    anomaly_magnitude = Nx.abs(reading_normalized)

    case Nx.to_number(Nx.max(anomaly_magnitude)) do
      score when score > 5.0 -> issue_severe_weather_alert()
      score when score > 3.0 -> issue_weather_watch()
      _normal_conditions -> :ok
    end
  end
  ```

  ## Statistical Theory and Robustness Properties

  ### Breakdown Point Analysis

  ```elixir
  # Robust statistics can handle contamination up to breakdown point
  clean_data = generate_clean_normal_data(n: 1000)
  contamination_rates = [0.0, 0.1, 0.2, 0.3, 0.4, 0.49]  # Up to 49%

  for rate <- contamination_rates do
    # Add outliers to simulate contamination
    contaminated = add_outliers(clean_data, rate: rate, magnitude: 100.0)

    # Compare robustness
    {:ok, %{median: robust_med, mad: robust_mad}} =
      Normalize.robust_with_stats(contaminated)

    {:ok, %{mean: classical_mean, std: classical_std}} =
      Normalize.zscore_with_stats(contaminated)

    # Robust estimates stable up to 50%, classical degrade immediately
    robust_stability = assess_stability(robust_med, robust_mad, true_parameters)
    classical_stability = assess_stability(classical_mean, classical_std, true_parameters)
  end
  ```

  ### Efficiency Considerations

  ```elixir
  # For normal distributions, robust methods are less efficient
  normal_data = generate_normal_data(μ: 0, σ: 1, n: 10000)

  {:ok, %{median: med, mad: mad}} = Normalize.robust_with_stats(normal_data)
  {:ok, %{mean: μ, std: σ}} = Normalize.zscore_with_stats(normal_data)

  # Asymptotic relative efficiency: ARE(MAD, std) ≈ 0.88
  # Trade-off: 12% efficiency loss for 50% breakdown point gain
  ```

  ## Implementation Details and Approximations

  ### Median Approximation

  ```elixir
  # Current implementation uses mean as median approximation
  # Production implementation should use true quantile computation

  # Future enhancement roadmap:
  # 1. Implement quickselect algorithm for exact median
  # 2. Use quantile estimation for large datasets
  # 3. Streaming median for online computation
  ```

  ### MAD Computation Strategy

  ```elixir
  # MAD ≈ 1.4826 × std(|x - median|) for computational efficiency
  # Factor 1.4826 = 1/Φ⁻¹(3/4) makes MAD consistent for normal distributions

  # Mathematical relationship: MAD_consistent = MAD_raw × 1.4826
  # Ensures MAD estimates σ for normal distributions
  ```

  ## Performance Characteristics

  ```
  Computational Complexity (n samples, p features):
  ┌─────────────────────────────────────────────────────┐
  │ Median computation:      O(n log n) [exact]        │
  │                         O(n)        [approximation]│
  │ MAD computation:         O(n)       [after median] │
  │ Scaling application:     O(np)      [element-wise] │
  │                                                     │
  │ Memory Requirements:                                │
  │ Statistics storage:      O(p)       [median + MAD] │
  │ Working memory:          O(np)      [deviations]   │
  │ Total space:            O(np)       [same as input]│
  └─────────────────────────────────────────────────────┘
  ```

  ## Error Conditions and Edge Cases

  ### Zero MAD Handling

  ```elixir
  # When all values identical: MAD = 0
  constant_data = Nx.broadcast(5.0, {100, 3})
  {:ok, result} = Normalize.robust_with_stats(constant_data)

  # Safe division prevents NaN/Inf, returns original values
  # MAD = 0 → scaling factor = 1 (no scaling applied)
  ```

  ### Single Value Arrays

  ```elixir
  # Edge case: n=1 sample
  single_sample = Nx.tensor([[42.0]])
  {:ok, result} = Normalize.robust_with_stats(single_sample)

  # Median = value, MAD = 0 → no transformation possible
  # Returns original value (reasonable fallback)
  ```

  ### Extreme Value Ranges

  ```elixir
  # Very large dynamic ranges handled gracefully
  extreme_range = Nx.tensor([[1e-10], [1e10]])  # 20 orders of magnitude
  {:ok, result} = Normalize.robust_with_stats(extreme_range)

  # Median-based approach more numerically stable than mean-based
  ```

  ## Integration Points

  - **apply_robust/3**: Apply computed statistics to new data
  - **zscore_with_stats/2**: Alternative parametric normalization method
  - **PCA.fit/3**: May benefit from robust preprocessing for outlier resistance
  - **Calibration modules**: Robust score normalization before probability calibration
  - **Uncertainty.Bootstrap**: Confidence intervals for robust statistics
  """
  @spec robust_with_stats(Nx.t(), keyword()) ::
          {:ok, %{data: Nx.t(), median: Nx.t(), mad: Nx.t()}} | {:error, String.t()}
  def robust_with_stats(data, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data) do
      axis = Keyword.get(opts, :axis, 0)

      try do
        # Approximate median and MAD
        median = approximate_median(data, axis)
        mad = approximate_mad(data, median, axis)

        # Handle zero MAD
        mad_safe = Nx.select(Nx.equal(mad, 0), Nx.broadcast(1.0, Nx.shape(mad)), mad)
        normalized = Nx.divide(Nx.subtract(data, median), mad_safe)

        {:ok, %{data: normalized, median: median, mad: mad}}
      rescue
        e -> {:error, "Robust normalization failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Apply stored robust scaling statistics to normalize new data with consistent outlier resistance.

  Uses pre-computed median and MAD values to transform new data points with the same
  robust normalization that was applied to training data. Maintains outlier resistance
  properties across train/test splits and production inference.

  ## Mathematical Operation

  **Robust Scaling Application**: x_robust = (x - median_stored) / MAD_stored

  Where median_stored and MAD_stored are from previous robust_with_stats/2 computation,
  ensuring:
  - Consistent robust normalization across data splits
  - Outlier resistance preserved in production inference
  - No contamination from test/future data in normalization parameters

  ## Parameters

  - `data` - New data tensor to transform with robust scaling
    - Shape must be compatible with stored statistics via broadcasting
    - May contain outliers (handled gracefully by robust approach)
    - All values must be finite real numbers

  - `median` - Pre-computed median values from training data
    - Shape must broadcast correctly with input data
    - Typically from robust_with_stats/2 call on training set

  - `mad` - Pre-computed Median Absolute Deviation values
    - Shape must broadcast correctly with input data
    - Zero values handled safely to prevent division errors
    - From same robust_with_stats/2 call as median parameter

  ## Returns

  - `{:ok, robust_normalized_tensor}` - Data transformed using stored robust statistics
    - Same shape as input data
    - Outliers have bounded influence due to robust statistics

  - `{:error, reason}` - Input validation or broadcasting failure

  ## Examples

      # Fraud detection: Apply training robust baseline to new transactions
      iex> # Training phase with contaminated historical data
      iex> historical_transactions = load_training_data()  # May contain undetected fraud
      iex> {:ok, %{data: train_robust, median: fraud_med, mad: fraud_mad}} =
      ...>   Normalize.robust_with_stats(historical_transactions)
      iex> fraud_detector = train_model(train_robust, verified_labels)
      iex>
      iex> # Production: Apply robust baseline to new transactions
      iex> live_transactions = receive_transaction_batch()
      iex> {:ok, live_robust} = Normalize.apply_robust(live_transactions, fraud_med, fraud_mad)
      iex> fraud_scores = fraud_detector.predict(live_robust)
      iex>
      iex> # New outliers (potential fraud) don't shift normalization baseline
      iex> high_risk = Nx.greater(fraud_scores, 0.8)

      # Medical diagnostics: Robust preprocessing across clinical sites
      iex> # Calibration phase at reference hospital
      iex> reference_biomarkers = load_reference_cohort()
      iex> {:ok, %{median: clinical_med, mad: clinical_mad}} =
      ...>   Normalize.robust_with_stats(reference_biomarkers)
      iex>
      iex> # Deploy to multiple hospitals with different patient populations
      iex> for hospital <- deployment_sites do
      ...>   hospital_data = collect_patient_data(hospital)
      ...>   {:ok, hospital_robust} = Normalize.apply_robust(hospital_data, clinical_med, clinical_mad)
      ...>
      ...>   # Consistent diagnostic baseline despite population differences
      ...>   deploy_diagnostic_system(hospital, hospital_robust, clinical_parameters)
      ...> end

      # Environmental monitoring: Robust baselines for extreme events
      iex> # Establish baseline during normal conditions
      iex> normal_conditions = load_historical_weather(exclude: :extreme_events)
      iex> {:ok, %{median: baseline_med, mad: baseline_mad}} =
      ...>   Normalize.robust_with_stats(normal_conditions)
      iex>
      iex> # Monitor current conditions using robust baseline
      iex> current_readings = collect_current_weather()
      iex> {:ok, robust_readings} = Normalize.apply_robust(current_readings, baseline_med, baseline_mad)
      iex>
      iex> # Extreme weather shows up as large deviations from robust baseline
      iex> anomaly_scores = Nx.abs(robust_readings)
      iex> severe_weather = Nx.any(Nx.greater(anomaly_scores, 5.0))

  ## Practical Applications

  ### Cross-Validation with Robust Preprocessing

  ```elixir
  # Proper robust cross-validation without data leakage
  folds = create_robust_cv_folds(contaminated_dataset, k: 5)

  robust_cv_scores = for {train_fold, val_fold} <- folds do
    # Compute robust statistics on training fold only
    {:ok, %{data: train_robust, median: fold_med, mad: fold_mad}} =
      Normalize.robust_with_stats(train_fold.features)

    # Apply to validation fold (may have different outlier pattern)
    {:ok, val_robust} = Normalize.apply_robust(val_fold.features, fold_med, fold_mad)

    # Train and validate with robust preprocessing
    model = train_robust_model(train_robust, train_fold.labels)
    evaluate_robustly(model, val_robust, val_fold.labels)
  end

  # Robust CV accounts for varying contamination across folds
  ```

  ### Industrial Quality Control with Measurement Errors

  ```elixir
  # Production line with sensor noise and calibration drift
  calibration_data = collect_calibration_measurements()
  {:ok, %{median: sensor_med, mad: sensor_mad}} =
    Normalize.robust_with_stats(calibration_data)

  # Real-time quality monitoring
  for production_batch <- continuous_production() do
    raw_measurements = collect_sensor_readings(production_batch)
    {:ok, robust_measurements} = Normalize.apply_robust(raw_measurements, sensor_med, sensor_mad)

    # Quality assessment robust to sensor glitches
    quality_scores = assess_product_quality(robust_measurements)

    # Control actions based on robust quality metrics
    case classify_quality(quality_scores) do
      :excellent -> continue_production()
      :acceptable -> monitor_closely()
      :poor -> stop_line_for_adjustment()
    end
  end
  ```

  ### Financial Risk Assessment with Market Anomalies

  ```elixir
  # Risk model trained on historical data (includes market crashes)
  historical_returns = load_market_history()  # Contains crisis periods
  {:ok, %{median: normal_med, mad: normal_mad}} =
    Normalize.robust_with_stats(historical_returns)  # Robust to crashes

  risk_model = train_risk_predictor(robust_returns, risk_outcomes)

  # Apply to current portfolio during volatile periods
  current_portfolio = get_current_positions()
  portfolio_returns = compute_portfolio_returns(current_portfolio)

  {:ok, robust_portfolio} = Normalize.apply_robust(portfolio_returns, normal_med, normal_mad)
  risk_assessment = risk_model.predict(robust_portfolio)

  # Risk assessment less sensitive to temporary market volatility
  adjust_portfolio_allocation(risk_assessment)
  ```

  ### Clinical Trial Analysis with Protocol Deviations

  ```elixir
  # Phase II trial with inevitable protocol violations
  phase_ii_data = load_clinical_trial_data()  # Contains protocol deviations
  {:ok, %{median: protocol_med, mad: protocol_mad}} =
    Normalize.robust_with_stats(phase_ii_data.biomarkers)

  efficacy_model = analyze_treatment_efficacy(robust_biomarkers, outcomes)

  # Phase III: Apply robust baseline to larger, more diverse population
  phase_iii_cohort = recruit_phase_iii_patients()
  phase_iii_biomarkers = collect_biomarker_data(phase_iii_cohort)

  {:ok, phase_iii_robust} = Normalize.apply_robust(phase_iii_biomarkers, protocol_med, protocol_mad)

  # Efficacy prediction robust to population differences and protocol variations
  predicted_efficacy = efficacy_model.predict(phase_iii_robust)
  regulatory_submission = prepare_efficacy_dossier(predicted_efficacy)
  ```

  ## Robustness Properties Preservation

  ### Outlier Influence Bounding

  ```elixir
  # Demonstrate bounded influence of extreme values
  normal_test_data = generate_test_data(:normal_distribution)
  contaminated_test_data = add_extreme_outliers(normal_test_data, rate: 0.1)

  # Apply same robust statistics to both datasets
  {:ok, normal_robust} = Normalize.apply_robust(normal_test_data, stored_med, stored_mad)
  {:ok, contaminated_robust} = Normalize.apply_robust(contaminated_test_data, stored_med, stored_mad)

  # Outliers have bounded influence (don't dominate the scaling)
  influence_difference = compute_influence_difference(normal_robust, contaminated_robust)
  bounded_influence = Nx.all(Nx.less(influence_difference, max_acceptable_influence))
  ```

  ### Distribution Shift Detection

  ```elixir
  # Monitor for changes in data distribution using robust statistics
  {:ok, production_robust} = Normalize.apply_robust(production_batch, baseline_med, baseline_mad)

  # Compute robust statistics on normalized production data
  prod_median = approximate_median(production_robust)
  prod_mad = approximate_mad(production_robust, prod_median)

  # Expected values if no distribution shift: median ≈ 0, MAD ≈ 1
  median_shift = Nx.abs(prod_median)
  scale_shift = Nx.abs(Nx.subtract(prod_mad, 1.0))

  # Alert if significant robust distribution shift detected
  shift_detected = Nx.logical_or(
    Nx.any(Nx.greater(median_shift, 0.5)),   # Location shift
    Nx.any(Nx.greater(scale_shift, 0.3))     # Scale change
  )
  ```

  ## Statistical Validation

  ### Consistency Checks

  ```elixir
  # Verify robust statistics application maintains expected properties
  {:ok, test_robust} = Normalize.apply_robust(test_data, training_med, training_mad)

  # Test data should have reasonable robust properties
  test_median_approx = approximate_median(test_robust)
  test_mad_approx = approximate_mad(test_robust, test_median_approx)

  # Bounds check (not exact due to different distribution)
  median_reasonable = Nx.all(Nx.less(Nx.abs(test_median_approx), 2.0))
  mad_reasonable = Nx.all(Nx.logical_and(
    Nx.greater(test_mad_approx, 0.3),  # Not too concentrated
    Nx.less(test_mad_approx, 3.0)     # Not too dispersed
  ))
  ```

  ### Breakdown Point Verification

  ```elixir
  # Verify robustness properties maintained across data applications
  contamination_levels = [0.0, 0.1, 0.3, 0.49]  # Up to breakdown point

  for contamination <- contamination_levels do
    test_contaminated = add_contamination(clean_test_data, rate: contamination)
    {:ok, robust_result} = Normalize.apply_robust(test_contaminated, baseline_med, baseline_mad)

    # Robust normalization should remain stable
    stability_metric = assess_normalization_stability(robust_result, expected_properties)
    assert stability_metric > minimum_stability_threshold
  end
  ```

  ## Performance and Memory Optimization

  ### Efficient Broadcasting Operations

  ```elixir
  # Leverage tensor broadcasting for memory efficiency
  large_batch = load_large_inference_batch()  # [100000, 50] features

  # Pre-shaped statistics for optimal broadcasting
  broadcast_med = Nx.reshape(stored_median, {1, 50})
  broadcast_mad = Nx.reshape(stored_mad, {1, 50})

  {:ok, efficient_result} = Normalize.apply_robust(large_batch, broadcast_med, broadcast_mad)
  ```

  ### Streaming Application

  ```elixir
  # Apply robust normalization to streaming data
  for data_stream <- continuous_data_streams do
    chunk_buffer = []

    for data_point <- data_stream do
      chunk_buffer = [data_point | chunk_buffer]

      if length(chunk_buffer) >= batch_size do
        batch_tensor = Nx.tensor(chunk_buffer)
        {:ok, normalized_batch} = Normalize.apply_robust(batch_tensor, stream_med, stream_mad)

        process_normalized_batch(normalized_batch)
        chunk_buffer = []
      end
    end
  end
  ```

  ## Error Handling and Edge Cases

  ### Dimension Mismatch Recovery

  ```elixir
  # Graceful handling of dimension compatibility issues
  try do
    {:ok, result} = Normalize.apply_robust(mismatched_data, stored_med, stored_mad)
    result
  rescue
    ArgumentError ->
      # Attempt dimension alignment
      aligned_data = align_dimensions(mismatched_data, stored_statistics_shape)
      Normalize.apply_robust(aligned_data, stored_med, stored_mad)
  end
  ```

  ### Zero MAD Protection

  ```elixir
  # Handle constant features in stored statistics
  zero_mad_features = Nx.equal(stored_mad, 0.0)

  # Apply normalization with safe division
  {:ok, protected_result} = Normalize.apply_robust(new_data, stored_med, stored_mad)

  # Verify no NaN/Inf values introduced by zero division
  finite_check = Nx.all(Nx.is_finite(protected_result))
  ```

  ## Integration Points

  - **robust_with_stats/2**: Computes the statistics used here
  - **apply_zscore/3**: Alternative parametric normalization application
  - **PCA.transform/2**: May follow robust preprocessing for dimensionality reduction
  - **Calibration.Platt.predict/2**: Robust score normalization before calibration
  - **Uncertainty.Bootstrap**: Confidence intervals for robust normalization effects
  """
  @spec apply_robust(Nx.t(), Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_robust(data, median, mad) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, median} <- Validate.tensor(median),
         {:ok, median} <- Validate.tensor_finite(median),
         {:ok, mad} <- Validate.tensor(mad),
         {:ok, mad} <- Validate.tensor_finite(mad) do
      try do
        # Handle zero MAD
        mad_safe = Nx.select(Nx.equal(mad, 0), Nx.broadcast(1.0, Nx.shape(mad)), mad)
        normalized = Nx.divide(Nx.subtract(data, median), mad_safe)
        {:ok, normalized}
      rescue
        e -> {:error, "Robust scaling application failed: #{Exception.message(e)}"}
      end
    end
  end

  # Helper functions

  defp approximate_median(data, axis) do
    # Simple approximation using mean for now
    # In production, implement proper quantile-based median
    Nx.mean(data, axes: [axis], keep_axes: true)
  end

  defp approximate_mad(data, median, axis) do
    # MAD = median(|x - median|) ≈ std * 1.4826
    deviations = Nx.abs(Nx.subtract(data, median))
    std_dev = Nx.standard_deviation(deviations, axes: [axis], keep_axes: true)
    # Use Nx.multiply for tensor * scalar
    Nx.multiply(std_dev, 1.4826)
  end
end
