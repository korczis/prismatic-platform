defmodule PrismaticNabla.Core.BlackboardTest do
  @moduledoc """
  Tests for the Blackboard GenServer - shared cognitive workspace for NABLA-Infinity.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Core.Blackboard

  setup do
    # Start a new Blackboard for each test with a unique name
    name = :"blackboard_#{System.unique_integer([:positive])}"
    {:ok, pid} = Blackboard.start_link(name: name)
    %{blackboard: pid, name: name}
  end

  describe "start_link/1" do
    test "starts the GenServer with default options" do
      name = :"blackboard_start_test_#{System.unique_integer([:positive])}"
      assert {:ok, pid} = Blackboard.start_link(name: name)
      assert is_pid(pid)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with custom max_history option" do
      name = :"blackboard_history_test_#{System.unique_integer([:positive])}"
      assert {:ok, pid} = Blackboard.start_link(name: name, max_history: 100)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "allows multiple instances with different names" do
      name1 = :"blackboard_multi_1_#{System.unique_integer([:positive])}"
      name2 = :"blackboard_multi_2_#{System.unique_integer([:positive])}"

      assert {:ok, pid1} = Blackboard.start_link(name: name1)
      assert {:ok, pid2} = Blackboard.start_link(name: name2)

      assert pid1 != pid2
      assert Process.alive?(pid1)
      assert Process.alive?(pid2)

      GenServer.stop(pid1)
      GenServer.stop(pid2)
    end
  end

  describe "publish/5" do
    test "publishes an entry at a specific level", %{blackboard: bb} do
      {:ok, entry_id} = Blackboard.publish(bb, 1, :observation, %{data: "test"})

      assert is_binary(entry_id)
      assert String.starts_with?(entry_id, "bb-")
    end

    test "publishes entry with custom confidence", %{blackboard: bb} do
      {:ok, entry_id} = Blackboard.publish(bb, 2, :belief, %{content: "test"}, confidence: 0.8)

      entries = Blackboard.get_level_entries(bb, 2)
      entry = Enum.find(entries, &(&1.id == entry_id))

      assert entry.confidence == 0.8
    end

    test "publishes entry with custom metadata", %{blackboard: bb} do
      metadata = %{source: "test", priority: :high}
      {:ok, entry_id} = Blackboard.publish(bb, 3, :inference, %{}, metadata: metadata)

      entries = Blackboard.get_level_entries(bb, 3)
      entry = Enum.find(entries, &(&1.id == entry_id))

      assert entry.metadata == metadata
    end

    test "publishes to infinity level", %{blackboard: bb} do
      {:ok, entry_id} = Blackboard.publish(bb, :infinity, :convergence, %{result: :stable})

      entries = Blackboard.get_level_entries(bb, :infinity)
      assert length(entries) == 1
      assert hd(entries).id == entry_id
    end

    test "increments entry count on publish", %{blackboard: bb} do
      stats_before = Blackboard.stats(bb)
      assert stats_before.entry_count == 0

      {:ok, _} = Blackboard.publish(bb, 1, :test, %{})
      {:ok, _} = Blackboard.publish(bb, 2, :test, %{})

      stats_after = Blackboard.stats(bb)
      assert stats_after.entry_count == 2
    end
  end

  describe "publish_belief/2" do
    test "publishes a belief directly", %{blackboard: bb} do
      belief = %{
        id: "belief-test-123",
        level: 2,
        confidence: 0.9,
        timestamp: DateTime.utc_now(),
        metadata: %{source: :test}
      }

      {:ok, entry_id} = Blackboard.publish_belief(bb, belief)

      assert entry_id == "belief-test-123"
    end

    test "stores belief content in entry", %{blackboard: bb} do
      belief = %{
        id: "belief-content-test",
        level: 3,
        confidence: 0.75,
        timestamp: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _} = Blackboard.publish_belief(bb, belief)

      entries = Blackboard.get_level_entries(bb, 3)
      entry = Enum.find(entries, &(&1.id == "belief-content-test"))

      assert entry.type == :belief
      assert entry.content == belief
    end
  end

  describe "subscribe/3" do
    test "subscribes to all entries", %{blackboard: bb} do
      test_pid = self()
      callback = fn entry -> send(test_pid, {:entry_received, entry}) end

      {:ok, ref} =
        Blackboard.subscribe(bb, %{levels: :all, types: :all, min_confidence: 0.0}, callback)

      assert is_reference(ref)

      {:ok, _} = Blackboard.publish(bb, 1, :test, %{value: 42})

      assert_receive {:entry_received, entry}, 1000
      assert entry.content == %{value: 42}
    end

    test "subscribes to specific levels", %{blackboard: bb} do
      test_pid = self()
      callback = fn entry -> send(test_pid, {:entry_received, entry}) end

      {:ok, _ref} =
        Blackboard.subscribe(bb, %{levels: [1, 2], types: :all, min_confidence: 0.0}, callback)

      # Should receive this
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{msg: "level1"})
      assert_receive {:entry_received, _}, 1000

      # Should receive this too
      {:ok, _} = Blackboard.publish(bb, 2, :test, %{msg: "level2"})
      assert_receive {:entry_received, _}, 1000

      # Should NOT receive this (level 3)
      {:ok, _} = Blackboard.publish(bb, 3, :test, %{msg: "level3"})
      refute_receive {:entry_received, _}, 100
    end

    test "subscribes to specific types", %{blackboard: bb} do
      test_pid = self()
      callback = fn entry -> send(test_pid, {:entry_received, entry}) end

      {:ok, _ref} =
        Blackboard.subscribe(
          bb,
          %{levels: :all, types: [:observation], min_confidence: 0.0},
          callback
        )

      # Should receive observation
      {:ok, _} = Blackboard.publish(bb, 1, :observation, %{data: "obs"})
      assert_receive {:entry_received, _}, 1000

      # Should NOT receive inference
      {:ok, _} = Blackboard.publish(bb, 1, :inference, %{data: "inf"})
      refute_receive {:entry_received, _}, 100
    end

    test "subscribes with minimum confidence filter", %{blackboard: bb} do
      test_pid = self()
      callback = fn entry -> send(test_pid, {:entry_received, entry}) end

      {:ok, _ref} =
        Blackboard.subscribe(bb, %{levels: :all, types: :all, min_confidence: 0.7}, callback)

      # Should receive high confidence
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{}, confidence: 0.8)
      assert_receive {:entry_received, _}, 1000

      # Should NOT receive low confidence
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{}, confidence: 0.5)
      refute_receive {:entry_received, _}, 100
    end

    test "handles callback errors gracefully", %{blackboard: bb} do
      callback = fn _entry -> raise "Intentional error" end

      {:ok, _ref} =
        Blackboard.subscribe(bb, %{levels: :all, types: :all, min_confidence: 0.0}, callback)

      # Should not crash the GenServer
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{})

      # Verify blackboard is still responsive
      stats = Blackboard.stats(bb)
      assert stats.entry_count == 1
    end
  end

  describe "unsubscribe/2" do
    test "removes subscription", %{blackboard: bb} do
      test_pid = self()
      callback = fn entry -> send(test_pid, {:entry_received, entry}) end

      {:ok, ref} =
        Blackboard.subscribe(bb, %{levels: :all, types: :all, min_confidence: 0.0}, callback)

      # Receive before unsubscribe
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{msg: "before"})
      assert_receive {:entry_received, _}, 1000

      # Unsubscribe
      :ok = Blackboard.unsubscribe(bb, ref)

      # Should not receive after unsubscribe
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{msg: "after"})
      refute_receive {:entry_received, _}, 100
    end

    test "handles unsubscribe of non-existent reference", %{blackboard: bb} do
      fake_ref = make_ref()
      # Should not crash
      assert :ok = Blackboard.unsubscribe(bb, fake_ref)
    end
  end

  describe "query/2" do
    test "queries entries by level", %{blackboard: bb} do
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{level: 1})
      {:ok, _} = Blackboard.publish(bb, 2, :test, %{level: 2})
      {:ok, _} = Blackboard.publish(bb, 3, :test, %{level: 3})

      {:ok, results} = Blackboard.query(bb, %{levels: [1, 2]})

      assert length(results) == 2
      assert Enum.all?(results, &(&1.level in [1, 2]))
    end

    test "queries entries by type", %{blackboard: bb} do
      {:ok, _} = Blackboard.publish(bb, 1, :observation, %{type: "obs"})
      {:ok, _} = Blackboard.publish(bb, 1, :inference, %{type: "inf"})
      {:ok, _} = Blackboard.publish(bb, 1, :belief, %{type: "bel"})

      {:ok, results} = Blackboard.query(bb, %{types: [:observation, :inference]})

      assert length(results) == 2
      assert Enum.all?(results, &(&1.type in [:observation, :inference]))
    end

    test "queries entries by minimum confidence", %{blackboard: bb} do
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{conf: "low"}, confidence: 0.3)
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{conf: "medium"}, confidence: 0.6)
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{conf: "high"}, confidence: 0.9)

      {:ok, results} = Blackboard.query(bb, %{min_confidence: 0.5})

      assert length(results) == 2
      assert Enum.all?(results, &(&1.confidence >= 0.5))
    end

    test "queries entries by time range", %{blackboard: bb} do
      now = DateTime.utc_now()
      past = DateTime.add(now, -3600, :second)
      future = DateTime.add(now, 3600, :second)

      {:ok, _} = Blackboard.publish(bb, 1, :test, %{time: "now"})

      # Query within time range
      {:ok, results} = Blackboard.query(bb, %{from_timestamp: past, to_timestamp: future})
      assert length(results) == 1

      # Query outside time range
      {:ok, results} = Blackboard.query(bb, %{from_timestamp: future})
      assert length(results) == 0
    end

    test "queries with limit", %{blackboard: bb} do
      for i <- 1..10 do
        {:ok, _} = Blackboard.publish(bb, 1, :test, %{index: i})
      end

      {:ok, results} = Blackboard.query(bb, %{limit: 3})

      assert length(results) == 3
    end

    test "queries all entries when no filters specified", %{blackboard: bb} do
      {:ok, _} = Blackboard.publish(bb, 1, :type_a, %{})
      {:ok, _} = Blackboard.publish(bb, 2, :type_b, %{})
      {:ok, _} = Blackboard.publish(bb, 3, :type_c, %{})

      {:ok, results} = Blackboard.query(bb, %{})

      assert length(results) == 3
    end

    test "returns results sorted by timestamp descending", %{blackboard: bb} do
      {:ok, id1} = Blackboard.publish(bb, 1, :test, %{order: 1})
      # Ensure different timestamps
      Process.sleep(10)
      {:ok, id2} = Blackboard.publish(bb, 1, :test, %{order: 2})
      Process.sleep(10)
      {:ok, id3} = Blackboard.publish(bb, 1, :test, %{order: 3})

      {:ok, results} = Blackboard.query(bb, %{})

      # Most recent first
      assert hd(results).id == id3
      assert List.last(results).id == id1
    end
  end

  describe "get_level_entries/2" do
    test "retrieves all entries at a level", %{blackboard: bb} do
      {:ok, _} = Blackboard.publish(bb, 5, :test, %{entry: 1})
      {:ok, _} = Blackboard.publish(bb, 5, :test, %{entry: 2})
      {:ok, _} = Blackboard.publish(bb, 6, :test, %{entry: 3})

      entries = Blackboard.get_level_entries(bb, 5)

      assert length(entries) == 2
      assert Enum.all?(entries, &(&1.level == 5))
    end

    test "returns empty list for level with no entries", %{blackboard: bb} do
      entries = Blackboard.get_level_entries(bb, 99)
      assert entries == []
    end

    test "retrieves entries at infinity level", %{blackboard: bb} do
      {:ok, _} = Blackboard.publish(bb, :infinity, :convergence, %{})

      entries = Blackboard.get_level_entries(bb, :infinity)
      assert length(entries) == 1
    end
  end

  describe "get_history/3" do
    test "retrieves complete history in chronological order", %{blackboard: bb} do
      {:ok, id1} = Blackboard.publish(bb, 1, :test, %{order: 1})
      {:ok, id2} = Blackboard.publish(bb, 2, :test, %{order: 2})
      {:ok, id3} = Blackboard.publish(bb, 3, :test, %{order: 3})

      history = Blackboard.get_history(bb)

      assert length(history) == 3
      # Chronological order (oldest first after reversal)
      assert hd(history).id == id1
      assert List.last(history).id == id3
    end

    test "retrieves history within time range", %{blackboard: bb} do
      now = DateTime.utc_now()

      {:ok, _} = Blackboard.publish(bb, 1, :test, %{})

      past = DateTime.add(now, -10, :second)
      future = DateTime.add(now, 10, :second)

      history = Blackboard.get_history(bb, past, future)
      assert length(history) == 1
    end

    test "returns empty history for empty blackboard", %{blackboard: bb} do
      history = Blackboard.get_history(bb)
      assert history == []
    end
  end

  describe "clear/1" do
    test "clears all entries from blackboard", %{blackboard: bb} do
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{})
      {:ok, _} = Blackboard.publish(bb, 2, :test, %{})

      stats_before = Blackboard.stats(bb)
      assert stats_before.entry_count == 2

      :ok = Blackboard.clear(bb)

      stats_after = Blackboard.stats(bb)
      assert stats_after.entry_count == 0
      assert stats_after.history_size == 0
    end

    test "preserves subscriptions after clear", %{blackboard: bb} do
      test_pid = self()
      callback = fn entry -> send(test_pid, {:entry_received, entry}) end

      {:ok, _ref} =
        Blackboard.subscribe(bb, %{levels: :all, types: :all, min_confidence: 0.0}, callback)

      :ok = Blackboard.clear(bb)

      # Subscription should still work after clear
      {:ok, _} = Blackboard.publish(bb, 1, :test, %{after_clear: true})
      assert_receive {:entry_received, _}, 1000
    end
  end

  describe "stats/1" do
    test "returns comprehensive statistics", %{blackboard: bb} do
      test_pid = self()

      {:ok, _} =
        Blackboard.subscribe(bb, %{levels: :all, types: :all, min_confidence: 0.0}, fn _ ->
          :ok
        end)

      {:ok, _} = Blackboard.publish(bb, 1, :observation, %{})
      {:ok, _} = Blackboard.publish(bb, 1, :observation, %{})
      {:ok, _} = Blackboard.publish(bb, 2, :inference, %{})

      stats = Blackboard.stats(bb)

      assert stats.entry_count == 3
      assert stats.history_size == 3
      assert stats.subscription_count == 1
      assert stats.entries_by_level == %{1 => 2, 2 => 1}
      assert stats.entries_by_type == %{observation: 2, inference: 1}
    end

    test "returns zero counts for empty blackboard", %{blackboard: bb} do
      stats = Blackboard.stats(bb)

      assert stats.entry_count == 0
      assert stats.history_size == 0
      assert stats.subscription_count == 0
      assert stats.entries_by_level == %{}
      assert stats.entries_by_type == %{}
    end
  end

  describe "history trimming" do
    test "trims history when exceeding max_history", %{} do
      # Start with small max_history
      name = :"blackboard_trim_test_#{System.unique_integer([:positive])}"
      {:ok, bb} = Blackboard.start_link(name: name, max_history: 5)

      # Publish more than max_history
      for i <- 1..10 do
        {:ok, _} = Blackboard.publish(bb, 1, :test, %{index: i})
      end

      stats = Blackboard.stats(bb)
      assert stats.history_size == 5

      GenServer.stop(bb)
    end
  end

  describe "concurrent access" do
    test "handles concurrent publishes safely", %{blackboard: bb} do
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            Blackboard.publish(bb, rem(i, 10), :test, %{index: i})
          end)
        end

      results = Task.await_many(tasks, 5000)

      assert Enum.all?(results, fn {:ok, id} -> is_binary(id) end)

      stats = Blackboard.stats(bb)
      assert stats.entry_count == 100
    end

    test "handles concurrent queries safely", %{blackboard: bb} do
      # First, populate with some data
      for i <- 1..50 do
        {:ok, _} = Blackboard.publish(bb, rem(i, 5), :test, %{index: i})
      end

      # Then query concurrently
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            Blackboard.query(bb, %{levels: [0, 1, 2]})
          end)
        end

      results = Task.await_many(tasks, 5000)

      assert Enum.all?(results, fn {:ok, entries} -> is_list(entries) end)
    end
  end
end
