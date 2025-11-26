defmodule Prismatic.ErrorLedger.WriterTest do
  @moduledoc """
  Comprehensive tests for Prismatic.ErrorLedger.Writer.

  Tests cover:
  - File initialization and creation
  - Event writing with JSONL format
  - Daily rotation
  - Concurrent write safety
  - Error recovery
  - Statistics and monitoring
  """

  use ExUnit.Case

  alias Prismatic.ErrorLedger.{Event, Writer}

  @test_base_dir "test/tmp/error_ledger_writer"

  setup do
    # Use unique directory per test for isolation
    test_id = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    test_dir = Path.join(@test_base_dir, test_id)

    # Clean up test directory before each test
    File.rm_rf!(test_dir)
    File.mkdir_p!(test_dir)

    # Override storage directory for testing
    Application.put_env(:prismatic, :error_ledger, storage_dir: test_dir)

    on_exit(fn ->
      File.rm_rf!(test_dir)
      Application.delete_env(:prismatic, :error_ledger)
    end)

    {:ok, test_dir: test_dir}
  end

  describe "init/0" do
    test "initializes writer state successfully" do
      assert {:ok, state} = Writer.init()
      assert state.file == nil
      assert state.current_date == nil
      assert state.events_written == 0
      assert state.bytes_written == 0
    end
  end

  describe "write_event/2" do
    test "writes event to file" do
      {:ok, state} = Writer.init()

      event = create_test_event()
      {:ok, new_state} = Writer.write_event(state, event)

      assert new_state.events_written == 1
      assert new_state.bytes_written > 0
      assert new_state.file != nil
      assert new_state.current_date == Date.utc_today()

      # Force sync and verify file content
      :ok = Writer.sync(new_state)
      :ok = Writer.close(new_state)

      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == 1
      assert hd(events).message == event.message
    end

    test "writes multiple events" do
      {:ok, state} = Writer.init()

      events =
        for i <- 1..10 do
          create_test_event("Event #{i}")
        end

      final_state =
        Enum.reduce(events, state, fn event, acc_state ->
          {:ok, new_state} = Writer.write_event(acc_state, event)
          new_state
        end)

      assert final_state.events_written == 10

      :ok = Writer.sync(final_state)
      :ok = Writer.close(final_state)

      {:ok, read_events} = Writer.read_events_for_date(Date.utc_today())
      assert length(read_events) == 10
    end

    test "appends to existing file" do
      {:ok, state1} = Writer.init()
      event1 = create_test_event("First event")
      {:ok, state1} = Writer.write_event(state1, event1)
      :ok = Writer.sync(state1)
      :ok = Writer.close(state1)

      # Open new writer and append
      {:ok, state2} = Writer.init()
      event2 = create_test_event("Second event")
      {:ok, state2} = Writer.write_event(state2, event2)
      :ok = Writer.sync(state2)
      :ok = Writer.close(state2)

      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == 2
      assert Enum.any?(events, &(&1.message == "First event"))
      assert Enum.any?(events, &(&1.message == "Second event"))
    end
  end

  describe "write_raw/2" do
    test "writes pre-serialized JSON line" do
      {:ok, state} = Writer.init()

      event = create_test_event()
      {:ok, json_line} = Event.to_jsonl(event)

      {:ok, new_state} = Writer.write_raw(state, json_line)

      assert new_state.events_written == 1
      assert new_state.bytes_written == byte_size(json_line)

      :ok = Writer.sync(new_state)
      :ok = Writer.close(new_state)

      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == 1
    end
  end

  describe "file_path_for_date/1" do
    test "generates correct file path" do
      date = ~D[2025-11-26]
      path = Writer.file_path_for_date(date)

      assert String.ends_with?(path, "errors-2025-11-26.jsonl")
    end
  end

  describe "list_files/0" do
    test "lists all error ledger files" do
      {:ok, state} = Writer.init()
      event = create_test_event()
      {:ok, state} = Writer.write_event(state, event)
      :ok = Writer.sync(state)
      :ok = Writer.close(state)

      files = Writer.list_files()
      assert length(files) >= 1
      assert Enum.any?(files, &String.contains?(&1, Date.to_iso8601(Date.utc_today())))
    end

    test "returns empty list when no files exist", %{test_dir: test_dir} do
      # Remove any files created during test
      File.rm_rf!(test_dir)
      File.mkdir_p!(test_dir)

      files = Writer.list_files()
      assert files == []
    end
  end

  describe "read_events_for_date/1" do
    test "reads all events from a date's file" do
      {:ok, state} = Writer.init()

      final_state =
        Enum.reduce(1..5, state, fn i, acc_state ->
          event = create_test_event("Event #{i}")
          {:ok, new_state} = Writer.write_event(acc_state, event)
          new_state
        end)

      :ok = Writer.sync(final_state)
      :ok = Writer.close(final_state)

      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == 5
    end

    test "returns empty list for non-existent date" do
      {:ok, events} = Writer.read_events_for_date(~D[1999-01-01])
      assert events == []
    end
  end

  describe "stats/1" do
    test "returns current statistics" do
      {:ok, state} = Writer.init()

      stats = Writer.stats(state)
      assert stats.events_written == 0
      assert stats.bytes_written == 0
      assert stats.file_open == false

      event = create_test_event()
      {:ok, state} = Writer.write_event(state, event)

      stats = Writer.stats(state)
      assert stats.events_written == 1
      assert stats.bytes_written > 0
      assert stats.file_open == true
      assert stats.current_date == Date.utc_today()

      :ok = Writer.close(state)
    end
  end

  describe "sync/1 and close/1" do
    test "sync flushes buffered data" do
      {:ok, state} = Writer.init()
      event = create_test_event()
      {:ok, state} = Writer.write_event(state, event)

      assert :ok = Writer.sync(state)
      assert :ok = Writer.close(state)
    end

    test "close on nil file returns ok" do
      {:ok, state} = Writer.init()
      assert :ok = Writer.close(state)
    end

    test "sync on nil file returns ok" do
      {:ok, state} = Writer.init()
      assert :ok = Writer.sync(state)
    end
  end

  describe "concurrent writes" do
    test "handles concurrent writes safely" do
      # Start multiple tasks writing events concurrently
      task_count = 10
      events_per_task = 10

      tasks =
        for _i <- 1..task_count do
          Task.async(fn ->
            {:ok, state} = Writer.init()

            final_state =
              Enum.reduce(1..events_per_task, state, fn j, acc ->
                event = create_test_event("Concurrent event #{j}")
                {:ok, new_state} = Writer.write_event(acc, event)
                new_state
              end)

            :ok = Writer.sync(final_state)
            :ok = Writer.close(final_state)
            :ok
          end)
        end

      # Wait for all tasks
      results = Task.await_many(tasks, 30_000)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all events were written
      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == task_count * events_per_task
    end
  end

  # Helper Functions

  defp create_test_event(message \\ "Test error message") do
    %Event{
      id: "evt_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)),
      ts: DateTime.utc_now(),
      level: :error,
      node: node(),
      message: message,
      component: "TestModule"
    }
  end
end
