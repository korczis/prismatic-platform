defmodule Sparkline.Perimeter.Monitoring.Performance.BloomFilter do
  @moduledoc """
  Space-efficient probabilistic data structure for rapid change pre-filtering.

  Implements a Bloom filter with configurable size and error rate for
  fast membership testing with minimal memory overhead.

  ## Features
  - O(1) membership testing
  - Configurable false positive rate
  - Memory-efficient for large datasets
  - Support for millions of elements
  """

  import Bitwise

  defstruct [:bit_array, :size, :hash_count, :element_count, :error_rate]

  @doc """
  Creates a new Bloom filter with specified size and error rate.

  ## Parameters
  - size: Expected number of elements
  - error_rate: Desired false positive rate (default 0.001)

  ## Examples
      iex> filter = BloomFilter.new(10_000, 0.001)
      %BloomFilter{size: 143776, hash_count: 10}
  """
  def new(expected_elements, error_rate \\ 0.001) do
    # Calculate optimal filter size
    m = optimal_size(expected_elements, error_rate)

    # Calculate optimal number of hash functions
    k = optimal_hash_count(m, expected_elements)

    # Initialize bit array using atomics for thread-safety
    bit_array = :atomics.new(div(m, 64) + 1, signed: false)

    %__MODULE__{
      bit_array: bit_array,
      size: m,
      hash_count: k,
      element_count: 0,
      error_rate: error_rate
    }
  end

  @doc """
  Adds an element to the Bloom filter.

  ## Examples
      iex> filter = BloomFilter.new(1000)
      iex> BloomFilter.add(filter, "test_element")
      %BloomFilter{element_count: 1}
  """
  def add(%__MODULE__{} = filter, element) do
    hashes = generate_hashes(element, filter.hash_count, filter.size)

    Enum.each(hashes, fn hash_pos ->
      set_bit(filter.bit_array, hash_pos)
    end)

    %{filter | element_count: filter.element_count + 1}
  end

  @doc """
  Adds multiple elements to the filter.
  """
  def add_many(%__MODULE__{} = filter, elements) when is_list(elements) do
    Enum.reduce(elements, filter, &add(&2, &1))
  end

  @doc """
  Tests if an element might be in the set.

  Returns true if the element might be present (with false positive probability),
  false if the element is definitely not present.

  ## Examples
      iex> filter = BloomFilter.new(1000) |> BloomFilter.add("test")
      iex> BloomFilter.member?(filter, "test")
      true
      iex> BloomFilter.member?(filter, "not_added")
      false
  """
  def member?(%__MODULE__{} = filter, element) do
    hashes = generate_hashes(element, filter.hash_count, filter.size)

    Enum.all?(hashes, fn hash_pos ->
      get_bit(filter.bit_array, hash_pos)
    end)
  end

  @doc """
  Returns the current capacity utilization of the filter.
  """
  def capacity(%__MODULE__{} = filter) do
    %{
      elements: filter.element_count,
      size_bits: filter.size,
      size_bytes: div(filter.size, 8),
      hash_functions: filter.hash_count,
      error_rate: filter.error_rate,
      saturation: calculate_saturation(filter)
    }
  end

  @doc """
  Estimates the current false positive probability based on actual usage.
  """
  def current_error_rate(%__MODULE__{} = filter) do
    if filter.element_count == 0 do
      0.0
    else
      k = filter.hash_count
      n = filter.element_count
      m = filter.size

      # Formula: (1 - e^(-kn/m))^k
      :math.pow(1 - :math.exp(-k * n / m), k)
    end
  end

  @doc """
  Merges two Bloom filters.
  Both filters must have the same size and hash count.
  """
  def merge(
        %__MODULE__{size: s1, hash_count: k1} = filter1,
        %__MODULE__{size: s2, hash_count: k2} = filter2
      ) do
    if s1 != s2 or k1 != k2 do
      {:error, :incompatible_filters}
    else
      # Create new filter with merged bit arrays
      merged = new(filter1.element_count + filter2.element_count, filter1.error_rate)

      # Merge bit arrays using bitwise OR
      merged_array = merge_bit_arrays(filter1.bit_array, filter2.bit_array, s1)

      %{
        merged
        | bit_array: merged_array,
          element_count: filter1.element_count + filter2.element_count
      }
    end
  end

  @doc """
  Clears the Bloom filter.
  """
  def clear(%__MODULE__{} = filter) do
    new(filter.size, filter.error_rate)
  end

  @doc """
  Serializes the filter for storage or transmission.
  """
  def serialize(%__MODULE__{} = filter) do
    # Convert atomics array to binary
    array_size = :atomics.info(filter.bit_array).size

    binary_data =
      for i <- 1..array_size, into: <<>> do
        <<:atomics.get(filter.bit_array, i)::unsigned-64>>
      end

    %{
      version: 1,
      size: filter.size,
      hash_count: filter.hash_count,
      element_count: filter.element_count,
      error_rate: filter.error_rate,
      data: Base.encode64(binary_data)
    }
  end

  @doc """
  Deserializes a filter from storage.
  """
  def deserialize(data) do
    binary_data = Base.decode64!(data["data"] || Map.get(data, :data))
    size = data["size"] || Map.get(data, :size)
    hash_count = data["hash_count"] || Map.get(data, :hash_count)
    element_count = data["element_count"] || Map.get(data, :element_count)
    error_rate = data["error_rate"] || Map.get(data, :error_rate)

    # Recreate atomics array
    array_size = div(size, 64) + 1
    bit_array = :atomics.new(array_size, signed: false)

    # Restore data
    binary_data
    |> :erlang.binary_to_list()
    |> Enum.chunk_every(8)
    |> Enum.with_index(1)
    |> Enum.each(fn {bytes, idx} ->
      value = :erlang.list_to_integer(bytes, 256)
      :atomics.put(bit_array, idx, value)
    end)

    %__MODULE__{
      bit_array: bit_array,
      size: size,
      hash_count: hash_count,
      element_count: element_count,
      error_rate: error_rate
    }
  end

  # Private Functions

  defp optimal_size(n, p) do
    # Formula: m = -n * ln(p) / (ln(2)^2)
    m = -n * :math.log(p) / (:math.log(2) * :math.log(2))
    round(m)
  end

  defp optimal_hash_count(m, n) do
    # Formula: k = (m/n) * ln(2)
    k = m / n * :math.log(2)
    max(1, round(k))
  end

  defp generate_hashes(element, count, size) do
    # Use double hashing technique for efficiency
    data = :erlang.term_to_binary(element)

    # Generate two independent hash values
    hash1 = :erlang.phash2(data, size)

    hash2 =
      :crypto.hash(:sha256, data)
      |> :erlang.binary_to_list()
      |> Enum.take(8)
      |> :erlang.list_to_integer(256)
      |> rem(size)

    # Generate k hash values using double hashing
    for i <- 0..(count - 1) do
      rem(hash1 + i * hash2, size)
    end
  end

  defp set_bit(bit_array, position) do
    # Calculate which 64-bit word and bit within that word
    word_idx = div(position, 64) + 1
    bit_idx = rem(position, 64)

    # Read current value, set bit, write back
    current = :atomics.get(bit_array, word_idx)
    updated = bor(current, bsl(1, bit_idx))
    :atomics.put(bit_array, word_idx, updated)
  end

  defp get_bit(bit_array, position) do
    word_idx = div(position, 64) + 1
    bit_idx = rem(position, 64)

    current = :atomics.get(bit_array, word_idx)
    band(current, bsl(1, bit_idx)) != 0
  end

  defp merge_bit_arrays(array1, array2, _size) do
    array_size = :atomics.info(array1).size
    merged = :atomics.new(array_size, signed: false)

    for i <- 1..array_size do
      val1 = :atomics.get(array1, i)
      val2 = :atomics.get(array2, i)
      :atomics.put(merged, i, bor(val1, val2))
    end

    merged
  end

  defp calculate_saturation(%__MODULE__{} = filter) do
    # Estimate bit saturation by sampling
    sample_size = min(1000, filter.size)

    set_bits =
      Enum.count(0..(sample_size - 1), fn pos ->
        get_bit(filter.bit_array, pos)
      end)

    saturation = set_bits / sample_size * 100
    Float.round(saturation, 2)
  end
end
