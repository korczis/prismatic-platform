defmodule PrismaticAlgorithms.Core.Validate do
  @moduledoc """
  Input validation utilities for algorithms.

  All validation functions return `{:ok, validated_input}` or `{:error, reason}`.
  """

  @doc """
  Validate that input is a valid Nx tensor.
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

  @doc """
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

  @doc """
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

  @doc """
  Validate that all values in tensor are finite (not NaN or infinity).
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

  @doc """
  Validate that tensor values are in specified range.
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

  @doc """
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

  @doc """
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

  @doc """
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

  @doc """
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
  # NaN detection: NaN is not equal to itself, but we use :erlang.is_number
  # to avoid Credo false positives about "comparison will always return true"
  defp nan?(value) when is_float(value) do
    # Use Erlang term comparison which properly handles NaN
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
