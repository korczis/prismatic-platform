defmodule PrismaticStorageCore.PropertyGenerators do
  @moduledoc """
  Property-based test data generators using StreamData.

  Provides generators for creating random but valid test data for storage
  adapter property-based testing. These generators ensure comprehensive
  coverage of edge cases and data patterns.

  ## Usage

      use ExUnit.Case
      use ExUnitProperties
      import PrismaticStorageCore.PropertyGenerators

      property "adapter preserves data" do
        check all key <- storage_key(),
                  value <- storage_value() do
          adapter = create_adapter()
          :ok = adapter.put(key, value)
          assert {:ok, ^value} = adapter.get(key)
        end
      end
  """

  import StreamData

  @doc """
  Generates valid storage keys.

  Keys are non-empty strings with various patterns including:
  - Simple alphanumeric
  - Namespaced (with colons)
  - UUIDs
  - Numeric IDs
  - Special characters

  ## Examples

      iex> key_gen = storage_key()
      iex> Enum.take(key_gen, 3)
      ["user:123", "product_abc", "uuid-550e8400-e29b-41d4-a716-446655440000"]
  """
  @spec storage_key() :: StreamData.t(String.t())
  def storage_key do
    frequency([
      {3, simple_key()},
      {2, namespaced_key()},
      {2, uuid_key()},
      {1, numeric_key()},
      {1, complex_key()}
    ])
  end

  @doc """
  Generates valid storage values.

  Values can be:
  - Strings (various lengths and patterns)
  - Numbers (integers, floats)
  - Booleans
  - Maps (nested structures)
  - Lists
  - nil

  ## Examples

      iex> value_gen = storage_value()
      iex> Enum.take(value_gen, 2)
      ["test_value", %{name: "Alice", age: 30}]
  """
  @spec storage_value() :: StreamData.t(term())
  def storage_value do
    frequency([
      {3, string_value()},
      {2, map_value()},
      {2, integer_value()},
      {1, float_value()},
      {1, boolean()},
      {1, list_value()},
      {1, constant(nil)}
    ])
  end

  @doc """
  Generates batches of key-value pairs.

  ## Options

    * `:min_size` - Minimum batch size (default: 1)
    * `:max_size` - Maximum batch size (default: 100)

  ## Examples

      iex> batch_gen = storage_batch(min_size: 5, max_size: 10)
      iex> batch = Enum.at(batch_gen, 0)
      iex> length(batch) >= 5 and length(batch) <= 10
      true
  """
  @spec storage_batch(keyword()) :: StreamData.t([{String.t(), term()}])
  def storage_batch(opts \\ []) do
    min_size = Keyword.get(opts, :min_size, 1)
    max_size = Keyword.get(opts, :max_size, 100)

    integer(min_size..max_size)
    |> bind(fn size ->
      list_of({storage_key(), storage_value()}, length: size)
      # Ensure unique keys
      |> map(&Enum.uniq_by(&1, fn {k, _v} -> k end))
    end)
  end

  @doc """
  Generates map value for testing complex data structures.
  """
  @spec map_value() :: StreamData.t(map())
  def map_value do
    fixed_map(%{
      name: string(:alphanumeric, min_length: 1, max_length: 30),
      age: integer(0..120),
      active: boolean(),
      tags: list_of(string(:alphanumeric, max_length: 20), max_length: 5)
    })
  end

  @doc """
  Generates list value for testing list preservation.
  """
  @spec list_value() :: StreamData.t(list())
  def list_value do
    list_of(one_of([string(:alphanumeric), integer()]), max_length: 20)
  end

  # Private generators

  defp simple_key do
    string(:alphanumeric, min_length: 1, max_length: 50)
  end

  defp namespaced_key do
    bind(string(:alphanumeric, min_length: 1, max_length: 20), fn namespace ->
      bind(string(:alphanumeric, min_length: 1, max_length: 20), fn id ->
        constant("#{namespace}:#{id}")
      end)
    end)
  end

  defp uuid_key do
    bind(integer(0..0xFFFFFFFF), fn _ ->
      uuid =
        Enum.join(
          [
            random_hex(8),
            random_hex(4),
            random_hex(4),
            random_hex(4),
            random_hex(12)
          ],
          "-"
        )

      constant("uuid-#{uuid}")
    end)
  end

  defp random_hex(length) do
    length
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
    |> binary_part(0, length)
  end

  defp numeric_key do
    bind(positive_integer(), fn n ->
      constant("id_#{n}")
    end)
  end

  defp complex_key do
    bind(
      list_of(string(:alphanumeric, min_length: 1, max_length: 10), min_length: 2, max_length: 5),
      fn parts ->
        constant(Enum.join(parts, ":"))
      end
    )
  end

  defp string_value do
    one_of([
      string(:printable, max_length: 100),
      string(:alphanumeric, max_length: 50),
      constant(""),
      string(:utf8, max_length: 30)
    ])
  end

  defp integer_value do
    integer(-1_000_000..1_000_000)
  end

  defp float_value do
    bind(integer(-1000..1000), fn int_part ->
      bind(integer(0..999), fn frac_part ->
        constant(int_part + frac_part / 1000.0)
      end)
    end)
  end
end
