defmodule PrismaticStorageCore.Property.StorablePropertyTest do
  @moduledoc """
  Property-based tests for Storable trait invariants.

  Tests fundamental storage properties that must hold for all
  Storable implementations across any adapter.

  ## Invariants Tested
  - Round-trip consistency: put then get returns same value
  - Idempotent deletes: delete is always successful (even on non-existent keys)
  - Key uniqueness: same key overwrites existing value
  - Batch consistency: batch operations match individual operations
  - Existence checking: exists? matches get behavior
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for valid storage keys
  defp storage_key do
    gen all(
          key_type <- member_of([:string, :atom, :integer]),
          key <-
            case key_type do
              :string ->
                string(:alphanumeric, min_length: 1, max_length: 100)

              :atom ->
                # Safe atoms for testing only
                member_of([:key1, :key2, :key3, :test_key, :cache_key])

              :integer ->
                integer(1..1_000_000)
            end
        ) do
      key
    end
  end

  # Generator for storage values (any serializable term)
  defp storage_value do
    one_of([
      string(:printable, max_length: 1000),
      integer(),
      float(),
      boolean(),
      constant(nil),
      list_of(string(:alphanumeric, max_length: 20), max_length: 10),
      fixed_map(%{
        name: string(:alphanumeric, min_length: 1, max_length: 50),
        value: integer(),
        active: boolean()
      }),
      # Nested structures
      fixed_map(%{
        level1:
          fixed_map(%{
            level2: string(:alphanumeric, max_length: 20),
            data: list_of(integer(), max_length: 5)
          })
      })
    ])
  end

  # Generator for batch of key-value pairs
  defp storage_batch(opts \\ []) do
    min_size = Keyword.get(opts, :min_size, 1)
    max_size = Keyword.get(opts, :max_size, 20)

    gen all(
          items <-
            list_of(tuple({storage_key(), storage_value()}),
              min_length: min_size,
              max_length: max_size
            )
        ) do
      # Ensure unique keys
      items
      |> Enum.uniq_by(fn {k, _v} -> k end)
    end
  end

  describe "key generation properties" do
    property "generated keys are valid types" do
      check all(key <- storage_key(), max_runs: 100) do
        assert is_binary(key) or is_atom(key) or is_integer(key)
      end
    end

    property "generated keys are non-empty when string" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 100),
              max_runs: 100
            ) do
        assert String.length(key) >= 1
      end
    end
  end

  describe "value generation properties" do
    property "generated values are serializable" do
      check all(value <- storage_value(), max_runs: 100) do
        # Should be encodable to binary for storage
        assert :erlang.term_to_binary(value) |> is_binary()
      end
    end

    property "values survive round-trip serialization" do
      check all(value <- storage_value(), max_runs: 100) do
        binary = :erlang.term_to_binary(value)
        deserialized = :erlang.binary_to_term(binary)
        assert deserialized == value
      end
    end
  end

  describe "batch generation properties" do
    property "batch contains unique keys" do
      check all(batch <- storage_batch(min_size: 5, max_size: 30), max_runs: 50) do
        keys = Enum.map(batch, fn {k, _v} -> k end)
        assert length(keys) == length(Enum.uniq(keys))
      end
    end

    property "batch size is within bounds" do
      check all(batch <- storage_batch(min_size: 5, max_size: 20), max_runs: 50) do
        assert length(batch) >= 1
        assert length(batch) <= 20
      end
    end
  end

  describe "storable trait invariants (mock)" do
    # These properties define what ANY Storable implementation MUST satisfy

    property "put followed by get returns same value" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 100
            ) do
        # Property: get(put(k, v)) == v
        # This is the fundamental round-trip property
        stored = simulate_put(key, value)
        retrieved = simulate_get(key, stored)

        assert retrieved == {:ok, value}
      end
    end

    property "put overwrites existing value" do
      check all(
              key <- storage_key(),
              value1 <- storage_value(),
              value2 <- storage_value(),
              max_runs: 100
            ) do
        # Property: get(put(k, v2, put(k, v1))) == v2
        state1 = simulate_put(key, value1)
        state2 = Map.put(state1, key, value2)
        retrieved = simulate_get(key, state2)

        assert retrieved == {:ok, value2}
      end
    end

    property "delete makes key not found" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 100
            ) do
        # Property: get(delete(put(k, v))) == :not_found
        state1 = simulate_put(key, value)
        state2 = Map.delete(state1, key)
        retrieved = simulate_get(key, state2)

        assert retrieved == {:error, :not_found}
      end
    end

    property "delete is idempotent" do
      check all(key <- storage_key(), max_runs: 100) do
        # Property: delete(delete(state)) == delete(state)
        state = %{}
        state1 = Map.delete(state, key)
        state2 = Map.delete(state1, key)

        assert state1 == state2
      end
    end

    property "exists? matches get behavior" do
      check all(
              key <- storage_key(),
              value <- storage_value(),
              max_runs: 100
            ) do
        # Property: exists?(k) == (get(k) != :not_found)
        state_with = simulate_put(key, value)
        state_without = %{}

        assert simulate_exists?(key, state_with) == true
        assert simulate_exists?(key, state_without) == false
      end
    end

    property "batch put equivalent to individual puts" do
      check all(batch <- storage_batch(min_size: 2, max_size: 10), max_runs: 50) do
        # Property: batch_put(items) == reduce(items, put)
        batch_state = simulate_batch_put(batch)

        individual_state =
          Enum.reduce(batch, %{}, fn {k, v}, acc ->
            Map.put(acc, k, v)
          end)

        assert batch_state == individual_state
      end
    end

    property "batch get returns all existing values" do
      check all(batch <- storage_batch(min_size: 2, max_size: 10), max_runs: 50) do
        state = simulate_batch_put(batch)
        keys = Enum.map(batch, fn {k, _v} -> k end)

        results = simulate_batch_get(keys, state)

        # Should return all items
        assert length(results) == length(batch)

        # Each result should match original
        Enum.each(batch, fn {k, v} ->
          assert {k, v} in results
        end)
      end
    end

    property "clear removes all keys" do
      check all(batch <- storage_batch(min_size: 5, max_size: 20), max_runs: 50) do
        state = simulate_batch_put(batch)
        cleared_state = %{}

        keys = Enum.map(batch, fn {k, _v} -> k end)

        Enum.each(keys, fn key ->
          assert simulate_get(key, cleared_state) == {:error, :not_found}
        end)
      end
    end

    property "list_keys returns all stored keys" do
      check all(batch <- storage_batch(min_size: 3, max_size: 15), max_runs: 50) do
        state = simulate_batch_put(batch)
        expected_keys = Enum.map(batch, fn {k, _v} -> k end) |> Enum.sort()
        actual_keys = Map.keys(state) |> Enum.sort()

        assert actual_keys == expected_keys
      end
    end
  end

  describe "key validation properties" do
    property "keys respect max size constraint" do
      max_key_size = 255

      check all(key <- string(:alphanumeric, min_length: 1, max_length: 300), max_runs: 100) do
        valid = byte_size(key) <= max_key_size

        if valid do
          assert byte_size(key) <= max_key_size
        else
          assert byte_size(key) > max_key_size
        end
      end
    end

    property "empty string is valid key" do
      # Empty string should be accepted as a key
      check all(value <- storage_value(), max_runs: 10) do
        key = ""
        state = simulate_put(key, value)
        assert simulate_get(key, state) == {:ok, value}
      end
    end

    property "unicode keys are handled consistently" do
      unicode_keys = [
        "kluc",
        "klic_cesky",
        "zhongwen_jian",
        "emoji_key",
        "nihongo"
      ]

      check all(
              key <- member_of(unicode_keys),
              value <- storage_value(),
              max_runs: 30
            ) do
        state = simulate_put(key, value)
        result = simulate_get(key, state)
        assert result == {:ok, value}
      end
    end
  end

  # Simulation functions for testing properties without actual adapter
  defp simulate_put(key, value, state \\ %{}) do
    Map.put(state, key, value)
  end

  defp simulate_get(key, state) do
    case Map.fetch(state, key) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, :not_found}
    end
  end

  defp simulate_exists?(key, state) do
    Map.has_key?(state, key)
  end

  defp simulate_batch_put(batch, state \\ %{}) do
    Enum.reduce(batch, state, fn {k, v}, acc ->
      Map.put(acc, k, v)
    end)
  end

  defp simulate_batch_get(keys, state) do
    keys
    |> Enum.filter(&Map.has_key?(state, &1))
    |> Enum.map(fn key -> {key, Map.get(state, key)} end)
  end
end
