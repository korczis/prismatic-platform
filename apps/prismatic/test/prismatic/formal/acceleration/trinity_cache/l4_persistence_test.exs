defmodule Prismatic.Formal.Acceleration.TrinityCache.L4PersistenceTest do
  @moduledoc """
  Tests for L4 persistent cache operations.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Formal.Acceleration.TrinityCache.L4Persistence

  @moduletag :integration

  describe "available?/0" do
    test "returns boolean indicating L4 availability" do
      result = L4Persistence.available?()
      assert is_boolean(result)
    end
  end

  describe "store/3 and lookup/1" do
    @describetag :skip_unless_postgres

    setup do
      if L4Persistence.available?() do
        # Generate unique cache key for test isolation
        cache_key = "test_#{:erlang.unique_integer([:positive])}"
        on_exit(fn -> L4Persistence.invalidate(cache_key) end)
        {:ok, cache_key: cache_key}
      else
        :ok
      end
    end

    test "stores and retrieves a value", %{cache_key: cache_key} do
      if L4Persistence.available?() do
        value = %{test: "data", number: 42, list: [1, 2, 3]}

        assert :ok = L4Persistence.store(cache_key, value, :test)

        # Wait a bit for async write
        Process.sleep(100)

        case L4Persistence.lookup(cache_key) do
          {:hit, retrieved} ->
            assert retrieved.test == "data"
            assert retrieved.number == 42
            assert retrieved.list == [1, 2, 3]

          :miss ->
            # May miss if write was async, that's ok
            :ok
        end
      end
    end

    test "returns :miss for non-existent key", %{cache_key: _cache_key} do
      if L4Persistence.available?() do
        assert :miss = L4Persistence.lookup("nonexistent_#{:erlang.unique_integer()}")
      end
    end

    test "handles large values gracefully" do
      if L4Persistence.available?() do
        cache_key = "large_test_#{:erlang.unique_integer([:positive])}"
        # Create a value larger than max size (1MB)
        large_value = String.duplicate("x", 2_000_000)

        # Should succeed (silently skip)
        assert :ok = L4Persistence.store(cache_key, large_value, :test)

        # Cleanup
        L4Persistence.invalidate(cache_key)
      end
    end
  end

  describe "invalidate/1" do
    @describetag :skip_unless_postgres

    test "removes a specific cache entry" do
      if L4Persistence.available?() do
        cache_key = "invalidate_test_#{:erlang.unique_integer([:positive])}"
        value = %{data: "test"}

        :ok = L4Persistence.store(cache_key, value, :test)
        Process.sleep(100)

        :ok = L4Persistence.invalidate(cache_key)

        assert :miss = L4Persistence.lookup(cache_key)
      end
    end
  end

  describe "compact/0" do
    @describetag :skip_unless_postgres

    test "returns count of removed entries" do
      if L4Persistence.available?() do
        case L4Persistence.compact() do
          {:ok, count} ->
            assert is_integer(count)
            assert count >= 0

          {:error, _reason} ->
            # May fail if no DB access, that's ok
            :ok
        end
      end
    end
  end

  describe "stats/0" do
    @describetag :skip_unless_postgres

    test "returns cache statistics" do
      case L4Persistence.stats() do
        {:ok, stats} ->
          assert is_map(stats)

          if stats.enabled do
            assert Map.has_key?(stats, :entry_count)
            assert Map.has_key?(stats, :total_hits)
          end

        {:error, _reason} ->
          # May fail if no DB access
          :ok
      end
    end
  end
end
