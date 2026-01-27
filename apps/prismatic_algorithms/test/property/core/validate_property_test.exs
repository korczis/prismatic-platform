defmodule PrismaticAlgorithms.Core.ValidatePropertyTest do
  use ExUnit.Case
  use ExUnitProperties

  alias PrismaticAlgorithms.Core.Validate

  @moduletag :property

  describe "tensor validation properties" do
    property "tensor validation is idempotent" do
      check all(data <- one_of([
                  list_of(float()),
                  list_of(list_of(float()))
                ])) do
        case Validate.tensor(data) do
          {:ok, tensor} ->
            # Validating again should return the same tensor
            assert {:ok, ^tensor} = Validate.tensor(tensor)

          {:error, _reason} ->
            # Should consistently fail
            assert {:error, _} = Validate.tensor(data)
        end
      end
    end

    property "tensor_finite rejects non-finite values" do
      check all(
              valid_values <- list_of(float(min: -1000.0, max: 1000.0), min_length: 1),
              non_finite <- member_of([:nan, :infinity, :neg_infinity])
            ) do
        # Create tensor with non-finite value
        invalid_data = valid_values ++ [non_finite_value(non_finite)]
        tensor = Nx.tensor(invalid_data)

        case Validate.tensor_finite(tensor) do
          {:error, reason} ->
            assert String.contains?(reason, "non-finite")

          {:ok, _} ->
            # This should not happen
            flunk("Expected non-finite tensor to be rejected")
        end
      end
    end

    property "tensor_range validates bounds correctly" do
      check all(
              data <- list_of(float(min: -100.0, max: 100.0), min_length: 1),
              min_val <- float(min: -50.0, max: 0.0),
              max_val <- float(min: 0.0, max: 50.0)
            ) do
        tensor = Nx.tensor(data)
        result = Validate.tensor_range(tensor, min_val, max_val)

        data_min = Enum.min(data)
        data_max = Enum.max(data)
        in_range = data_min >= min_val and data_max <= max_val

        case result do
          {:ok, _} -> assert in_range
          {:error, _} -> assert not in_range
        end
      end
    end

    property "positive_integer validates correctly" do
      check all(value <- integer()) do
        result = Validate.positive_integer(value)

        case result do
          {:ok, ^value} -> assert value > 0
          {:error, _} -> assert value <= 0
        end
      end
    end

    property "tensor_shape validation" do
      check all(
              shape <- list_of(positive_integer(), min_length: 1, max_length: 4),
              expected_shape <- list_of(
                                one_of([positive_integer(), constant(:any)]),
                                min_length: 1,
                                max_length: 4
                              )
            ) do
        data = generate_nested_list(shape, 0.0)
        tensor = Nx.tensor(data)

        result = Validate.tensor_shape(tensor, expected_shape)
        actual_shape = Nx.shape(tensor) |> Tuple.to_list()

        shapes_match = shapes_compatible?(actual_shape, expected_shape)

        case result do
          {:ok, _} -> assert shapes_match
          {:error, _} -> assert not shapes_match
        end
      end
    end
  end

  describe "RNG state validation" do
    property "rng_state accepts valid seeds and keys" do
      check all(seed <- integer()) do
        # Test integer seed
        assert {:ok, key} = Validate.rng_state(seed)
        # RNG key is a tensor, not a struct
        assert is_struct(key, Nx.Tensor)

        # Test that the key itself is valid
        assert {:ok, ^key} = Validate.rng_state(key)
      end
    end
  end

  # Helper functions

  defp non_finite_value(:nan), do: :nan
  defp non_finite_value(:infinity), do: :infinity
  defp non_finite_value(:neg_infinity), do: :neg_infinity

  defp generate_nested_list([dim], value), do: List.duplicate(value, dim)

  defp generate_nested_list([dim | rest], value) do
    for _ <- 1..dim do
      generate_nested_list(rest, value)
    end
  end

  defp shapes_compatible?(actual, expected) do
    length(actual) == length(expected) and
      Enum.zip(actual, expected)
      |> Enum.all?(fn
        {_actual_dim, :any} -> true
        {actual_dim, expected_dim} -> actual_dim == expected_dim
      end)
  end
end
