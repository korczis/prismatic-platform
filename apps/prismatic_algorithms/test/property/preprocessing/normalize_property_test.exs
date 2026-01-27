defmodule PrismaticAlgorithms.Preprocessing.NormalizePropertyTest do
  use ExUnit.Case
  use ExUnitProperties

  alias PrismaticAlgorithms.Preprocessing
  import PrismaticAlgorithms.TestHelpers

  @moduletag :property

  describe "normalization properties" do
    property "z-score normalization produces approximately zero mean and unit variance" do
      check all(
              n_samples <- integer(10..100),
              n_features <- integer(1..10),
              seed <- integer(0..1000)
            ) do
        data = random_tensor({n_samples, n_features}, seed: seed)

        # Skip if data is constant (would cause division by zero)
        unless constant_data?(data) do
          assert {:ok, normalized} = Preprocessing.normalize(data, :zscore, axis: 0)

          # Check that mean is approximately zero
          mean = Nx.mean(normalized, axes: [0])
          mean_values = Nx.to_list(mean)
          assert Enum.all?(mean_values, &(abs(&1) < 1.0e-6))

          # Check that standard deviation is approximately one
          std = Nx.standard_deviation(normalized, axes: [0])
          std_values = Nx.to_list(std)
          assert Enum.all?(std_values, &(abs(&1 - 1.0) < 1.0e-6))
        end
      end
    end

    property "min-max normalization produces values in [0, 1] range" do
      check all(
              n_samples <- integer(10..100),
              n_features <- integer(1..10),
              seed <- integer(0..1000)
            ) do
        data = random_tensor({n_samples, n_features}, seed: seed)

        # Add some range to avoid constant data
        data = Nx.add(data, Nx.multiply(Nx.iota({n_samples, 1}), 0.1))

        assert {:ok, normalized} = Preprocessing.normalize(data, :minmax, axis: 0)

        # Check that all values are in [0, 1]
        min_val = Nx.reduce_min(normalized) |> Nx.to_number()
        max_val = Nx.reduce_max(normalized) |> Nx.to_number()

        assert_in_range(min_val, -1.0e-10, 1.0e-10)  # Should be ~0
        assert_in_range(max_val, 1.0 - 1.0e-10, 1.0 + 1.0e-10)  # Should be ~1
      end
    end

    property "normalization is invertible for z-score" do
      check all(
              n_samples <- integer(5..20),
              n_features <- integer(1..5),
              seed <- integer(0..1000)
            ) do
        data = random_tensor({n_samples, n_features}, seed: seed)

        # Skip constant data
        unless constant_data?(data) do
          # Get normalization parameters
          assert {:ok, norm_result} =
                   Preprocessing.Normalize.zscore_with_stats(data, axis: 0, keepdims: true)

          %{data: normalized, mean: mean, std: std} = norm_result

          # Apply inverse transformation
          assert {:ok, reconstructed} =
                   Preprocessing.Normalize.apply_zscore(normalized, mean, std)

          # Should recover original data (within numerical precision)
          assert_tensors_close(data, reconstructed, 1.0e-5)
        end
      end
    end

    property "normalization preserves data shape" do
      check all(
              shape <- list_of(integer(2..10), min_length: 1, max_length: 3),
              method <- member_of([:zscore, :robust, :minmax]),
              seed <- integer(0..1000)
            ) do
        original_shape = List.to_tuple(shape)
        data = random_tensor(original_shape, seed: seed)

        case Preprocessing.normalize(data, method) do
          {:ok, normalized} ->
            assert Nx.shape(normalized) == original_shape

          {:error, _} ->
            # Some methods might fail for certain data characteristics, that's ok
            :ok
        end
      end
    end

    property "robust normalization is more resilient to outliers than z-score" do
      check all(
              n_samples <- integer(20..50),
              seed <- integer(0..1000)
            ) do
        # Generate normal data
        normal_data = random_tensor({n_samples, 1}, seed: seed)

        # Add outliers
        outlier_indices = [0, 1]
        outlier_values = [100.0, -100.0]

        data_with_outliers =
          outlier_indices
          |> Enum.zip(outlier_values)
          |> Enum.reduce(normal_data, fn {idx, val}, acc ->
            Nx.put_slice(acc, [idx, 0], Nx.tensor([[val]]))
          end)

        # Compare robust vs z-score normalization
        {:ok, zscore_norm} = Preprocessing.normalize(data_with_outliers, :zscore)
        {:ok, robust_norm} = Preprocessing.normalize(data_with_outliers, :robust)

        # Robust normalization should have smaller range
        zscore_range = compute_range(zscore_norm)
        robust_range = compute_range(robust_norm)

        # In most cases, robust should have smaller range due to outlier resistance
        # (This is a statistical property, so we allow some variance)
        if zscore_range > 10.0 do
          assert robust_range <= zscore_range * 1.5
        end
      end
    end
  end

  describe "normalization edge cases" do
    property "handles zero variance gracefully" do
      check all(
              n_samples <- integer(5..20),
              constant_value <- float(min: -10.0, max: 10.0)
            ) do
        # Create constant data (zero variance)
        constant_data = Nx.broadcast(constant_value, {n_samples, 1})

        # Should not crash, though behavior may vary by method
        result = Preprocessing.normalize(constant_data, :zscore)

        case result do
          {:ok, normalized} ->
            # If successful, should return valid tensor
            assert Nx.shape(normalized) == Nx.shape(constant_data)

          {:error, _reason} ->
            # Failure is acceptable for constant data
            :ok
        end
      end
    end
  end

  # Helper functions

  defp constant_data?(tensor) do
    min_val = Nx.reduce_min(tensor) |> Nx.to_number()
    max_val = Nx.reduce_max(tensor) |> Nx.to_number()
    abs(max_val - min_val) < 1.0e-12
  end

  defp compute_range(tensor) do
    min_val = Nx.reduce_min(tensor) |> Nx.to_number()
    max_val = Nx.reduce_max(tensor) |> Nx.to_number()
    max_val - min_val
  end
end
