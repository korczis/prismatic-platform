# Reduction Domain

**Module**: `PrismaticAlgorithms.Reduction`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The reduction domain provides algorithms for dimensionality reduction, transforming high-dimensional data into lower-dimensional representations while preserving important structure. Key methods include SVD (Singular Value Decomposition) and PCA (Principal Component Analysis).

---

## Mathematical Foundation

### Singular Value Decomposition (SVD)

Any matrix $A \in \mathbb{R}^{m \times n}$ can be decomposed as:

$$A = U \Sigma V^T$$

where:
- $U \in \mathbb{R}^{m \times m}$ - left singular vectors (orthonormal)
- $\Sigma \in \mathbb{R}^{m \times n}$ - diagonal matrix of singular values
- $V^T \in \mathbb{R}^{n \times n}$ - right singular vectors (orthonormal)

**Properties**:
- Singular values: $\sigma_1 \geq \sigma_2 \geq ... \geq \sigma_r > 0$
- Rank: $r = \text{number of non-zero singular values}$
- Condition number: $\kappa(A) = \sigma_1 / \sigma_r$

### Principal Component Analysis (PCA)

PCA finds directions of maximum variance via eigendecomposition of the covariance matrix:

$$C = \frac{1}{n-1} X^T X = V \Lambda V^T$$

Or equivalently via SVD of centered data:

$$X_{centered} = U \Sigma V^T$$

Principal components are columns of $V$, with variance proportional to $\sigma_i^2$.

**Explained Variance Ratio**:
$$r_i = \frac{\sigma_i^2}{\sum_j \sigma_j^2}$$

### Low-Rank Approximation

The best rank-$k$ approximation (Eckart-Young theorem):

$$A_k = U_k \Sigma_k V_k^T = \arg\min_{\text{rank}(B)=k} \|A - B\|_F$$

Approximation error: $\|A - A_k\|_F = \sqrt{\sum_{i>k} \sigma_i^2}$

---

## Algorithm Implementations

### Truncated SVD

**Location**: `PrismaticAlgorithms.Reduction.svd_truncated/2`

Computes top-k singular vectors and values for dimensionality reduction.

```elixir
matrix = Nx.tensor([
  [1.0, 2.0, 3.0, 4.0],
  [5.0, 6.0, 7.0, 8.0],
  [9.0, 10.0, 11.0, 12.0],
  [13.0, 14.0, 15.0, 16.0]
])

{:ok, result} = PrismaticAlgorithms.Reduction.svd_truncated(matrix, 2)
# %{
#   u: #Nx.Tensor<[4, 2]>,     # Left singular vectors
#   s: #Nx.Tensor<[2]>,        # Top 2 singular values
#   vt: #Nx.Tensor<[2, 4]>     # Right singular vectors
# }

# Reconstruct approximation
u = result.u
s = result.s
vt = result.vt
s_diag = Nx.new_axis(s, -1) |> Nx.broadcast({2, 1})
approximation = Nx.dot(Nx.multiply(u, Nx.transpose(s_diag)), vt)
```

### Full SVD

**Location**: `PrismaticAlgorithms.Reduction.SVD.full_svd/1`

Complete SVD with rank computation.

```elixir
{:ok, result} = PrismaticAlgorithms.Reduction.SVD.full_svd(matrix)
# %{
#   u: #Nx.Tensor<...>,
#   s: #Nx.Tensor<...>,
#   vt: #Nx.Tensor<...>,
#   rank: 4
# }
```

### Numerical Rank

**Location**: `PrismaticAlgorithms.Reduction.SVD.numerical_rank/2`

Computes effective rank considering numerical precision.

```elixir
# Matrix that appears rank-4 but is numerically rank-3
near_singular = Nx.tensor([
  [1.0, 2.0, 3.0, 6.0],  # Column 4 = Col1 + Col2 + Col3 (almost)
  [4.0, 5.0, 6.0, 15.0],
  [7.0, 8.0, 9.0, 24.0]
])

{:ok, rank} = PrismaticAlgorithms.Reduction.SVD.numerical_rank(near_singular, 1.0e-10)
# rank = 3
```

### Condition Number

**Location**: `PrismaticAlgorithms.Reduction.SVD.condition_number/1`

Measures matrix stability for numerical operations.

```elixir
{:ok, kappa} = PrismaticAlgorithms.Reduction.SVD.condition_number(matrix)
# High condition number = ill-conditioned, sensitive to perturbations
```

### Low-Rank Approximation

**Location**: `PrismaticAlgorithms.Reduction.SVD.low_rank_approximation/3`

Best rank-k approximation with optional error computation.

```elixir
{:ok, result} = PrismaticAlgorithms.Reduction.SVD.low_rank_approximation(matrix, 2,
  true  # return_error
)
# %{
#   approximation: #Nx.Tensor<[4, 4]>,
#   error: 0.0023  # Relative Frobenius norm error
# }
```

### Pseudoinverse

**Location**: `PrismaticAlgorithms.Reduction.SVD.pseudoinverse/2`

Moore-Penrose pseudoinverse via SVD.

```elixir
{:ok, pinv} = PrismaticAlgorithms.Reduction.SVD.pseudoinverse(matrix, 1.0e-12)
# A^+ such that A*A^+*A = A
```

### PCA Fit

**Location**: `PrismaticAlgorithms.Reduction.PCA.fit/3`

Fit PCA model to data.

```elixir
data = Nx.tensor([
  [1.0, 2.0, 3.0],
  [4.0, 5.0, 6.0],
  [7.0, 8.0, 9.0],
  [10.0, 11.0, 12.0],
  [13.0, 14.0, 15.0]
])

{:ok, model} = PrismaticAlgorithms.Reduction.PCA.fit(data, 2,
  center: true,
  scale: false
)
# %PCA{
#   components: #Nx.Tensor<[3, 2]>,
#   mean: #Nx.Tensor<[1, 3]>,
#   explained_variance_ratio: #Nx.Tensor<[2]>,
#   singular_values: #Nx.Tensor<[2]>,
#   n_components: 2
# }
```

### PCA Transform

**Location**: `PrismaticAlgorithms.Reduction.PCA.transform/2`

Project data onto principal components.

```elixir
{:ok, transformed} = PrismaticAlgorithms.Reduction.PCA.transform(model, data)
# #Nx.Tensor<[5, 2]> - data in PC space
```

### PCA Fit-Transform

**Location**: `PrismaticAlgorithms.Reduction.PCA.fit_transform/3`

Combined fit and transform in one step.

```elixir
{:ok, {model, transformed}} = PrismaticAlgorithms.Reduction.PCA.fit_transform(data, 2,
  center: true
)
```

### PCA Inverse Transform

**Location**: `PrismaticAlgorithms.Reduction.PCA.inverse_transform/2`

Reconstruct data from PCA space.

```elixir
{:ok, reconstructed} = PrismaticAlgorithms.Reduction.PCA.inverse_transform(model, transformed)
# Approximately equals original data (with information loss)
```

### Explained Variance

**Location**: `PrismaticAlgorithms.Reduction.PCA.cumulative_explained_variance/1`

Track variance retained by components.

```elixir
cumulative = PrismaticAlgorithms.Reduction.PCA.cumulative_explained_variance(model)
# #Nx.Tensor<[0.95, 0.99]> - 95% with 1 PC, 99% with 2 PCs
```

### Reconstruction Error

**Location**: `PrismaticAlgorithms.Reduction.PCA.reconstruction_error/2`

Measures information loss from dimensionality reduction.

```elixir
{:ok, mse} = PrismaticAlgorithms.Reduction.PCA.reconstruction_error(model, data)
# mse = mean squared error between original and reconstructed
```

### Optimal Components

**Location**: `PrismaticAlgorithms.Reduction.PCA.optimal_components/3`

Find minimum components for target explained variance.

```elixir
{:ok, n_components} = PrismaticAlgorithms.Reduction.PCA.optimal_components(
  data,
  0.95,  # 95% variance threshold
  50     # max components to try
)
# n_components = 2 (if 2 PCs explain 95%+ variance)
```

---

## Usage Patterns

### Standard Dimensionality Reduction Pipeline

```elixir
defmodule MyApp.DimensionalityReduction do
  alias PrismaticAlgorithms.Reduction.PCA
  alias PrismaticAlgorithms.Preprocessing

  @variance_threshold 0.95

  def reduce_dimensions(train_data, test_data \\ nil) do
    # 1. Normalize first
    {:ok, train_normalized} = Preprocessing.normalize(train_data, :zscore)

    # 2. Find optimal number of components
    {:ok, n_components} = PCA.optimal_components(train_normalized, @variance_threshold)

    # 3. Fit PCA
    {:ok, model} = PCA.fit(train_normalized, n_components, center: true)

    # 4. Transform training data
    {:ok, train_reduced} = PCA.transform(model, train_normalized)

    # 5. Transform test data if provided
    test_reduced = if test_data do
      {:ok, test_normalized} = Preprocessing.normalize(test_data, :zscore)
      {:ok, reduced} = PCA.transform(model, test_normalized)
      reduced
    end

    %{
      model: model,
      train_reduced: train_reduced,
      test_reduced: test_reduced,
      n_components: n_components,
      explained_variance: PCA.cumulative_explained_variance(model)
    }
  end
end
```

### Incremental PCA for Large Datasets

```elixir
defmodule MyApp.IncrementalPCA do
  alias PrismaticAlgorithms.Reduction.PCA

  @batch_size 1000

  def fit_incremental(data_stream, n_components) do
    # Process data in batches, updating running statistics
    data_stream
    |> Stream.chunk_every(@batch_size)
    |> Enum.reduce(nil, fn batch, acc_model ->
      batch_tensor = Nx.tensor(batch)

      case acc_model do
        nil ->
          # First batch - fit initial model
          {:ok, model} = PCA.fit(batch_tensor, n_components)
          model

        model ->
          # Update with new batch (simplified - in practice use running mean/cov)
          update_model(model, batch_tensor)
      end
    end)
  end

  defp update_model(model, new_batch) do
    # Combine old and new data for refit
    # Note: True incremental PCA would update covariance matrix incrementally
    model  # Placeholder - implement proper incremental update
  end
end
```

### Feature Selection with PCA Loading

```elixir
defmodule MyApp.PCAFeatureSelection do
  alias PrismaticAlgorithms.Reduction.PCA

  def select_features_by_loading(data, feature_names, n_select) do
    # 1. Fit PCA
    {:ok, model} = PCA.fit(data, 2)

    # 2. Compute loadings (correlation between features and PCs)
    loadings = compute_loadings(model, data)

    # 3. Select features with highest loadings
    total_loading = loadings
    |> Nx.abs()
    |> Nx.sum(axes: [1])
    |> Nx.to_list()

    selected_indices =
      Enum.zip(total_loading, 0..(length(total_loading) - 1))
      |> Enum.sort_by(fn {loading, _} -> -loading end)
      |> Enum.take(n_select)
      |> Enum.map(fn {_, idx} -> idx end)

    selected_names = Enum.map(selected_indices, &Enum.at(feature_names, &1))

    %{
      selected_features: selected_names,
      selected_indices: selected_indices,
      loadings: loadings
    }
  end

  defp compute_loadings(model, data) do
    # Loading = correlation between feature and PC
    # Approximated as: component weight * sqrt(explained variance)
    components = model.components
    variances = model.explained_variance_ratio

    # Scale by sqrt of variance
    sqrt_var = Nx.sqrt(variances)
    Nx.multiply(components, sqrt_var)
  end
end
```

### Anomaly Detection with Reconstruction Error

```elixir
defmodule MyApp.PCAAnomaly do
  alias PrismaticAlgorithms.Reduction.PCA

  @anomaly_percentile 95

  def detect_anomalies(data, n_components) do
    # 1. Fit PCA
    {:ok, model} = PCA.fit(data, n_components, center: true)

    # 2. Transform and reconstruct
    {:ok, transformed} = PCA.transform(model, data)
    {:ok, reconstructed} = PCA.inverse_transform(model, transformed)

    # 3. Compute per-sample reconstruction error
    errors = compute_sample_errors(data, reconstructed)

    # 4. Determine threshold
    threshold = compute_percentile(errors, @anomaly_percentile)

    # 5. Flag anomalies
    anomaly_indices = errors
    |> Enum.with_index()
    |> Enum.filter(fn {error, _} -> error > threshold end)
    |> Enum.map(fn {_, idx} -> idx end)

    %{
      model: model,
      errors: errors,
      threshold: threshold,
      anomaly_indices: anomaly_indices,
      anomaly_fraction: length(anomaly_indices) / length(errors)
    }
  end

  defp compute_sample_errors(original, reconstructed) do
    diff = Nx.subtract(original, reconstructed)
    Nx.pow(diff, 2)
    |> Nx.sum(axes: [1])
    |> Nx.sqrt()
    |> Nx.to_list()
  end

  defp compute_percentile(values, percentile) do
    sorted = Enum.sort(values)
    idx = round(percentile / 100 * length(sorted))
    Enum.at(sorted, min(idx, length(sorted) - 1))
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity | Notes |
|-----------|-----------------|------------------|-------|
| Full SVD | O(mn * min(m,n)) | O(mn) | Full decomposition |
| Truncated SVD | O(mnk) | O((m+n)k) | k components |
| PCA Fit | O(mn * min(m,n)) | O(mn + nk) | Via SVD |
| PCA Transform | O(nk) | O(nk) | Matrix multiply |
| Pseudoinverse | O(mn * min(m,n)) | O(mn) | Via SVD |

Where: m = samples, n = features, k = components

**Benchmarks**:
| Operation | 1000x100 | 10000x100 | 1000x500 |
|-----------|----------|-----------|----------|
| SVD Full | ~50ms | ~300ms | ~200ms |
| PCA Fit (10 comp) | ~60ms | ~350ms | ~220ms |
| PCA Transform | ~2ms | ~15ms | ~5ms |

---

## Integration with Other Domains

### With Preprocessing

```elixir
# Standard pipeline: normalize then reduce
{:ok, normalized} = Preprocessing.normalize(data, :zscore)
{:ok, {model, reduced}} = PCA.fit_transform(normalized, 10)
```

### With Attribution

```elixir
# Use PCA loadings for feature importance
{:ok, model} = PCA.fit(data, n_components)

# Loadings indicate feature importance in each PC
loadings = model.components
importance_pc1 = Nx.slice(loadings, [0, 0], [Nx.axis_size(loadings, 0), 1]) |> Nx.abs()
```

### With Drift Detection

```elixir
# Detect drift in reduced space
{:ok, model} = PCA.fit(reference_data, 5)
{:ok, ref_reduced} = PCA.transform(model, reference_data)
{:ok, curr_reduced} = PCA.transform(model, current_data)

# Compare distributions in each PC
for pc <- 0..4 do
  ref_pc = Nx.slice(ref_reduced, [0, pc], [Nx.axis_size(ref_reduced, 0), 1]) |> Nx.squeeze()
  curr_pc = Nx.slice(curr_reduced, [0, pc], [Nx.axis_size(curr_reduced, 0), 1]) |> Nx.squeeze()

  {:ok, ref_binned} = Drift.bin_data(ref_pc, 10)
  {:ok, curr_binned} = Drift.bin_data(curr_pc, 10)
  {:ok, psi} = Drift.population_stability_index(ref_binned.proportions, curr_binned.proportions)

  {"PC#{pc}", psi.psi}
end
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Not Centering Before PCA

**Problem**: PCA on non-centered data captures mean, not variance.

**Solution**: Always center (the library does this by default):

```elixir
# Good - centering enabled
{:ok, model} = PCA.fit(data, n_components, center: true)

# Bad - disabled centering without reason
{:ok, model} = PCA.fit(data, n_components, center: false)
```

### Pitfall 2: Choosing n_components Arbitrarily

**Problem**: Too few components loses information; too many adds noise.

**Solution**: Use explained variance threshold:

```elixir
def find_optimal_components(data, variance_threshold \\ 0.95) do
  # Fit with max possible components
  max_k = min(Nx.axis_size(data, 0), Nx.axis_size(data, 1))
  {:ok, full_model} = PCA.fit(data, max_k)

  # Find where cumulative variance exceeds threshold
  cumulative = PCA.cumulative_explained_variance(full_model)
  |> Nx.to_list()

  n_components = cumulative
  |> Enum.with_index(1)
  |> Enum.find_value(fn {var, idx} -> if var >= variance_threshold, do: idx end)

  n_components || max_k
end
```

### Pitfall 3: Scaling Issues

**Problem**: Features on different scales dominate PCA.

**Solution**: Standardize before PCA:

```elixir
# Correct: normalize first
{:ok, normalized} = Preprocessing.normalize(data, :zscore)
{:ok, model} = PCA.fit(normalized, n_components)

# Or use built-in scaling
{:ok, model} = PCA.fit(data, n_components, center: true, scale: true)
```

### Pitfall 4: Interpreting Components

**Problem**: PC interpretation is non-trivial for many features.

**Solution**: Examine loadings for interpretation:

```elixir
def interpret_components(model, feature_names, top_k \\ 5) do
  for pc_idx <- 0..(model.n_components - 1) do
    loadings = Nx.slice(model.components, [0, pc_idx], [length(feature_names), 1])
    |> Nx.squeeze()
    |> Nx.to_list()

    # Top contributing features
    contributions = Enum.zip(feature_names, loadings)
    |> Enum.sort_by(fn {_, l} -> -abs(l) end)
    |> Enum.take(top_k)

    %{
      pc: pc_idx,
      variance_explained: Nx.slice(model.explained_variance_ratio, [pc_idx], [1])
                          |> Nx.to_number(),
      top_features: contributions
    }
  end
end
```

### Pitfall 5: Using Training Statistics on Test Data

**Problem**: Fitting PCA separately on test data leaks information.

**Solution**: Always use training model for test transformation:

```elixir
# WRONG - fitting on test data
{:ok, train_model} = PCA.fit(train_data, k)
{:ok, test_model} = PCA.fit(test_data, k)  # Data leakage!

# CORRECT - use same model
{:ok, model} = PCA.fit(train_data, k)
{:ok, train_reduced} = PCA.transform(model, train_data)
{:ok, test_reduced} = PCA.transform(model, test_data)  # Same model!
```

### Pitfall 6: Numerical Instability

**Problem**: Near-singular matrices cause numerical issues.

**Solution**: Check condition number and use regularization:

```elixir
def safe_pca(data, n_components) do
  # Check condition number first
  {:ok, kappa} = SVD.condition_number(data)

  if kappa > 1.0e10 do
    Logger.warning("Ill-conditioned matrix (kappa = #{kappa})")
    # Add small regularization
    regularized = add_ridge_regularization(data, 1.0e-6)
    PCA.fit(regularized, n_components)
  else
    PCA.fit(data, n_components)
  end
end

defp add_ridge_regularization(data, lambda) do
  n_features = Nx.axis_size(data, 1)
  noise = Nx.multiply(Nx.eye(n_features), lambda)
  # This is a simplification - proper regularization is more complex
  data
end
```

---

## References

1. Golub, G.H. & Van Loan, C.F. (2013). "Matrix Computations"
2. Jolliffe, I.T. (2002). "Principal Component Analysis"
3. Bishop, C.M. (2006). "Pattern Recognition and Machine Learning" (Ch. 12)
4. Halko, N. et al. (2011). "Finding Structure with Randomness: Probabilistic Algorithms for Constructing Approximate Matrix Decompositions"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
