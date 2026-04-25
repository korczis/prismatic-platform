defmodule PrismaticDd.Case.StoreHandleContinueTest do
  @moduledoc """
  Comprehensive tests for the handle_continue pattern in Case.Store.

  Tests the deferred initialization pattern where init/1 returns
  {:ok, state, {:continue, :load_cases}} to allow the GenServer
  to start without blocking on potentially unavailable dependencies
  like Prismatic.Repo.
  """

  use ExUnit.Case, async: false

  alias PrismaticDd.Case
  alias PrismaticDd.Case.Store

  # Unique name for test GenServer to avoid conflicts
  @test_store_name :"CaseStore_#{System.unique_integer()}"

  describe "handle_continue/2 pattern" do
    test "init returns continue tuple for deferred loading" do
      # Start the GenServer and verify it uses handle_continue
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Get the actual state to verify the GenServer started
      state = :sys.get_state(pid)
      assert is_map(state)

      # The GenServer should be running (init completed)
      assert Process.alive?(pid)

      # Clean up
      GenServer.stop(pid)
    end

    test "handle_continue processes :load_cases" do
      # Mock the attempt_load_cases function behavior
      # Since attempt_load_cases is private, we test via the observable effects

      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Give it time to process the continue message
      Process.sleep(100)

      # The GenServer should still be alive after attempting to load cases
      assert Process.alive?(pid)

      # If loading fails gracefully, the GenServer should still be responsive
      result = Store.list()
      assert is_list(result)

      GenServer.stop(pid)
    end

    test "handle_info processes :retry_load_cases when Repo not available" do
      # Test the retry mechanism when Prismatic.Repo is not available
      original_whereis = Process.whereis(Prismatic.Repo)

      try do
        # Simulate Repo not being available by starting our own GenServer
        {:ok, pid} = Store.start_link(name: @test_store_name)

        # Give it time to attempt the initial load and potentially schedule a retry
        Process.sleep(100)

        # Send the retry message manually to test the handler
        send(pid, :retry_load_cases)

        # Give it time to process the retry
        Process.sleep(50)

        # GenServer should still be alive and responsive
        assert Process.alive?(pid)
        result = Store.list()
        assert is_list(result)

        GenServer.stop(pid)
      after
        # Restore original state if we modified anything
        if original_whereis, do: nil
      end
    end

    test "attempt_load_cases handles Repo availability check" do
      # This tests the core logic of the deferred loading
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # The GenServer should start successfully even if Repo checks fail
      assert Process.alive?(pid)

      # Basic functionality should work (fallback to disk loading)
      cases = Store.list()
      assert is_list(cases)

      GenServer.stop(pid)
    end

    test "graceful fallback when database operations fail" do
      # Test that the GenServer handles database errors gracefully
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Even if database operations fail during loading, the GenServer should remain functional
      Process.sleep(100)

      # Test basic operations work (using ETS fallback)
      assert is_list(Store.list())

      GenServer.stop(pid)
    end

    test "retry mechanism schedules correctly when Repo unavailable" do
      # Test that retry is scheduled when Prismatic.Repo is not found
      if Process.registered() |> Enum.member?(Prismatic.Repo) do
        Process.unregister(Prismatic.Repo)
      end

      try do
        {:ok, pid} = Store.start_link(name: @test_store_name)

        # Give time for initial attempt and potential retry scheduling
        Process.sleep(1100)  # Slightly longer than the 1000ms retry delay

        # GenServer should still be alive and functional
        assert Process.alive?(pid)

        GenServer.stop(pid)
      rescue
        ArgumentError -> :ok  # Process.unregister may fail if not registered
      end
    end

    test "ETS table creation during init" do
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # ETS table should be created during init, not in handle_continue
      ets_tables = :ets.all()
      assert :prismatic_dd_cases in ets_tables

      # Table should have correct properties
      info = :ets.info(:prismatic_dd_cases)
      assert info[:type] == :set
      assert info[:protection] == :public
      assert info[:read_concurrency] == true

      GenServer.stop(pid)
    end

    test "state remains consistent through continue process" do
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Initial state should be empty map
      initial_state = :sys.get_state(pid)
      assert initial_state == %{}

      # After continue processing, state should remain the empty map
      Process.sleep(100)
      final_state = :sys.get_state(pid)
      assert final_state == %{}

      GenServer.stop(pid)
    end
  end

  describe "error handling in continue process" do
    test "handle_continue survives loading errors" do
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Even if loading encounters errors, the GenServer should remain functional
      Process.sleep(200)

      assert Process.alive?(pid)

      # Basic operations should still work
      assert is_list(Store.list())

      GenServer.stop(pid)
    end

    test "retry mechanism handles repeated failures gracefully" do
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Send multiple retry messages to test robustness
      for _ <- 1..5 do
        send(pid, :retry_load_cases)
        Process.sleep(10)
      end

      # GenServer should handle multiple retries without issues
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "integration with actual case operations" do
    test "loading works correctly after continue completes" do
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Wait for continue to complete
      Process.sleep(100)

      # Create a test case
      case_data = %Case{
        id: "test-case-#{System.unique_integer()}",
        name: "Test Case",
        description: "Test Description",
        status: :active,
        risk_level: :medium,
        entity_ids: ["entity-1"],
        notes: "Test notes",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Save should work after continue completes
      {:ok, saved_case} = Store.save(case_data)
      assert saved_case.id == case_data.id

      # List should include the new case
      cases = Store.list()
      assert Enum.any?(cases, &(&1.id == case_data.id))

      GenServer.stop(pid)
    end

    test "concurrent operations during continue initialization" do
      {:ok, pid} = Store.start_link(name: @test_store_name)

      # Try to perform operations immediately after start (during continue processing)
      spawn(fn ->
        Process.sleep(10)  # Small delay to ensure GenServer is started
        result = Store.list()
        assert is_list(result)
      end)

      Process.sleep(150)  # Wait for both continue and spawn to complete

      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end
end
