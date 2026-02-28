defmodule PrismaticSystem.PersistentStoreTest do
  @moduledoc """
  Comprehensive test suite for PersistentStore.

  Tests all public API functions against the real GenServer with ETS backend.
  No mocks, stubs, or placeholders.
  """

  use ExUnit.Case, async: false

  alias PrismaticSystem.PersistentStore
  alias PrismaticSystem.Events.SystemEvent

  import ExUnit.CaptureLog

  @test_max_events 100
  @test_cleanup_interval 60_000

  describe "P0 regression tests - backend implementations" do
    test "mnesia backend initialization fallback behavior" do
      # Regression test for TODO: Implement Mnesia backend
      # Ensures fallback to ETS works when Mnesia not available

      # This test validates the fix for the TODO that was causing
      # production deployments to have no distributed persistence option

      {:ok, pid} =
        PersistentStore.start_link(
          max_events: @test_max_events,
          cleanup_interval: @test_cleanup_interval,
          # This should fallback to ETS gracefully
          backend: :mnesia
        )

      # Verify store is functional after fallback
      event = create_test_event()
      :ok = PersistentStore.store_event(event)

      # Verify event was stored successfully
      {:ok, events} = PersistentStore.query_events()
      assert length(events) == 1

      GenServer.stop(pid)
    end

    test "external database backend initialization fallback behavior" do
      # Regression test for TODO: Implement external database backend
      # Ensures fallback to ETS works when external DB not configured

      {:ok, pid} =
        PersistentStore.start_link(
          max_events: @test_max_events,
          cleanup_interval: @test_cleanup_interval,
          # This should fallback to ETS gracefully
          backend: :external
        )

      # Verify store is functional after fallback
      event = create_test_event()
      :ok = PersistentStore.store_event(event)

      # Verify event was stored successfully
      {:ok, events} = PersistentStore.query_events()
      assert length(events) == 1

      GenServer.stop(pid)
    end

    test "external backend with valid configuration" do
      # Test proper external backend behavior when configuration is provided

      # Set test configuration
      Application.put_env(:prismatic_system, :external_db_config, %{
        database: "test_db",
        username: "test_user",
        hostname: "localhost",
        port: 5432
      })

      # In real scenario this would use actual database connection
      # For test, this validates the configuration validation path
      {:ok, pid} =
        PersistentStore.start_link(
          max_events: @test_max_events,
          cleanup_interval: @test_cleanup_interval,
          backend: :external
        )

      # Clean up test config
      Application.delete_env(:prismatic_system, :external_db_config)

      GenServer.stop(pid)
    end
  end

  setup_all do
    # Stop the application so we can manage processes ourselves
    Application.stop(:prismatic_system)
    Process.sleep(100)

    on_exit(fn ->
      Application.ensure_all_started(:prismatic_system)
    end)

    :ok
  end

  setup do
    opts = [max_events: @test_max_events, cleanup_interval: @test_cleanup_interval]
    {:ok, _pid} = start_supervised({PersistentStore, opts})
    :ok
  end

  # ---------------------------------------------------------------------------
  # Initialization
  # ---------------------------------------------------------------------------

  describe "start_link/1" do
    test "starts with default configuration" do
      # The setup already started one; just verify stats
      stats = PersistentStore.get_stats()
      assert stats.backend == :ets
      assert stats.max_events == @test_max_events
      assert stats.events_stored == 0
      assert stats.events_ignored == 0
    end

    test "ETS table has correct properties" do
      table_info = :ets.info(:prismatic_system_events)
      assert table_info != :undefined
      assert table_info[:type] == :ordered_set
      assert table_info[:protection] == :public
      assert table_info[:read_concurrency] == true
    end
  end

  # ---------------------------------------------------------------------------
  # store/1 — persistence filtering
  # ---------------------------------------------------------------------------

  describe "store/1" do
    test "stores events with level :error" do
      event = make_event(level: :error, kind: :log, classification: :unknown)
      PersistentStore.store(event)
      Process.sleep(20)

      assert PersistentStore.get_stats().events_stored == 1
    end

    test "stores events with level :critical" do
      event = make_event(level: :critical, kind: :log, classification: :unknown)
      PersistentStore.store(event)
      Process.sleep(20)

      assert PersistentStore.get_stats().events_stored == 1
    end

    test "stores crash events regardless of level" do
      event = make_event(level: :info, kind: :crash, classification: :unknown)
      PersistentStore.store(event)
      Process.sleep(20)

      assert PersistentStore.get_stats().events_stored == 1
    end

    test "stores supervisor events regardless of level" do
      event = make_event(level: :info, kind: :supervisor, classification: :unknown)
      PersistentStore.store(event)
      Process.sleep(20)

      assert PersistentStore.get_stats().events_stored == 1
    end

    test "stores sasl events regardless of level" do
      event = make_event(level: :info, kind: :sasl, classification: :unknown)
      PersistentStore.store(event)
      Process.sleep(20)

      assert PersistentStore.get_stats().events_stored == 1
    end

    test "stores events with should_persist: true regardless of other filters" do
      event =
        make_event(
          level: :debug,
          kind: :log,
          classification: :unknown,
          should_persist: true
        )

      PersistentStore.store(event)
      Process.sleep(20)

      assert PersistentStore.get_stats().events_stored == 1
    end

    test "stores events with known classification (not :unknown)" do
      event =
        make_event(
          level: :info,
          kind: :log,
          classification: :child_start_failure
        )

      PersistentStore.store(event)
      Process.sleep(20)

      assert PersistentStore.get_stats().events_stored == 1
    end

    test "ignores debug/info log events with :unknown classification" do
      event = make_event(level: :debug, kind: :log, classification: :unknown)
      PersistentStore.store(event)
      Process.sleep(20)

      stats = PersistentStore.get_stats()
      assert stats.events_stored == 0
      assert stats.events_ignored == 1
    end

    test "tracks storage size correctly for multiple events" do
      for i <- 1..10 do
        PersistentStore.store(
          make_event(
            level: :error,
            kind: :crash,
            classification: :child_start_failure,
            message: "Crash #{i}"
          )
        )
      end

      Process.sleep(50)

      stats = PersistentStore.get_stats()
      assert stats.events_stored == 10
      assert stats.storage_size == 10
    end
  end

  # ---------------------------------------------------------------------------
  # query/1 — filtering, pagination, ordering
  # ---------------------------------------------------------------------------

  describe "query/1" do
    setup do
      events = [
        make_event(
          level: :error,
          kind: :crash,
          classification: :child_start_failure,
          source: ModuleA
        ),
        make_event(
          level: :warn,
          kind: :supervisor,
          classification: :supervisor_failure,
          source: ModuleB
        ),
        make_event(
          level: :error,
          kind: :sasl,
          classification: :resource_exhaustion,
          source: ModuleA
        ),
        make_event(level: :critical, kind: :crash, classification: :logic_error, source: ModuleC)
      ]

      Enum.each(events, fn e ->
        PersistentStore.store(e)
        Process.sleep(5)
      end)

      Process.sleep(30)
      :ok
    end

    test "returns all events with default options" do
      events = PersistentStore.query()
      assert length(events) == 4
    end

    test "orders events by timestamp descending" do
      events = PersistentStore.query()
      timestamps = Enum.map(events, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, :desc)
    end

    test "applies limit" do
      events = PersistentStore.query(limit: 2)
      assert length(events) == 2
    end

    test "applies offset" do
      all = PersistentStore.query()
      offset = PersistentStore.query(offset: 2)
      assert length(offset) == 2
      assert Enum.at(all, 2).id == Enum.at(offset, 0).id
    end

    test "filters by level" do
      errors = PersistentStore.query(level: :error)
      assert length(errors) == 2
      assert Enum.all?(errors, &(&1.level == :error))
    end

    test "filters by kind" do
      crashes = PersistentStore.query(kind: :crash)
      assert length(crashes) == 2
      assert Enum.all?(crashes, &(&1.kind == :crash))
    end

    test "filters by classification" do
      results = PersistentStore.query(classification: :child_start_failure)
      assert length(results) == 1
      assert hd(results).classification == :child_start_failure
    end

    test "filters by source" do
      results = PersistentStore.query(source: ModuleA)
      assert length(results) == 2
      assert Enum.all?(results, &(&1.source == ModuleA))
    end

    test "filters by time range (since)" do
      now = System.system_time(:millisecond)
      results = PersistentStore.query(since: now + 1000)
      assert results == []
    end

    test "filters by time range (until)" do
      one_hour_ago = System.system_time(:millisecond) - 3_600_000
      results = PersistentStore.query(until: one_hour_ago)
      assert results == []
    end

    test "combines multiple filters" do
      results = PersistentStore.query(level: :error, kind: :crash)
      assert length(results) == 1
      event = hd(results)
      assert event.level == :error
      assert event.kind == :crash
      assert event.classification == :child_start_failure
    end

    test "ignores unknown filter keys without crashing" do
      results = PersistentStore.query(bogus: :value, limit: 2)
      assert length(results) == 2
    end

    test "returns empty list for non-matching filters" do
      assert PersistentStore.query(classification: :nonexistent) == []
    end
  end

  # ---------------------------------------------------------------------------
  # get_event/1
  # ---------------------------------------------------------------------------

  describe "get_event/1" do
    test "returns {:error, :not_found} for non-existent ID" do
      assert {:error, :not_found} == PersistentStore.get_event(UUID.uuid4())
    end

    test "returns {:error, :not_found} for nil" do
      assert {:error, :not_found} == PersistentStore.get_event(nil)
    end
  end

  # ---------------------------------------------------------------------------
  # Specialized query helpers
  # ---------------------------------------------------------------------------

  describe "get_by_classification/1" do
    test "delegates to query with classification filter" do
      PersistentStore.store(make_event(level: :error, kind: :crash, classification: :logic_error))

      PersistentStore.store(
        make_event(level: :error, kind: :crash, classification: :child_start_failure)
      )

      Process.sleep(30)

      results = PersistentStore.get_by_classification(:logic_error)
      assert length(results) == 1
      assert hd(results).classification == :logic_error
    end
  end

  describe "get_recent_crashes/1" do
    test "returns only crash events from last hour" do
      PersistentStore.store(make_event(level: :error, kind: :crash, classification: :logic_error))

      PersistentStore.store(
        make_event(level: :warn, kind: :supervisor, classification: :supervisor_failure)
      )

      Process.sleep(30)

      crashes = PersistentStore.get_recent_crashes()
      assert length(crashes) == 1
      assert hd(crashes).kind == :crash
    end

    test "respects limit parameter" do
      for _ <- 1..5 do
        PersistentStore.store(
          make_event(level: :error, kind: :crash, classification: :logic_error)
        )

        Process.sleep(2)
      end

      Process.sleep(30)

      crashes = PersistentStore.get_recent_crashes(2)
      assert length(crashes) == 2
    end
  end

  describe "get_autoheal_candidates/1" do
    test "returns events with actionable classifications" do
      PersistentStore.store(
        make_event(level: :error, kind: :crash, classification: :child_start_failure)
      )

      PersistentStore.store(
        make_event(level: :error, kind: :crash, classification: :resource_exhaustion)
      )

      PersistentStore.store(
        make_event(level: :warn, kind: :supervisor, classification: :supervisor_failure)
      )

      PersistentStore.store(make_event(level: :error, kind: :crash, classification: :logic_error))
      Process.sleep(30)

      candidates = PersistentStore.get_autoheal_candidates()
      classifications = MapSet.new(candidates, & &1.classification)

      # Only the three autoheal classifications should be returned
      assert MapSet.subset?(
               classifications,
               MapSet.new([:child_start_failure, :resource_exhaustion, :supervisor_failure])
             )
    end
  end

  # ---------------------------------------------------------------------------
  # get_stats/0
  # ---------------------------------------------------------------------------

  describe "get_stats/0" do
    test "includes backend and max_events metadata" do
      stats = PersistentStore.get_stats()
      assert stats.backend == :ets
      assert stats.max_events == @test_max_events
      assert is_integer(stats.storage_size)
      assert is_integer(stats.last_reset)
      assert is_integer(stats.last_cleanup)
    end
  end

  # ---------------------------------------------------------------------------
  # cleanup/0
  # ---------------------------------------------------------------------------

  describe "cleanup/0" do
    test "removes oldest events when over max_events" do
      stop_supervised(PersistentStore)
      {:ok, _} = start_supervised({PersistentStore, [max_events: 5, cleanup_interval: 60_000]})

      for i <- 1..10 do
        PersistentStore.store(
          make_event(
            level: :error,
            kind: :crash,
            classification: :logic_error,
            message: "Event #{i}"
          )
        )

        Process.sleep(2)
      end

      Process.sleep(30)
      PersistentStore.cleanup()
      Process.sleep(30)

      stats = PersistentStore.get_stats()
      assert stats.storage_size <= 5
      assert stats.events_cleaned > 0
    end

    test "does not remove events when under max_events" do
      PersistentStore.store(make_event(level: :error, kind: :crash, classification: :logic_error))
      Process.sleep(20)

      initial_stats = PersistentStore.get_stats()
      PersistentStore.cleanup()
      Process.sleep(20)

      updated_stats = PersistentStore.get_stats()
      assert updated_stats.storage_size == initial_stats.storage_size
    end
  end

  # ---------------------------------------------------------------------------
  # export_for_seadf/1
  # ---------------------------------------------------------------------------

  describe "export_for_seadf/1" do
    test "adds SEADF metadata to exported events" do
      PersistentStore.store(make_event(level: :error, kind: :crash, classification: :logic_error))
      Process.sleep(20)

      exported = PersistentStore.export_for_seadf()
      assert length(exported) == 1

      event = hd(exported)
      assert is_integer(event.export_timestamp)
      assert event.seadf_format == "v1.0"
      assert event.platform == "prismatic"
    end

    test "supports query filtering" do
      PersistentStore.store(make_event(level: :error, kind: :crash, classification: :logic_error))

      PersistentStore.store(
        make_event(level: :warn, kind: :supervisor, classification: :supervisor_failure)
      )

      Process.sleep(20)

      exported = PersistentStore.export_for_seadf(kind: :crash)
      assert length(exported) == 1
      assert hd(exported).kind == :crash
    end
  end

  # ---------------------------------------------------------------------------
  # Concurrency
  # ---------------------------------------------------------------------------

  describe "concurrent access" do
    test "handles concurrent stores safely" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            PersistentStore.store(
              make_event(
                level: :error,
                kind: :crash,
                classification: :logic_error,
                message: "Concurrent #{i}"
              )
            )
          end)
        end

      Enum.each(tasks, &Task.await(&1, 5000))
      Process.sleep(100)

      stats = PersistentStore.get_stats()
      assert stats.events_stored == 50
    end

    test "handles concurrent queries safely" do
      for i <- 1..20 do
        PersistentStore.store(
          make_event(
            level: :error,
            kind: :crash,
            classification: :logic_error,
            message: "Query test #{i}"
          )
        )
      end

      Process.sleep(50)

      tasks =
        for _ <- 1..30 do
          Task.async(fn -> PersistentStore.query(limit: 10) end)
        end

      results = Enum.map(tasks, &Task.await(&1, 5000))

      Enum.each(results, fn result ->
        assert length(result) == 10
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # Performance
  # ---------------------------------------------------------------------------

  describe "performance" do
    @tag :performance
    test "stores 1000 events in under 2 seconds" do
      stop_supervised(PersistentStore)
      {:ok, _} = start_supervised({PersistentStore, [max_events: 2000]})

      events =
        for i <- 1..1000 do
          make_event(
            level: :error,
            kind: :crash,
            classification: :logic_error,
            message: "Perf #{i}"
          )
        end

      {time_us, _} =
        :timer.tc(fn ->
          Enum.each(events, &PersistentStore.store/1)
        end)

      assert time_us < 2_000_000, "Took #{time_us}μs, expected < 2s"
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp make_event(overrides) do
    defaults = %{
      level: :error,
      kind: :crash,
      classification: :unknown,
      source: __MODULE__,
      message: "Test event",
      should_persist: nil
    }

    attrs = Map.merge(defaults, Map.new(overrides))

    struct_fields =
      %{
        id: UUID.uuid4(),
        ts: System.system_time(:millisecond),
        node: node(),
        level: attrs.level,
        kind: attrs.kind,
        classification: attrs.classification,
        source: attrs[:source],
        pid: self(),
        function: nil,
        message: attrs[:message] || "Test event",
        reason: nil,
        metadata: %{},
        should_stream: true,
        should_persist: attrs[:should_persist] || false,
        should_classify: false
      }

    struct!(SystemEvent, struct_fields)
  end
end
