defmodule PrismaticTest.PropertyGenerators do
  @moduledoc """
  Property-based test data generators using StreamData.

  Provides generators for creating random but valid test data for storage
  adapter property-based testing. These generators ensure comprehensive
  coverage of edge cases and data patterns.

  ## Usage

      use ExUnit.Case
      use ExUnitProperties
      import PrismaticTest.PropertyGenerators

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
  Generates query specifications for Queryable trait testing.

  Generates various query types:
  - Simple field match
  - Range queries
  - Multiple conditions
  - Complex filters

  ## Examples

      iex> query_gen = query_spec()
      iex> Enum.take(query_gen, 2)
      [{:filter, [{"age", 25}]}, {:range, {"created_at", 1000, 2000}}]
  """
  @spec query_spec() :: StreamData.t(term())
  def query_spec do
    frequency([
      {3, simple_filter()},
      {2, range_filter()},
      {2, multiple_filters()},
      {1, complex_filter()}
    ])
  end

  @doc """
  Generates search query strings for search adapters.

  Creates realistic search queries with various patterns:
  - Single words
  - Multi-word phrases
  - Quoted phrases
  - Boolean operators
  - Wildcards

  ## Examples

      iex> search_gen = search_query()
      iex> Enum.take(search_gen, 3)
      ["blue widget", "\"exact phrase\"", "product AND available"]
  """
  @spec search_query() :: StreamData.t(String.t())
  def search_query do
    frequency([
      {4, single_word_query()},
      {3, multi_word_query()},
      {2, quoted_phrase_query()},
      {1, boolean_query()},
      {1, wildcard_query()}
    ])
  end

  @doc """
  Generates graph nodes for graph database testing.

  ## Examples

      iex> node_gen = graph_node()
      iex> node = Enum.at(node_gen, 0)
      iex> Map.has_key?(node, :label) and Map.has_key?(node, :properties)
      true
  """
  @spec graph_node() :: StreamData.t(map())
  def graph_node do
    fixed_map(%{
      label: node_label(),
      properties: node_properties()
    })
  end

  @doc """
  Generates graph relationships for graph database testing.

  ## Examples

      iex> rel_gen = graph_relationship()
      iex> rel = Enum.at(rel_gen, 0)
      iex> Map.has_key?(rel, :type) and Map.has_key?(rel, :properties)
      true
  """
  @spec graph_relationship() :: StreamData.t(map())
  def graph_relationship do
    fixed_map(%{
      type: relationship_type(),
      properties: relationship_properties()
    })
  end

  @doc """
  Generates edge cases for robust testing.

  Creates values that commonly cause bugs:
  - Empty strings
  - Very long strings
  - Special characters
  - Unicode
  - Boundary values
  - nil/null

  ## Examples

      iex> edge_gen = edge_case_value()
      iex> Enum.take(edge_gen, 5)
      ["", "ąśźéñ", String.duplicate("a", 10000), nil, 0]
  """
  @spec edge_case_value() :: StreamData.t(term())
  def edge_case_value do
    one_of([
      # Empty string
      constant(""),
      # Very long string
      constant(String.duplicate("a", 10_000)),
      # Unicode
      constant("ąśźéñ中文🚀"),
      # nil
      constant(nil),
      # Zero
      constant(0),
      # Negative
      constant(-1),
      # Large number
      constant(9_999_999_999),
      # Whitespace
      constant("\n\r\t"),
      # SQL injection-like
      constant("' OR '1'='1"),
      # XSS-like
      constant("<script>alert('xss')</script>"),
      # Moderately long
      constant(String.duplicate("x", 1000))
    ])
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

  defp map_value do
    fixed_map(%{
      name: string(:alphanumeric, min_length: 1, max_length: 30),
      age: integer(0..120),
      active: boolean(),
      tags: list_of(string(:alphanumeric, max_length: 20), max_length: 5)
    })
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

  defp list_value do
    list_of(one_of([string(:alphanumeric), integer()]), max_length: 20)
  end

  defp simple_filter do
    bind(string(:alphanumeric, min_length: 1, max_length: 20), fn field ->
      bind(one_of([string(:alphanumeric), integer()]), fn value ->
        constant({:filter, [{field, value}]})
      end)
    end)
  end

  defp range_filter do
    bind(string(:alphanumeric, min_length: 1, max_length: 20), fn field ->
      bind(integer(0..1000), fn min_val ->
        bind(integer(min_val..2000), fn max_val ->
          constant({:range, {field, min_val, max_val}})
        end)
      end)
    end)
  end

  defp multiple_filters do
    bind(list_of(simple_filter(), min_length: 2, max_length: 5), fn filters ->
      conditions = Enum.flat_map(filters, fn {:filter, conds} -> conds end)
      constant({:filter, conditions})
    end)
  end

  defp complex_filter do
    bind(
      list_of(one_of([simple_filter(), range_filter()]), min_length: 1, max_length: 3),
      fn filters ->
        constant({:complex, filters})
      end
    )
  end

  defp single_word_query do
    string(:alphanumeric, min_length: 3, max_length: 15)
  end

  defp multi_word_query do
    bind(
      list_of(string(:alphanumeric, min_length: 3, max_length: 10), min_length: 2, max_length: 5),
      fn words ->
        constant(Enum.join(words, " "))
      end
    )
  end

  defp quoted_phrase_query do
    bind(multi_word_query(), fn phrase ->
      constant("\"#{phrase}\"")
    end)
  end

  defp boolean_query do
    bind(list_of(string(:alphanumeric, min_length: 3, max_length: 10), length: 2), fn [
                                                                                        word1,
                                                                                        word2
                                                                                      ] ->
      operator = Enum.random(["AND", "OR", "NOT"])
      constant("#{word1} #{operator} #{word2}")
    end)
  end

  defp wildcard_query do
    bind(string(:alphanumeric, min_length: 2, max_length: 10), fn word ->
      pattern =
        Enum.random([
          "#{word}*",
          "*#{word}",
          "*#{word}*",
          "#{word}?"
        ])

      constant(pattern)
    end)
  end

  defp node_label do
    one_of([
      constant("Person"),
      constant("Company"),
      constant("Product"),
      constant("Location"),
      constant("Event")
    ])
  end

  defp node_properties do
    fixed_map(%{
      name: string(:alphanumeric, min_length: 1, max_length: 30),
      created_at: integer(1_000_000..2_000_000)
    })
  end

  defp relationship_type do
    one_of([
      constant("KNOWS"),
      constant("WORKS_AT"),
      constant("MANAGES"),
      constant("CREATED"),
      constant("LOCATED_IN")
    ])
  end

  defp relationship_properties do
    fixed_map(%{
      since: integer(2010..2023),
      strength: float(min: 0.0, max: 1.0)
    })
  end
end
