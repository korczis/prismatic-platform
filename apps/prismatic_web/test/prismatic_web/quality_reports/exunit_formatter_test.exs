defmodule PrismaticWeb.QualityReports.ExUnitFormatterTest do
  @moduledoc """
  Tests for the ExUnit formatter that captures test results
  and feeds them to QualityReports.Store.

  Meta-testing: Tests the test result capture mechanism itself.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.QualityReports.ExUnitFormatter
  alias PrismaticWeb.QualityReports.Store

  setup do
    # Ensure Store is running and clean
    case GenServer.whereis(Store) do
      nil ->
        {:ok, _pid} = Store.start_link([])

      _pid ->
        try do
          :ets.delete_all_objects(:quality_reports_tests)
          :ets.delete_all_objects(:quality_reports_benchmarks)
          :ets.delete_all_objects(:quality_reports_coverage)
        rescue
          ArgumentError -> :ok
        end
    end

    :ok
  end

  describe "init/1" do
    test "initializes with empty state" do
      {:ok, state} = ExUnitFormatter.init([])
      assert state.results == %{}
      assert state.test_count == 0
      assert state.failure_count == 0
      assert state.skipped_count == 0
      assert is_integer(state.suite_start)
    end
  end

  describe "handle_cast/2" do
    test "handles suite_started" do
      {:ok, state} = ExUnitFormatter.init([])
      {:noreply, new_state} = ExUnitFormatter.handle_cast({:suite_started, %{}}, state)
      assert is_integer(new_state.suite_start)
    end

    test "handles test_finished with passed test" do
      {:ok, state} = ExUnitFormatter.init([])

      test = %ExUnit.Test{
        name: :"test passes",
        module: SomeModule,
        state: nil,
        time: 1234,
        tags: %{file: "apps/prismatic/test/some_test.exs"}
      }

      {:noreply, new_state} = ExUnitFormatter.handle_cast({:test_finished, test}, state)

      assert new_state.test_count == 1
      assert new_state.failure_count == 0

      app_results = Map.get(new_state.results, :prismatic)
      assert app_results.passed == 1
      assert app_results.total == 1
    end

    test "handles test_finished with failed test" do
      {:ok, state} = ExUnitFormatter.init([])

      test = %ExUnit.Test{
        name: :"test fails",
        module: SomeModule,
        state: {:failed, []},
        time: 5678,
        tags: %{file: "apps/prismatic_web/test/some_test.exs"}
      }

      {:noreply, new_state} = ExUnitFormatter.handle_cast({:test_finished, test}, state)

      assert new_state.test_count == 1
      assert new_state.failure_count == 1

      app_results = Map.get(new_state.results, :prismatic_web)
      assert app_results.failed == 1
      assert app_results.total == 1
    end

    test "handles test_finished with skipped test" do
      {:ok, state} = ExUnitFormatter.init([])

      test = %ExUnit.Test{
        name: :"test skipped",
        module: SomeModule,
        state: {:skipped, "reason"},
        time: 0,
        tags: %{file: "apps/prismatic/test/skip_test.exs"}
      }

      {:noreply, new_state} = ExUnitFormatter.handle_cast({:test_finished, test}, state)

      assert new_state.skipped_count == 1

      app_results = Map.get(new_state.results, :prismatic)
      assert app_results.skipped == 1
    end

    test "aggregates results across multiple tests for same app" do
      {:ok, state} = ExUnitFormatter.init([])

      tests = [
        %ExUnit.Test{
          name: :"test 1",
          module: Module1,
          state: nil,
          time: 100,
          tags: %{file: "apps/prismatic/test/test1.exs"}
        },
        %ExUnit.Test{
          name: :"test 2",
          module: Module2,
          state: nil,
          time: 200,
          tags: %{file: "apps/prismatic/test/test2.exs"}
        },
        %ExUnit.Test{
          name: :"test 3",
          module: Module3,
          state: {:failed, []},
          time: 300,
          tags: %{file: "apps/prismatic/test/test3.exs"}
        }
      ]

      final_state =
        Enum.reduce(tests, state, fn test, acc ->
          {:noreply, new_state} = ExUnitFormatter.handle_cast({:test_finished, test}, acc)
          new_state
        end)

      assert final_state.test_count == 3
      assert final_state.failure_count == 1

      app_results = Map.get(final_state.results, :prismatic)
      assert app_results.passed == 2
      assert app_results.failed == 1
      assert app_results.total == 3
    end

    test "handles suite_finished and stores results" do
      {:ok, state} = ExUnitFormatter.init([])

      test = %ExUnit.Test{
        name: :"test passes",
        module: SomeModule,
        state: nil,
        time: 1234,
        tags: %{file: "apps/prismatic/test/some_test.exs"}
      }

      {:noreply, state} = ExUnitFormatter.handle_cast({:test_finished, test}, state)
      {:noreply, _state} = ExUnitFormatter.handle_cast({:suite_finished, 5000, 1000}, state)

      # Allow async Store cast to process
      Process.sleep(100)

      summary = Store.get_test_summary()
      # Should have at least the prismatic app results + aggregate
      assert summary.totals.total >= 1
    end

    test "handles module_started and module_finished without crash" do
      {:ok, state} = ExUnitFormatter.init([])
      {:noreply, ^state} = ExUnitFormatter.handle_cast({:module_started, SomeModule}, state)
      {:noreply, ^state} = ExUnitFormatter.handle_cast({:module_finished, SomeModule}, state)
    end

    test "handles unknown messages gracefully" do
      {:ok, state} = ExUnitFormatter.init([])
      {:noreply, ^state} = ExUnitFormatter.handle_cast({:unknown_event, %{}}, state)
    end
  end

  describe "app extraction" do
    test "extracts app from standard umbrella path" do
      {:ok, state} = ExUnitFormatter.init([])

      test = %ExUnit.Test{
        name: :"test it",
        module: SomeModule,
        state: nil,
        time: 100,
        tags: %{file: "apps/prismatic_storage_ecto/test/storage_test.exs"}
      }

      {:noreply, new_state} = ExUnitFormatter.handle_cast({:test_finished, test}, state)
      assert Map.has_key?(new_state.results, :prismatic_storage_ecto)
    end

    test "handles non-umbrella paths gracefully" do
      {:ok, state} = ExUnitFormatter.init([])

      test = %ExUnit.Test{
        name: :"test it",
        module: SomeModule,
        state: nil,
        time: 100,
        tags: %{file: "test/some_test.exs"}
      }

      {:noreply, new_state} = ExUnitFormatter.handle_cast({:test_finished, test}, state)
      assert Map.has_key?(new_state.results, :unknown)
    end
  end
end
