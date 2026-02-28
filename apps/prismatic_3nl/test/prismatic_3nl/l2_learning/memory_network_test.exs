defmodule Prismatic3NL.L2Learning.MemoryNetworkTest do
  use ExUnit.Case, async: false

  alias Prismatic3NL.L2Learning.MemoryNetwork

  setup do
    # Ensure the process is running (may be started by Application supervisor)
    ensure_started(MemoryNetwork)

    :ok
  end

  defp ensure_started(module) do
    case Process.whereis(module) do
      nil -> start_supervised!({module, []})
      _pid -> :ok
    end
  end

  describe "remember/4" do
    test "stores value in memory" do
      :ok = MemoryNetwork.remember("ctx_1", :key1, "value1")
      {:ok, value} = MemoryNetwork.get("ctx_1", :key1)

      assert value == "value1"
    end

    test "stores with TTL" do
      :ok = MemoryNetwork.remember("ctx_2", :temp_key, "temp_value", ttl: 3600)
      {:ok, value} = MemoryNetwork.get("ctx_2", :temp_key)

      assert value == "temp_value"
    end

    test "overwrites existing key" do
      :ok = MemoryNetwork.remember("ctx_3", :key, "first")
      :ok = MemoryNetwork.remember("ctx_3", :key, "second")

      {:ok, value} = MemoryNetwork.get("ctx_3", :key)
      assert value == "second"
    end
  end

  describe "recall/2" do
    test "recalls with attention weights" do
      :ok = MemoryNetwork.remember("ctx_4", :item1, "apple")
      :ok = MemoryNetwork.remember("ctx_4", :item2, "banana")
      :ok = MemoryNetwork.remember("ctx_4", :item3, "cherry")

      {:ok, value, attention} = MemoryNetwork.recall("ctx_4", "fruit")

      assert value != nil
      assert is_map(attention)
      assert Map.has_key?(attention, :weights)
    end

    test "returns not_found for empty context" do
      {:error, :not_found} = MemoryNetwork.recall("nonexistent", "query")
    end
  end

  describe "get/2" do
    test "gets specific key" do
      :ok = MemoryNetwork.remember("ctx_5", :specific, %{data: "test"})

      {:ok, value} = MemoryNetwork.get("ctx_5", :specific)
      assert value == %{data: "test"}
    end

    test "returns not_found for missing key" do
      :ok = MemoryNetwork.remember("ctx_6", :exists, "value")

      {:error, :not_found} = MemoryNetwork.get("ctx_6", :missing)
    end
  end

  describe "forget/1 and forget/2" do
    test "forgets entire context" do
      :ok = MemoryNetwork.remember("ctx_7", :a, 1)
      :ok = MemoryNetwork.remember("ctx_7", :b, 2)

      :ok = MemoryNetwork.forget("ctx_7")

      {:error, :not_found} = MemoryNetwork.get("ctx_7", :a)
      {:error, :not_found} = MemoryNetwork.get("ctx_7", :b)
    end

    test "forgets specific key" do
      :ok = MemoryNetwork.remember("ctx_8", :keep, "kept")
      :ok = MemoryNetwork.remember("ctx_8", :delete, "deleted")

      :ok = MemoryNetwork.forget("ctx_8", :delete)

      {:ok, value} = MemoryNetwork.get("ctx_8", :keep)
      assert value == "kept"

      {:error, :not_found} = MemoryNetwork.get("ctx_8", :delete)
    end
  end

  describe "list_keys/1" do
    test "lists all keys in context" do
      :ok = MemoryNetwork.remember("ctx_9", :key1, "val1")
      :ok = MemoryNetwork.remember("ctx_9", :key2, "val2")
      :ok = MemoryNetwork.remember("ctx_9", :key3, "val3")

      {:ok, keys} = MemoryNetwork.list_keys("ctx_9")

      assert length(keys) == 3
      assert :key1 in keys
      assert :key2 in keys
      assert :key3 in keys
    end

    test "returns not_found for nonexistent context" do
      {:error, :not_found} = MemoryNetwork.list_keys("nonexistent")
    end
  end

  describe "memory_stats/1" do
    test "returns memory statistics" do
      :ok = MemoryNetwork.remember("ctx_10", :a, 1)
      :ok = MemoryNetwork.remember("ctx_10", :b, 2)

      # Access some entries
      {:ok, _} = MemoryNetwork.get("ctx_10", :a)
      {:ok, _} = MemoryNetwork.get("ctx_10", :a)

      {:ok, stats} = MemoryNetwork.memory_stats("ctx_10")

      assert stats.entry_count == 2
      assert stats.total_access_count >= 2
    end
  end

  describe "attend/4" do
    test "computes attention" do
      query = Nx.tensor([[1.0, 0.0, 0.0]])
      keys = Nx.tensor([[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]])
      values = Nx.tensor([[1.0, 0.0], [0.0, 1.0], [0.5, 0.5]])

      {:ok, output} = MemoryNetwork.attend(query, keys, values)

      assert is_struct(output, Nx.Tensor)
    end
  end

  describe "info/0" do
    test "returns memory network info" do
      info = MemoryNetwork.info()

      assert is_map(info)
      assert Map.has_key?(info, :context_count)
      assert Map.has_key?(info, :total_entries)
      assert Map.has_key?(info, :config)
    end
  end
end
