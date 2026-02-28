ExUnit.start()

# Property testing support
ExUnit.configure(exclude: [:property], timeout: 30_000)

defmodule PrismaticAlgorithms.TestHelpers do
  @moduledoc """
  Test helpers and utilities for PrismaticAlgorithms.
  """

  import ExUnit.Assertions

  @doc """
  Generate a random tensor of given shape and type.
  """
  def random_tensor(shape, opts \\ []) do
    type = Keyword.get(opts, :type, :f32)
    seed = Keyword.get(opts, :seed, 42)

    key = Nx.Random.key(seed)
    {tensor, _key} = Nx.Random.normal(key, shape: shape, type: type)
    tensor
  end

  @doc """
  Generate binary classification data for testing.
  """
  def binary_classification_data(n_samples, n_features, opts \\ []) do
    seed = Keyword.get(opts, :seed, 42)
    noise = Keyword.get(opts, :noise, 0.1)

    key = Nx.Random.key(seed)

    # Generate features
    {features, key} = Nx.Random.normal(key, shape: {n_samples, n_features})

    # Generate true weights
    {weights, key} = Nx.Random.normal(key, shape: {n_features, 1})

    # Generate scores with some noise
    {noise_tensor, _key} = Nx.Random.normal(key, shape: {n_samples, 1})
    scores = features |> Nx.dot(weights) |> Nx.add(Nx.multiply(noise_tensor, noise))
    scores = Nx.squeeze(scores)

    # Generate labels based on scores
    probabilities = Nx.sigmoid(scores)
    {random_vals, _key} = Nx.Random.uniform(Nx.Random.key(seed + 1), shape: {n_samples})
    labels = Nx.greater(probabilities, random_vals) |> Nx.as_type(:s32)

    %{
      features: features,
      scores: scores,
      labels: labels,
      probabilities: probabilities
    }
  end

  @doc """
  Assert that two tensors are approximately equal.
  """
  def assert_tensors_close(actual, expected, tolerance \\ 1.0e-6) do
    diff = Nx.subtract(actual, expected)
    max_diff = diff |> Nx.abs() |> Nx.reduce_max() |> Nx.to_number()
    assert max_diff < tolerance, "Tensors differ by #{max_diff}, tolerance: #{tolerance}"
  end

  @doc """
  Assert that a value is within a range.
  """
  def assert_in_range(value, min_val, max_val) do
    assert value >= min_val and value <= max_val,
           "Value #{value} not in range [#{min_val}, #{max_val}]"
  end

  @doc """
  Create a well-conditioned positive definite matrix for testing.
  """
  def positive_definite_matrix(n, opts \\ []) do
    seed = Keyword.get(opts, :seed, 42)
    condition_number = Keyword.get(opts, :condition_number, 10.0)

    key = Nx.Random.key(seed)
    {random_matrix, _key} = Nx.Random.normal(key, shape: {n, n})

    # Make symmetric
    symmetric = Nx.add(random_matrix, Nx.transpose(random_matrix))

    # Add positive diagonal to ensure positive definiteness
    identity = Nx.eye(n)
    pd_matrix = Nx.add(symmetric, Nx.multiply(identity, condition_number))

    pd_matrix
  end

  @doc """
  Benchmark a function with given inputs.
  """
  def benchmark_function(name, fun, inputs, opts \\ []) do
    warmup_time = Keyword.get(opts, :warmup, 1)
    measurement_time = Keyword.get(opts, :time, 5)

    IO.puts("Benchmarking #{name}...")

    Benchee.run(
      %{name => fn -> apply(fun, inputs) end},
      warmup: warmup_time,
      time: measurement_time,
      formatters: [Benchee.Formatters.Console]
    )
  end

  @doc """
  Generate synthetic regression data.
  """
  def regression_data(n_samples, n_features, opts \\ []) do
    seed = Keyword.get(opts, :seed, 42)
    noise = Keyword.get(opts, :noise, 0.1)

    key = Nx.Random.key(seed)

    # Features
    {x, key} = Nx.Random.normal(key, shape: {n_samples, n_features})

    # True weights
    {weights, key} = Nx.Random.normal(key, shape: {n_features})

    # Target with noise
    {noise_vec, _key} = Nx.Random.normal(key, shape: {n_samples})
    y = x |> Nx.dot(weights) |> Nx.add(Nx.multiply(noise_vec, noise))

    %{features: x, targets: y, true_weights: weights}
  end

  @doc """
  Generate multimodal data for clustering tests.
  """
  def multimodal_data(n_samples_per_mode, n_features, n_modes, opts \\ []) do
    seed = Keyword.get(opts, :seed, 42)
    separation = Keyword.get(opts, :separation, 3.0)

    # Generate centers
    centers =
      0..(n_modes - 1)
      |> Enum.map(fn i ->
        angle = 2 * :math.pi() * i / n_modes
        center_x = separation * :math.cos(angle)
        center_y = separation * :math.sin(angle)
        # Extend to n_features dimensions
        center_list = [center_x, center_y] ++ List.duplicate(0.0, n_features - 2)
        Nx.tensor(center_list)
      end)

    # Generate samples for each mode
    key = Nx.Random.key(seed)
    {samples, labels} =
      centers
      |> Enum.with_index()
      |> Enum.reduce({[], []}, fn {center, label}, {samples_acc, labels_acc} ->
        {mode_samples, key} = Nx.Random.normal(key, shape: {n_samples_per_mode, n_features})
        mode_samples = Nx.add(mode_samples, center)
        mode_labels = List.duplicate(label, n_samples_per_mode)

        {[mode_samples | samples_acc], [mode_labels | labels_acc]}
      end)

    # Concatenate all samples
    all_samples = Nx.concatenate(Enum.reverse(samples))
    all_labels = Enum.reverse(labels) |> List.flatten() |> Nx.tensor()

    # Shuffle
    key = Nx.Random.key(seed + 1000)
    {indices, _key} = Nx.Random.shuffle(key, Nx.iota({Nx.axis_size(all_samples, 0)}))

    shuffled_samples = Nx.take(all_samples, indices)
    shuffled_labels = Nx.take(all_labels, indices)

    %{data: shuffled_samples, labels: shuffled_labels, centers: Nx.stack(centers)}
  end
end
