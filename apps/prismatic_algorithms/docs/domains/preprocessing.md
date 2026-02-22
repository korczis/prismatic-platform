# Preprocessing Domain

**Module**: `PrismaticAlgorithms.Preprocessing`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The preprocessing domain provides algorithms for data normalization and embedding. Proper preprocessing is essential for ML model performance, ensuring features are on comparable scales and categorical data is properly encoded.

---

## Mathematical Foundation

### Z-Score Normalization

Transforms data to zero mean and unit variance:

$$z = \frac{x - \mu}{\sigma}$$

where $\mu$ is the mean and $\sigma$ is the standard deviation.

**Properties**:
- Resulting distribution: $\mu' = 0$, $\sigma' = 1$
- Preserves relative ordering
- Sensitive to outliers

### Robust Scaling

Uses median and MAD (Median Absolute Deviation) for outlier resistance:

$$z_{robust} = \frac{x - \text{median}(x)}{\text{MAD}(x)}$$

where $\text{MAD}(x) = \text{median}(|x - \text{median}(x)|)$.

**Properties**:
- Less sensitive to outliers
- Median preserved at 0
- MAD scaled to 1

### Min-Max Normalization

Scales data to $[0, 1]$ range:

$$z = \frac{x - x_{min}}{x_{max} - x_{min}}$$

**Properties**:
- Bounded output: $z \in [0, 1]$
- Preserves zero values only if $x_{min} = 0$
- Sensitive to outliers in range

### Positional Encoding

For sequence data, sinusoidal position embeddings:

$$PE_{(pos, 2i)} = \sin\left(\frac{pos}{10000^{2i/d}}\right)$$
$$PE_{(pos, 2i+1)} = \cos\left(\frac{pos}{10000^{2i/d}}\right)$$

where $pos$ is position and $i$ is dimension index.

---

## Algorithm Implementations

### Z-Score Normalization

**Location**: `PrismaticAlgorithms.Preprocessing.normalize/3` with `:zscore`

Standard normalization to zero mean, unit variance.

```elixir
data = Nx.tensor([[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 9.0]])

# Column-wise normalization (default)
{:ok, normalized} = PrismaticAlgorithms.Preprocessing.normalize(data, :zscore)
# Each column has mean ~0, std ~1

# Row-wise normalization
{:ok, normalized_rows} = PrismaticAlgorithms.Preprocessing.normalize(data, :zscore, axis: 1)

# With explicit statistics for later use
{:ok, result} = PrismaticAlgorithms.Preprocessing.Normalize.zscore_with_stats(data)
# %{data: normalized, mean: #Nx.Tensor<...>, std: #Nx.Tensor<...>}
```

### Robust Normalization

**Location**: `PrismaticAlgorithms.Preprocessing.normalize/3` with `:robust`

Outlier-resistant normalization using median and MAD.

```elixir
# Data with outliers
data = Nx.tensor([[1.0, 2.0], [2.0, 3.0], [3.0, 4.0], [100.0, 5.0]])  # Row 3 has outlier

{:ok, robust_normalized} = PrismaticAlgorithms.Preprocessing.normalize(data, :robust)
# Outlier impact is reduced compared to z-score

# With statistics
{:ok, result} = PrismaticAlgorithms.Preprocessing.Normalize.robust_with_stats(data)
# %{data: normalized, median: #Nx.Tensor<...>, mad: #Nx.Tensor<...>}
```

### Min-Max Normalization

**Location**: `PrismaticAlgorithms.Preprocessing.normalize/3` with `:minmax`

Scales features to $[0, 1]$ range.

```elixir
data = Nx.tensor([[10.0, 100.0], [20.0, 200.0], [30.0, 300.0]])

{:ok, minmax_normalized} = PrismaticAlgorithms.Preprocessing.normalize(data, :minmax)
# All values in [0, 1]
```

### One-Hot Encoding

**Location**: `PrismaticAlgorithms.Preprocessing.Embed.one_hot/1`

Converts categorical labels to binary vectors.

```elixir
labels = [0, 1, 2, 1, 0, 2]

{:ok, encoded} = PrismaticAlgorithms.Preprocessing.Embed.one_hot(labels)
# #Nx.Tensor<
#   [[1, 0, 0],
#    [0, 1, 0],
#    [0, 0, 1],
#    [0, 1, 0],
#    [1, 0, 0],
#    [0, 0, 1]]
# >
```

### Positional Encoding

**Location**: `PrismaticAlgorithms.Preprocessing.Embed.positional_encoding/3`

Creates sinusoidal position embeddings for transformers.

```elixir
seq_length = 100
d_model = 256

{:ok, pos_encoding} = PrismaticAlgorithms.Preprocessing.Embed.positional_encoding(
  seq_length,
  d_model,
  10_000.0  # max_freq
)
# #Nx.Tensor<[100, 256]> - positional embeddings
```

### Embedding Table

**Location**: `PrismaticAlgorithms.Preprocessing.Embed.random_embedding_table/3`

Creates random embedding matrix for vocabulary lookup.

```elixir
vocab_size = 10_000
embed_dim = 128
rng_key = Nx.Random.key(42)

{:ok, embedding_table} = PrismaticAlgorithms.Preprocessing.Embed.random_embedding_table(
  vocab_size,
  embed_dim,
  rng_key
)
# #Nx.Tensor<[10000, 128]> - Xavier-initialized embeddings

# Lookup embeddings
token_ids = Nx.tensor([5, 10, 15, 20])
{:ok, embeddings} = PrismaticAlgorithms.Preprocessing.Embed.lookup(embedding_table, token_ids)
# #Nx.Tensor<[4, 128]>
```

---

## Usage Patterns

### Standard Preprocessing Pipeline

```elixir
defmodule MyApp.DataPipeline do
  alias PrismaticAlgorithms.Preprocessing
  alias PrismaticAlgorithms.Preprocessing.{Normalize, Embed}

  @numerical_features [:age, :income, :credit_score]
  @categorical_features [:category, :region]

  def preprocess(data, fit_params \\ nil) do
    # 1. Handle missing values (external to this library)
    data = impute_missing(data)

    # 2. Separate numerical and categorical
    numerical = select_features(data, @numerical_features)
    categorical = select_features(data, @categorical_features)

    # 3. Normalize numerical features
    {normalized, numerical_params} = normalize_numerical(numerical, fit_params)

    # 4. Encode categorical features
    {encoded, categorical_params} = encode_categorical(categorical, fit_params)

    # 5. Combine
    processed = combine_features(normalized, encoded)

    params = %{
      numerical: numerical_params,
      categorical: categorical_params
    }

    {processed, params}
  end

  defp normalize_numerical(data, nil) do
    # Fit and transform
    {:ok, result} = Normalize.zscore_with_stats(data)
    params = %{mean: result.mean, std: result.std}
    {result.data, params}
  end

  defp normalize_numerical(data, %{numerical: params}) do
    # Transform only using existing params
    {:ok, normalized} = Normalize.apply_zscore(data, params.mean, params.std)
    {normalized, params}
  end

  defp encode_categorical(data, nil) do
    # Fit and transform
    # For simplicity, assuming single categorical column
    labels = Nx.to_list(data) |> Enum.map(&round/1)
    {:ok, encoded} = Embed.one_hot(labels)
    n_classes = Nx.axis_size(encoded, 1)
    {encoded, %{n_classes: n_classes}}
  end

  defp encode_categorical(data, %{categorical: params}) do
    labels = Nx.to_list(data) |> Enum.map(&round/1)
    {:ok, encoded} = Embed.one_hot(labels)
    {encoded, params}
  end

  defp impute_missing(data), do: data  # Placeholder
  defp select_features(data, _features), do: data  # Placeholder
  defp combine_features(a, b), do: Nx.concatenate([a, b], axis: 1)
end
```

### Handling Train/Test Split

```elixir
defmodule MyApp.TrainTestPreprocessor do
  alias PrismaticAlgorithms.Preprocessing.Normalize

  def fit_transform(train_data) do
    # Fit on training data, get statistics
    {:ok, result} = Normalize.zscore_with_stats(train_data)

    fit_params = %{
      mean: result.mean,
      std: result.std
    }

    {result.data, fit_params}
  end

  def transform(test_data, fit_params) do
    # Transform using training statistics (CRITICAL!)
    {:ok, normalized} = Normalize.apply_zscore(
      test_data,
      fit_params.mean,
      fit_params.std
    )

    normalized
  end
end

# Usage
{train_normalized, params} = MyApp.TrainTestPreprocessor.fit_transform(train_data)
test_normalized = MyApp.TrainTestPreprocessor.transform(test_data, params)
```

### Transformer Input Preparation

```elixir
defmodule MyApp.TransformerInput do
  alias PrismaticAlgorithms.Preprocessing.Embed

  def prepare_input(token_ids, vocab_size, embed_dim, max_seq_len) do
    # 1. Create or load embedding table
    rng_key = Nx.Random.key(42)
    {:ok, embed_table} = Embed.random_embedding_table(vocab_size, embed_dim, rng_key)

    # 2. Lookup token embeddings
    {:ok, token_embeds} = Embed.lookup(embed_table, token_ids)

    # 3. Add positional encoding
    seq_len = Nx.axis_size(token_ids, 0)
    {:ok, pos_encoding} = Embed.positional_encoding(max_seq_len, embed_dim)

    # Slice to actual sequence length
    pos_slice = pos_encoding[[0..(seq_len - 1), 0..-1//1]]

    # 4. Combine
    input_embeds = Nx.add(token_embeds, pos_slice)

    %{
      embeddings: input_embeds,
      embed_table: embed_table,
      positional_encoding: pos_encoding
    }
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity | In-Place |
|-----------|-----------------|------------------|----------|
| Z-Score | O(n) | O(n) | No |
| Robust | O(n log n)* | O(n) | No |
| Min-Max | O(n) | O(n) | No |
| One-Hot | O(n * k) | O(n * k) | No |
| Positional | O(L * d) | O(L * d) | No |
| Embed Lookup | O(b * d) | O(b * d) | No |

Where: n = samples, k = classes, L = sequence length, d = dimensions, b = batch size

*Note: Robust scaling uses approximation for O(n) time

**Benchmarks** (10,000 samples, 100 features):
- Z-Score: ~5ms
- Robust: ~8ms
- Min-Max: ~3ms
- One-Hot (100 classes): ~2ms

---

## Integration with Other Domains

### With Reduction

```elixir
# Normalize before dimensionality reduction
{:ok, normalized} = Preprocessing.normalize(data, :zscore)
{:ok, pca_result} = PrismaticAlgorithms.Reduction.pca_reduce(normalized, 10)
```

### With Calibration

```elixir
# Normalize model scores before calibration
{:ok, normalized_scores} = Preprocessing.normalize(scores, :minmax)
{:ok, calibration} = PrismaticAlgorithms.Calibration.platt_scaling(normalized_scores, labels)
```

### With Drift

```elixir
# Use same normalization for drift comparison
{:ok, ref_result} = Preprocessing.Normalize.zscore_with_stats(reference_data)
{:ok, current_normalized} = Preprocessing.Normalize.apply_zscore(
  current_data,
  ref_result.mean,
  ref_result.std
)

# Now compare normalized distributions
{:ok, drift} = PrismaticAlgorithms.Drift.detect_drift(ref_result.data, current_normalized)
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Data Leakage

**Problem**: Fitting normalization on full dataset including test data.

**Solution**: Always fit only on training data:

```elixir
# WRONG - data leakage!
{:ok, normalized} = Preprocessing.normalize(all_data, :zscore)
{train, test} = split(normalized)

# CORRECT
{train, test} = split(raw_data)
{train_normalized, params} = fit_and_transform(train)
test_normalized = transform(test, params)
```

### Pitfall 2: Zero Variance Features

**Problem**: Division by zero when feature has no variance.

**Solution**: The library handles this, but you should also filter:

```elixir
def filter_constant_features(data) do
  std = Nx.standard_deviation(data, axes: [0])
  non_constant = Nx.greater(std, 1.0e-10)

  # Return mask for non-constant features
  non_constant_indices = non_constant
  |> Nx.to_list()
  |> Enum.with_index()
  |> Enum.filter(fn {val, _} -> val == 1 end)
  |> Enum.map(fn {_, idx} -> idx end)

  {data[[0..-1//1, non_constant_indices]], non_constant_indices}
end
```

### Pitfall 3: Wrong Normalization for Domain

**Problem**: Using inappropriate normalization method.

**Solution**: Match method to data characteristics:

```elixir
def choose_normalization(data, opts \\ []) do
  outlier_ratio = detect_outlier_ratio(data)
  bounded = Keyword.get(opts, :need_bounded, false)

  cond do
    bounded ->
      :minmax  # For NN inputs, bounded activations

    outlier_ratio > 0.05 ->
      :robust  # Many outliers, use robust

    true ->
      :zscore  # Default
  end
end

defp detect_outlier_ratio(data) do
  mean = Nx.mean(data) |> Nx.to_number()
  std = Nx.standard_deviation(data) |> Nx.to_number()

  # Count values > 3 std from mean
  data_list = Nx.to_list(data) |> List.flatten()
  outliers = Enum.count(data_list, fn x -> abs(x - mean) > 3 * std end)

  outliers / length(data_list)
end
```

### Pitfall 4: Categorical Encoding Order

**Problem**: Inconsistent category ordering between train and test.

**Solution**: Store and reuse category mapping:

```elixir
defmodule MyApp.CategoricalEncoder do
  def fit(categories) do
    unique = Enum.uniq(categories) |> Enum.sort()
    mapping = unique |> Enum.with_index() |> Map.new()
    %{mapping: mapping, n_classes: length(unique)}
  end

  def transform(categories, params) do
    indices = Enum.map(categories, fn cat ->
      Map.get(params.mapping, cat, -1)  # -1 for unknown
    end)

    # Handle unknowns
    if Enum.any?(indices, &(&1 == -1)) do
      {:error, "Unknown categories found"}
    else
      {:ok, _encoded} = PrismaticAlgorithms.Preprocessing.Embed.one_hot(indices)
    end
  end

  def fit_transform(categories) do
    params = fit(categories)
    {_, encoded} = transform(categories, params)
    {encoded, params}
  end
end
```

### Pitfall 5: Forgetting Inverse Transform

**Problem**: Need original scale for interpretation but statistics not saved.

**Solution**: Always save statistics for invertibility:

```elixir
defmodule MyApp.InvertiblePreprocessor do
  alias PrismaticAlgorithms.Preprocessing.Normalize

  def fit_transform(data) do
    {:ok, result} = Normalize.zscore_with_stats(data)

    # Save everything needed for inverse
    %{
      normalized: result.data,
      mean: result.mean,
      std: result.std,
      inverse_fn: fn normalized_data ->
        # Inverse: x = z * std + mean
        Nx.add(Nx.multiply(normalized_data, result.std), result.mean)
      end
    }
  end

  def inverse_transform(normalized, params) do
    params.inverse_fn.(normalized)
  end
end
```

---

## References

1. Patro, S. & Sahu, K.K. (2015). "Normalization: A Preprocessing Stage"
2. Vaswani, A. et al. (2017). "Attention Is All You Need" (Positional Encoding)
3. Zheng, A. & Casari, A. (2018). "Feature Engineering for Machine Learning"
4. Kuhn, M. & Johnson, K. (2013). "Applied Predictive Modeling"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
