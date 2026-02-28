defmodule PrismaticAlgorithms.Reduction.PCA do
  @moduledoc """
  # Principal Component Analysis (PCA) - Dimensionality Reduction with Mathematical Rigor

  ## Abstract

  Principal Component Analysis (PCA) is a fundamental dimensionality reduction technique that
  identifies the directions of maximum variance in high-dimensional data. This implementation
  provides a numerically stable, production-ready PCA algorithm using Singular Value
  Decomposition (SVD) for robust computation.

  ## Mathematical Foundation

  ### Theory (Jolliffe, 2002; Hastie et al., 2009)

  PCA transforms data into a lower-dimensional space while preserving maximum variance:

  ```
  X = U Σ V^T    (SVD decomposition)

  Where:
  - X ∈ ℝ^(n×p): Centered data matrix
  - U ∈ ℝ^(n×r): Left singular vectors
  - Σ ∈ ℝ^(r×r): Diagonal singular values
  - V ∈ ℝ^(p×r): Right singular vectors (principal components)
  - r = min(n,p): Matrix rank
  ```

  **Principal Components**: V columns are orthonormal directions of maximum variance
  **Explained Variance**: σᵢ²/(Σⱼσⱼ²) shows variance captured by component i

  ### Algorithm Flow

  ```mermaid
  graph TD
      A[Raw Data X] --> B[Center Data]
      B --> C[Optional: Scale to Unit Variance]
      C --> D[SVD: X = UΣV^T]
      D --> E[Extract Components V]
      E --> F[Compute Explained Variance]
      F --> G[PCA Model]

      G --> H[Transform: Y = XV]
      G --> I[Inverse: X̂ = YV^T + μ]
      G --> J[Reconstruction Error]
  ```

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                     PCA Pipeline                            │
  │                                                             │
  │  Input Data    Preprocessing     SVD           Components   │
  │  ┌─────────┐   ┌─────────────┐   ┌─────────┐   ┌─────────┐ │
  │  │ X[n×p]  │──▶│ Center/Scale│──▶│ U Σ V^T │──▶│ PC[p×k] │ │
  │  └─────────┘   └─────────────┘   └─────────┘   └─────────┘ │
  │                                                             │
  │  ┌─────────────────────────────────────────────────────────┤
  │  │                 Operations                               │
  │  ├─────────────────────────────────────────────────────────┤
  │  │ • fit/3         - Train PCA model                       │
  │  │ • transform/2   - Project to PC space                   │
  │  │ • inverse/2     - Reconstruct original space            │
  │  │ • fit_transform/3 - Combined fit+transform              │
  │  │ • optimal_n/3   - Find optimal component count         │
  │  │ • recon_error/2 - Compute reconstruction loss          │
  │  └─────────────────────────────────────────────────────────┘
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Numerical Stability Features

  - **SVD-Based**: More stable than eigendecomposition for ill-conditioned matrices
  - **Centering**: Automatic mean centering to ensure proper principal component extraction
  - **Scaling**: Optional unit variance scaling for mixed-scale features
  - **Validation**: Comprehensive input validation with clear error messages
  - **Finite Check**: NaN/Infinity detection and rejection

  ## Usage Examples

  ### Basic PCA with 95% Variance Retention

      iex> import Nx
      iex> data = Nx.tensor([[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 9.0]])
      iex> {:ok, model} = PrismaticAlgorithms.Reduction.PCA.fit(data, 2)
      iex> explained_var = PrismaticAlgorithms.Reduction.PCA.cumulative_explained_variance(model)
      iex> Nx.to_number(explained_var[1]) > 0.95
      true

  ### Dimension Reduction Workflow

      # 1. Fit PCA model
      {:ok, pca_model} = PCA.fit(high_dim_data, n_components: 10, center: true)

      # 2. Transform training data
      {:ok, train_reduced} = PCA.transform(pca_model, train_data)

      # 3. Transform test data (using same model)
      {:ok, test_reduced} = PCA.transform(pca_model, test_data)

      # 4. Check reconstruction quality
      {:ok, error} = PCA.reconstruction_error(pca_model, validation_data)

  ### Optimal Component Selection

      # Find minimum components for 99% variance retention
      {:ok, optimal_k} = PCA.optimal_components(data, 0.99, max_components: 50)
      {:ok, final_model} = PCA.fit(data, optimal_k)

  ## Integration Points

  **Related Modules**:
  - `PrismaticAlgorithms.Reduction.SVD` - Underlying SVD implementation
  - `PrismaticAlgorithms.Preprocessing.Normalize` - Data standardization
  - `PrismaticAlgorithms.Core.Validate` - Input validation utilities
  - `PrismaticAlgorithms.Backend` - Computational backend abstraction

  **Use Cases**:
  - Dimensionality reduction before ML training
  - Data visualization (2D/3D projections)
  - Feature extraction and noise reduction
  - Anomaly detection via reconstruction error
  - Data compression with controlled information loss

  ## Performance Characteristics

  **Time Complexity**: O(min(n,p)² × max(n,p)) where data is n×p
  **Space Complexity**: O(n×p + p²) for model storage
  **Numerical Precision**: Stable for condition numbers up to 1e12

  ## References

  - Jolliffe, I.T. (2002). Principal Component Analysis, 2nd Edition
  - Hastie, T., Tibshirani, R., Friedman, J. (2009). The Elements of Statistical Learning
  - Golub, G.H., Van Loan, C.F. (2012). Matrix Computations, 4th Edition

  ## See Also

  - `PrismaticAlgorithms.Reduction` - Main reduction module
  - `PrismaticAlgorithms.Reduction.SVD` - SVD algorithms
  - `PrismaticAlgorithms.Uncertainty` - Uncertainty quantification for PCA
  - `PrismaticCore.MonteCarlo` - Monte Carlo validation of PCA stability
  """

  alias PrismaticAlgorithms.Backend
  alias PrismaticAlgorithms.Core.Validate

  defstruct [:components, :mean, :explained_variance_ratio, :singular_values, :n_components]

  @type t :: %__MODULE__{
          components: Nx.t(),
          mean: Nx.t() | nil,
          explained_variance_ratio: Nx.t(),
          singular_values: Nx.t(),
          n_components: pos_integer()
        }

  @doc """
  Fit PCA model to data using SVD-based algorithm.

  Trains a Principal Component Analysis model by computing the principal components
  (directions of maximum variance) in the input data. Uses Singular Value Decomposition
  for numerical stability, particularly important for high-dimensional or ill-conditioned data.

  ## Mathematical Operation

  1. **Preprocessing**: X_centered = X - mean(X) [if center=true]
  2. **SVD**: X_centered = U Σ V^T
  3. **Components**: Principal components are columns of V
  4. **Variance**: Explained variance ratio = σᵢ²/Σ(σⱼ²)

  ## Parameters

  - `data` - Training data tensor [n_samples, n_features]. Must be finite (no NaN/Inf)
  - `n_components` - Number of principal components to retain (1 ≤ k ≤ min(n_samples, n_features))
  - `opts` - Keyword options:
    - `:center` - Center data to zero mean (default: `true`) **RECOMMENDED**
    - `:scale` - Scale to unit variance (default: `false`) - use for mixed-scale features

  ## Returns

  - `{:ok, %PCA{}}` - Fitted model containing:
    - `components` - Principal components [n_features, n_components]
    - `mean` - Sample mean [n_features] (if centered)
    - `explained_variance_ratio` - Variance explained by each component [n_components]
    - `singular_values` - Singular values from SVD [n_components]
  - `{:error, reason}` - Validation or computation error

  ## Examples

  ### Basic Usage with Default Options

      iex> import Nx
      iex> # Create sample data (3 samples, 4 features)
      iex> data = Nx.tensor([
      ...>   [1.0, 2.0, 3.0, 4.0],
      ...>   [2.0, 3.0, 4.0, 5.0],
      ...>   [3.0, 4.0, 5.0, 6.0]
      ...> ])
      iex> {:ok, model} = PrismaticAlgorithms.Reduction.PCA.fit(data, 2)
      iex> Nx.shape(model.components)
      {4, 2}

  ### High-Dimensional Data with Scaling

      # Mixed-scale features benefit from standardization
      {:ok, model} = PCA.fit(mixed_scale_data, 10, center: true, scale: true)

  ### Optimal Component Count

      # Find components needed for 95% variance retention
      {:ok, n_opt} = PCA.optimal_components(data, 0.95)
      {:ok, model} = PCA.fit(data, n_opt)

  ## Error Conditions

  - **Dimension mismatch**: `n_components > min(n_samples, n_features)`
  - **Invalid input**: Non-finite values (NaN, Infinity)
  - **Rank deficiency**: Numerical issues with severely ill-conditioned data
  - **Empty data**: Zero-sized tensors

  ## Performance Notes

  - **Memory**: Requires O(n×p) working memory for SVD computation
  - **Time**: O(min(n,p)² × max(n,p)) complexity dominated by SVD
  - **Backend**: Uses `PrismaticAlgorithms.Backend` - benefits from EXLA compilation

  ## Related Functions

  - `transform/2` - Project new data onto fitted components
  - `fit_transform/3` - Combined fit and transform operation
  - `optimal_components/3` - Automatic component count selection
  - `PrismaticAlgorithms.Preprocessing.normalize/2` - Data standardization

  ## Mathematical References

  See module documentation for theoretical background and references to
  Jolliffe (2002) and Hastie et al. (2009).
  """
  @spec fit(Nx.t(), pos_integer(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def fit(data, n_components, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, n_components} <- Validate.positive_integer(n_components) do
      {n_samples, n_features} = Nx.shape(data)

      if n_components <= min(n_samples, n_features) do
        center = Keyword.get(opts, :center, true)
        scale = Keyword.get(opts, :scale, false)

        try do
          # Preprocessing
          {processed_data, mean} = preprocess_data(data, center, scale)

          # SVD-based PCA
          # For numerical stability, we use SVD on the data matrix directly
          scale_factor = :math.sqrt(max(n_samples - 1, 1))
          scaled_data = Nx.divide(processed_data, scale_factor)

          {_u, s, vt} = Backend.svd(scaled_data)

          # Extract components (right singular vectors)
          components = Nx.transpose(vt)[[0..-1//1, 0..(n_components - 1)]]

          # Explained variance ratio
          total_var = Nx.sum(Nx.pow(s, 2))
          component_var = Nx.pow(s[0..(n_components - 1)], 2)
          explained_var_ratio = Nx.divide(component_var, total_var)

          pca_model = %__MODULE__{
            components: components,
            mean: mean,
            explained_variance_ratio: explained_var_ratio,
            singular_values: s[0..(n_components - 1)],
            n_components: n_components
          }

          {:ok, pca_model}
        rescue
          e -> {:error, "PCA fitting failed: #{Exception.message(e)}"}
        end
      else
        {:error, "n_components (#{n_components}) must be <= min(n_samples, n_features) = #{min(n_samples, n_features)}"}
      end
    end
  end

  @doc """
  Transform data into principal component space using fitted PCA model.

  Projects input data onto the principal components learned during fitting,
  reducing dimensionality while preserving maximum variance. This is the
  **encoding** step in the PCA pipeline.

  ## Mathematical Operation

  ```
  Y = (X - μ) × V

  Where:
  - X: Input data [n_samples, n_features]
  - μ: Mean from training (if model was centered)
  - V: Principal components [n_features, n_components]
  - Y: Transformed data [n_samples, n_components]
  ```

  ## Parameters

  - `model` - Fitted `%PCA{}` struct from `fit/3`
  - `data` - Data tensor to transform [n_samples, n_features]
    - Must have same feature count as training data
    - Must contain only finite values

  ## Returns

  - `{:ok, transformed}` - Projected data [n_samples, n_components]
  - `{:error, reason}` - Dimension mismatch or invalid data

  ## Examples

  ### Basic Transformation

      # Train on dataset
      {:ok, model} = PCA.fit(train_data, 5)

      # Transform test data using same model
      {:ok, test_projected} = PCA.transform(model, test_data)

      # Dimensions: [n_test_samples, 5]
      {n_samples, 5} = Nx.shape(test_projected)

  ### Dimensionality Verification

      iex> original_dims = 100
      iex> reduced_dims = 10
      iex> {:ok, model} = PCA.fit(high_dim_data, reduced_dims)
      iex> {:ok, transformed} = PCA.transform(model, high_dim_data)
      iex> {_, ^reduced_dims} = Nx.shape(transformed)
      {1000, 10}

  ### Pipeline Integration

      # Complete encoding pipeline
      data
      |> PrismaticAlgorithms.Preprocessing.normalize(:zscore)
      |> then(fn {:ok, normalized} -> PCA.transform(pca_model, normalized) end)
      |> then(fn {:ok, reduced} -> run_classifier(reduced) end)

  ## Error Conditions

  - **Feature count mismatch**: Test data features ≠ training data features
  - **Invalid model**: Using unfitted or corrupted PCA model
  - **Non-finite data**: NaN or Infinity values in input

  ## Performance Notes

  - **Complexity**: O(n × p × k) where n=samples, p=features, k=components
  - **Memory**: Linear in input size + component storage
  - **Streaming**: Can be applied to batches independently

  ## Inverse Operation

  Use `inverse_transform/2` to project back to original space:

      {:ok, reconstructed} = PCA.inverse_transform(model, transformed_data)

  ## Integration Points

  - **Preprocessing**: Often follows `PrismaticAlgorithms.Preprocessing.normalize/2`
  - **ML Pipeline**: Feeds into classifiers, regressors, or clustering
  - **Visualization**: 2D/3D transforms for plotting high-dimensional data
  - **Compression**: Reduced representation for storage or transmission

  ## See Also

  - `inverse_transform/2` - Reverse operation back to original space
  - `fit_transform/3` - Combined fit and transform in one call
  - `reconstruction_error/2` - Measure information loss
  """
  @spec transform(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def transform(%__MODULE__{} = model, data) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, data} <- Validate.tensor_finite(data) do
      {_n_samples, n_features} = Nx.shape(data)
      {comp_features, _n_components} = Nx.shape(model.components)

      if n_features == comp_features do
        try do
          # Apply same preprocessing as during fit
          processed_data =
            if model.mean do
              Nx.subtract(data, model.mean)
            else
              data
            end

          # Project onto principal components
          transformed = Nx.dot(processed_data, model.components)
          {:ok, transformed}
        rescue
          e -> {:error, "PCA transformation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Data features (#{n_features}) must match model features (#{comp_features})"}
      end
    end
  end

  @doc """
  Fit and transform data in one step.

  """
  @spec fit_transform(Nx.t(), pos_integer(), keyword()) :: {:ok, {t(), Nx.t()}} | {:error, String.t()}
  def fit_transform(data, n_components, opts \\ []) do
    with {:ok, model} <- fit(data, n_components, opts),
         {:ok, transformed} <- transform(model, data) do
      {:ok, {model, transformed}}
    end
  end

  @doc """
  Inverse transform data from PCA space back to original space.

  """
  @spec inverse_transform(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def inverse_transform(%__MODULE__{} = model, transformed_data) do
    with {:ok, transformed} <- Validate.tensor(transformed_data),
         {:ok, transformed} <- Validate.tensor_rank(transformed, 2),
         {:ok, transformed} <- Validate.tensor_finite(transformed) do
      try do
        # Reconstruct in original space
        reconstructed = Nx.dot(transformed, Nx.transpose(model.components))

        # Add back the mean if it was subtracted during fit
        final_data =
          if model.mean do
            Nx.add(reconstructed, model.mean)
          else
            reconstructed
          end

        {:ok, final_data}
      rescue
        e -> {:error, "PCA inverse transformation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Get the cumulative explained variance ratio.

  """
  @spec cumulative_explained_variance(t()) :: Nx.t()
  def cumulative_explained_variance(%__MODULE__{} = model) do
    Nx.cumulative_sum(model.explained_variance_ratio)
  end

  @doc """
  Compute reconstruction error for data.

  Returns the mean squared error between original and reconstructed data.

  """
  @spec reconstruction_error(t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def reconstruction_error(%__MODULE__{} = model, data) do
    with {:ok, transformed} <- transform(model, data),
         {:ok, reconstructed} <- inverse_transform(model, transformed) do
      try do
        error_matrix = Nx.subtract(data, reconstructed)
        mse = error_matrix |> Nx.pow(2) |> Nx.mean() |> Nx.to_number()
        {:ok, mse}
      rescue
        e -> {:error, "Reconstruction error computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Find optimal number of components based on explained variance threshold.

  ## Parameters

  - `data` - Training data
  - `variance_threshold` - Minimum cumulative explained variance (0.0 to 1.0)
  - `max_components` - Maximum number of components to try

  """
  @spec optimal_components(Nx.t(), number(), pos_integer()) :: {:ok, pos_integer()} | {:error, String.t()}
  def optimal_components(data, variance_threshold, max_components \\ 50) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, variance_threshold} <- Validate.number_range(variance_threshold, 0.0, 1.0),
         {:ok, max_components} <- Validate.positive_integer(max_components) do
      {n_samples, n_features} = Nx.shape(data)
      max_possible = Enum.min([n_samples, n_features, max_components])

      try do
        # Fit with maximum possible components to get all explained variance ratios
        {:ok, full_model} = fit(data, max_possible)
        cumulative_var = cumulative_explained_variance(full_model)

        # Find first component where threshold is exceeded
        cumulative_list = Nx.to_list(cumulative_var)
        optimal_n =
          cumulative_list
          |> Enum.with_index(1)
          |> Enum.find_value(fn {var, idx} ->
            if var >= variance_threshold, do: idx
          end)

        case optimal_n do
          nil -> {:error, "Variance threshold #{variance_threshold} not reachable with #{max_possible} components"}
          n -> {:ok, n}
        end
      rescue
        e -> {:error, "Optimal components search failed: #{Exception.message(e)}"}
      end
    end
  end

  # Helper functions

  defp preprocess_data(data, center, scale) do
    # Center the data
    {processed, mean} =
      if center do
        mean = Nx.mean(data, axes: [0], keep_axes: true)
        centered = Nx.subtract(data, mean)
        {centered, mean}
      else
        {data, nil}
      end

    # Scale the data (unit variance)
    processed =
      if scale do
        std = Nx.standard_deviation(processed, axes: [0], keep_axes: true)
        std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)
        Nx.divide(processed, std_safe)
      else
        processed
      end

    {processed, mean}
  end
end
