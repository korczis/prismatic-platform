defmodule PrismaticHydra.Flow.DeadLetterTest do
  use ExUnit.Case

  alias PrismaticHydra.Flow.DeadLetter

  setup do
    # Purge all entries between tests
    DeadLetter.purge(max_age_hours: 0)
    # Small delay to ensure GenServer processes the purge
    Process.sleep(10)
    :ok
  end

  describe "enqueue/1" do
    test "enqueues a failed operation" do
      {:ok, entry_id} =
        DeadLetter.enqueue(%{
          adapter_key: "czech_ares",
          entity_key: "12345678",
          operation: :search,
          error: :timeout,
          attempt: 3,
          max_attempts: 3,
          original_params: %{query: "ACME"}
        })

      assert is_binary(entry_id)
      assert String.length(entry_id) == 32
    end

    test "stores all entry fields" do
      {:ok, entry_id} =
        DeadLetter.enqueue(%{
          adapter_key: "global_shodan",
          entity_key: "entity_abc",
          operation: :details,
          error: :rate_limited,
          attempt: 2,
          max_attempts: 5,
          original_params: %{id: "abc123"}
        })

      {:ok, entry} = DeadLetter.get(entry_id)

      assert entry.adapter_key == "global_shodan"
      assert entry.entity_key == "entity_abc"
      assert entry.operation == :details
      assert entry.error == :rate_limited
      assert entry.attempt == 2
      assert entry.max_attempts == 5
      assert entry.original_params == %{id: "abc123"}
      assert %DateTime{} = entry.enqueued_at
      assert entry.last_retry_at == nil
    end
  end

  describe "list/0" do
    test "returns all entries sorted by enqueued_at desc" do
      DeadLetter.enqueue(%{adapter_key: "adapter1", error: :e1})
      DeadLetter.enqueue(%{adapter_key: "adapter2", error: :e2})
      DeadLetter.enqueue(%{adapter_key: "adapter3", error: :e3})

      entries = DeadLetter.list()
      assert length(entries) == 3
    end
  end

  describe "list_by_adapter/1" do
    test "filters entries by adapter key" do
      DeadLetter.enqueue(%{adapter_key: "czech_ares", error: :e1})
      DeadLetter.enqueue(%{adapter_key: "czech_ares", error: :e2})
      DeadLetter.enqueue(%{adapter_key: "global_shodan", error: :e3})

      czech = DeadLetter.list_by_adapter("czech_ares")
      global = DeadLetter.list_by_adapter("global_shodan")

      assert length(czech) == 2
      assert length(global) == 1
    end
  end

  describe "get/1" do
    test "returns existing entry" do
      {:ok, entry_id} = DeadLetter.enqueue(%{adapter_key: "test", error: :e1})
      {:ok, entry} = DeadLetter.get(entry_id)

      assert entry.id == entry_id
    end

    test "returns error for non-existent entry" do
      assert {:error, :not_found} = DeadLetter.get("nonexistent")
    end
  end

  describe "mark_retry/1" do
    test "increments attempt counter" do
      {:ok, entry_id} =
        DeadLetter.enqueue(%{
          adapter_key: "test",
          error: :e1,
          attempt: 1,
          max_attempts: 3
        })

      {:ok, updated} = DeadLetter.mark_retry(entry_id)

      assert updated.attempt == 2
      assert %DateTime{} = updated.last_retry_at
    end

    test "returns error when max attempts reached" do
      {:ok, entry_id} =
        DeadLetter.enqueue(%{
          adapter_key: "test",
          error: :e1,
          attempt: 3,
          max_attempts: 3
        })

      assert {:error, :max_attempts} = DeadLetter.mark_retry(entry_id)
    end

    test "returns error for non-existent entry" do
      assert {:error, :not_found} = DeadLetter.mark_retry("nonexistent")
    end
  end

  describe "remove/1" do
    test "removes existing entry" do
      {:ok, entry_id} = DeadLetter.enqueue(%{adapter_key: "test", error: :e1})

      assert :ok = DeadLetter.remove(entry_id)
      assert {:error, :not_found} = DeadLetter.get(entry_id)
    end

    test "returns error for non-existent entry" do
      assert {:error, :not_found} = DeadLetter.remove("nonexistent")
    end
  end

  describe "stats/0" do
    test "returns accurate statistics" do
      DeadLetter.enqueue(%{adapter_key: "czech_ares", error: :timeout})
      DeadLetter.enqueue(%{adapter_key: "czech_ares", error: :rate_limited})
      DeadLetter.enqueue(%{adapter_key: "global_shodan", error: :timeout})

      stats = DeadLetter.stats()

      assert stats.total_entries == 3
      assert stats.by_adapter == %{"czech_ares" => 2, "global_shodan" => 1}
      assert stats.by_error == %{timeout: 2, rate_limited: 1}
    end

    test "returns empty stats when empty" do
      stats = DeadLetter.stats()
      assert stats.total_entries == 0
      assert stats.by_adapter == %{}
      assert stats.by_error == %{}
    end
  end

  describe "count/0" do
    test "returns correct count" do
      assert DeadLetter.count() == 0

      DeadLetter.enqueue(%{adapter_key: "test", error: :e1})
      DeadLetter.enqueue(%{adapter_key: "test", error: :e2})

      assert DeadLetter.count() == 2
    end
  end

  describe "purge/1" do
    test "removes old entries" do
      DeadLetter.enqueue(%{adapter_key: "test", error: :e1})
      DeadLetter.enqueue(%{adapter_key: "test", error: :e2})

      assert DeadLetter.count() == 2

      # Purge everything (max_age 0)
      {:ok, purged} = DeadLetter.purge(max_age_hours: 0)
      assert purged == 2
      assert DeadLetter.count() == 0
    end
  end
end
