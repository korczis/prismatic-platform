defmodule PrismaticWeb.DevTools.TestRunnerToolTest do
  @moduledoc false

  # NOTE: `async: false` is intentional. `PrismaticWeb.DevTools.TestRunner` is a
  # GenServer registered under its own module name (a single global name), and this
  # suite repeatedly stops/restarts it to exercise real ETS-backed state. Running
  # async would let this module's cases race against `test_runner_lifecycle_test.exs` (which
  # manages the same named process).
  use ExUnit.Case, async: false

  alias PrismaticWeb.DevTools.TestRunner
  alias PrismaticWeb.DevTools.TestRunnerTool

  # Mirrors the private @*_table attributes in TestRunner - these are the real
  # ETS table names the GenServer creates/reads/writes.
  @results_table :dev_tools_test_results
  @history_table :dev_tools_test_history
  @tests_table :dev_tools_tests

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp cleanup_tables do
    for table <- [@tests_table, @results_table, @history_table] do
      if :ets.whereis(table) != :undefined, do: :ets.delete(table)
    end
  end

  # `PrismaticWeb.DevTools.TestRunner` is *also* a permanent child of
  # `PrismaticWeb.Application`'s own supervision tree (started under every
  # runtime mode PrismaticWeb boots in, including `:test`), so it is always
  # already running - under its own registered name - before this suite ever
  # runs. A plain `start_supervised/1` here would just race that already-running
  # singleton and blow up with `{:error, {:already_started, pid}}`.
  #
  # Instead of fighting the app's own supervisor for the name, these helpers
  # drive the *same* supervisor directly: `Supervisor.terminate_child/2` and
  # `Supervisor.restart_child/2` manually stop/start the existing child. This
  # does NOT count against the supervisor's `:one_for_one` crash-restart
  # intensity budget (only *abnormal* terminations do), so it can't trigger a
  # restart storm that would take down `PrismaticWeb.Supervisor` (and the whole
  # app under test) the way repeatedly `Process.exit/2`-killing the singleton
  # would.
  defp stop_runner! do
    cleanup_tables()

    case Process.whereis(TestRunner) do
      nil -> :ok
      _pid -> :ok = Supervisor.terminate_child(PrismaticWeb.Supervisor, TestRunner)
    end
  end

  # Stops (if running) then restarts the real TestRunner GenServer (ETS-backed)
  # for tests that need genuine, non-crashing GenServer.call/cast behavior
  # against a freshly-initialized process and fresh ETS tables.
  defp start_runner! do
    stop_runner!()
    {:ok, pid} = Supervisor.restart_child(PrismaticWeb.Supervisor, TestRunner)
    Process.sleep(20)
    pid
  end

  defp build_result(app, test_name, status, duration_ms, opts) do
    %{
      app: app,
      test_file: Keyword.get(opts, :test_file, "test/#{app}/#{test_name}_test.exs"),
      test_name: test_name,
      status: status,
      duration_ms: duration_ms,
      failure_reason: Keyword.get(opts, :failure_reason),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now())
    }
  end

  defp insert_result(app, test_name, status, duration_ms, opts \\ []) do
    result = build_result(app, test_name, status, duration_ms, opts)
    :ets.insert(@results_table, {{app, test_name}, result})
    result
  end

  # Inserts a record whose `duration_ms` is not numeric, which makes
  # `TestRunner.get_test_stats/0`'s `Enum.sum/1` raise `ArithmeticError` - a
  # real, catchable (:error kind) exception that exercises the `rescue`
  # clauses in every TestRunnerTool function that calls `get_test_stats/0`.
  defp insert_malformed_duration_result do
    :ets.insert(
      @results_table,
      {{"prismatic", "malformed_duration_case"},
       %{
         app: "prismatic",
         test_file: "test/prismatic/x_test.exs",
         test_name: "malformed_duration_case",
         status: :passed,
         duration_ms: "not-a-number",
         failure_reason: nil,
         timestamp: DateTime.utc_now()
       }}
    )
  end

  # ---------------------------------------------------------------------------
  # get_enhanced_summary/0
  # ---------------------------------------------------------------------------

  describe "get_enhanced_summary/0 (TestRunner running)" do
    setup do
      %{test_runner: start_runner!()}
    end

    test "reports healthy status and zero stats when there are no results" do
      assert {:ok, summary} = TestRunnerTool.get_enhanced_summary()
      assert summary.status == :healthy
      assert summary.message == "0/0 tests passing"
      assert summary.stats.total_tests == 0
      assert summary.stats.passed == 0
      assert summary.stats.failed == 0
      assert summary.stats.success_rate == 0
      assert %DateTime{} = summary.last_updated
    end

    test "reports warning status and aggregated stats when failures exist" do
      insert_result("prismatic", "test_a", :passed, 100)
      insert_result("prismatic", "test_b", :failed, 200)
      insert_result("prismatic_web", "test_c", :passed, 50)

      assert {:ok, summary} = TestRunnerTool.get_enhanced_summary()
      assert summary.status == :warning
      assert summary.message == "2/3 tests passing"
      assert summary.stats.total_tests == 3
      assert summary.stats.passed == 2
      assert summary.stats.failed == 1
      assert_in_delta summary.stats.success_rate, 66.66, 0.5
    end

    test "rescues TestRunner stat-computation failures instead of crashing" do
      insert_malformed_duration_result()

      assert {:error, {:test_runner_error, reason}} = TestRunnerTool.get_enhanced_summary()
      assert is_binary(reason)
      assert reason =~ "ArithmeticError"
    end
  end

  # ---------------------------------------------------------------------------
  # refresh_enhanced/0
  # ---------------------------------------------------------------------------

  describe "refresh_enhanced/0" do
    test "returns :ok without starting a real nested `mix test` run" do
      # Deliberately do NOT start the TestRunner GenServer here.
      # `TestRunner.run_tests/1` only performs a `GenServer.cast/2`, which per
      # the GenServer docs always returns :ok even when no process is
      # registered under the target name - so this exercises the true
      # contract of `refresh_enhanced/0` without ever shelling out to a real
      # `mix test` subprocess.
      stop_runner!()
      assert Process.whereis(TestRunner) == nil

      assert TestRunnerTool.refresh_enhanced() == :ok
    end
  end

  # ---------------------------------------------------------------------------
  # get_realtime_data/1
  # ---------------------------------------------------------------------------

  describe "get_realtime_data/1 (TestRunner running)" do
    setup do
      %{test_runner: start_runner!()}
    end

    test "\"test_runner_status\" returns status + stats" do
      insert_result("prismatic", "test_a", :passed, 100)

      assert {:ok, data} = TestRunnerTool.get_realtime_data("test_runner_status")
      assert data.status.status == :idle
      assert data.stats.total == 1
      assert %DateTime{} = data.timestamp
    end

    test "\"test_runner_results\" returns up to 20 recent results" do
      for i <- 1..3, do: insert_result("prismatic", "test_#{i}", :passed, 10 * i)

      assert {:ok, data} = TestRunnerTool.get_realtime_data("test_runner_results")
      assert length(data.recent_results) == 3
      assert %DateTime{} = data.timestamp
    end

    test "unknown topic returns an error tuple" do
      assert TestRunnerTool.get_realtime_data("some_other_topic") == {:error, :unknown_topic}
    end

    test "rescues stat-computation failures for \"test_runner_status\"" do
      insert_malformed_duration_result()

      assert {:error, {:realtime_data_error, reason}} =
               TestRunnerTool.get_realtime_data("test_runner_status")

      assert reason =~ "ArithmeticError"
    end
  end

  # ---------------------------------------------------------------------------
  # handle_shortcut/1
  # ---------------------------------------------------------------------------

  describe "handle_shortcut/1 (TestRunner running)" do
    setup do
      %{test_runner: start_runner!()}
    end

    test ":stop_tests resets status back to idle" do
      assert TestRunnerTool.handle_shortcut(:stop_tests) == :ok
      assert TestRunner.get_test_status().status == :idle
    end

    # #2087: the shortcut used to only ever start (stacking watchers). It now toggles. The
    # watcher is a fake injected through the application env, so nothing watches the tree.
    test ":toggle_watcher starts, then stops, the watcher" do
      test_pid = self()
      root = Path.join(System.tmp_dir!(), "tool-watch-#{System.unique_integer([:positive])}")
      File.mkdir_p!(Path.join([root, "apps", "foo", "lib"]))
      File.mkdir_p!(Path.join([root, "apps", "foo", "test"]))

      saved = Application.get_env(:prismatic_web, TestRunner, [])

      on_exit(fn ->
        Application.put_env(:prismatic_web, TestRunner, saved)
        File.rm_rf!(root)
      end)

      Application.put_env(:prismatic_web, TestRunner,
        runner: :disabled,
        root: root,
        watcher_starter: fn _dirs ->
          watcher = spawn(fn -> Process.sleep(:infinity) end)
          send(test_pid, {:watching, watcher})
          {:ok, watcher}
        end
      )

      assert TestRunnerTool.handle_shortcut(:toggle_watcher) == {:ok, %{action: :watcher_started}}
      assert_receive {:watching, watcher}
      assert TestRunner.watcher_status().running

      ref = Process.monitor(watcher)
      assert TestRunnerTool.handle_shortcut(:toggle_watcher) == {:ok, %{action: :watcher_stopped}}
      assert_receive {:DOWN, ^ref, :process, ^watcher, _reason}, 1_000
      refute TestRunner.watcher_status().running
    end

    test ":toggle_watcher reports an unavailable watcher instead of faking one" do
      # config/test.exs disables the real watcher.
      assert {:error, {:watcher_unavailable, _reason}} =
               TestRunnerTool.handle_shortcut(:toggle_watcher)

      refute TestRunner.watcher_status().running
    end

    test ":run_failed_tests with no failures reports nothing to re-run" do
      insert_result("prismatic", "test_a", :passed, 100)

      assert TestRunnerTool.handle_shortcut(:run_failed_tests) ==
               {:ok, %{message: "No failed tests to re-run"}}
    end

    test "unknown action returns an error tuple" do
      assert TestRunnerTool.handle_shortcut(:not_a_real_shortcut) == {:error, :unknown_shortcut}
    end
  end

  describe "handle_shortcut/1 dispatch without a live TestRunner process" do
    test ":run_failed_tests with existing failures dispatches a re-run safely" do
      # Create the ETS table directly (mirroring TestRunner's own
      # `init_tables/0`) without starting the GenServer, so the eventual
      # `TestRunner.run_tests/1` cast has no process to act on it - this
      # avoids ever triggering a real nested `mix test` subprocess while
      # still exercising the "failures exist" branch end-to-end.
      stop_runner!()
      :ets.new(@results_table, [:named_table, :public, :bag, {:read_concurrency, true}])
      insert_result("prismatic", "test_a", :failed, 100, failure_reason: "boom")

      assert Process.whereis(TestRunner) == nil
      assert TestRunnerTool.handle_shortcut(:run_failed_tests) == :ok

      cleanup_tables()
    end

    test ":run_all_tests and :run_with_coverage dispatch harmlessly with no process registered" do
      stop_runner!()
      assert Process.whereis(TestRunner) == nil

      assert TestRunnerTool.handle_shortcut(:run_all_tests) == :ok
      assert TestRunnerTool.handle_shortcut(:run_with_coverage) == :ok
    end
  end

  # ---------------------------------------------------------------------------
  # get_widget_data/2
  # ---------------------------------------------------------------------------

  describe "get_widget_data/2 (TestRunner running)" do
    setup do
      %{test_runner: start_runner!()}
    end

    test ":test_stats returns rounded percentages" do
      insert_result("prismatic", "test_a", :passed, 100)
      insert_result("prismatic", "test_b", :failed, 300)

      assert {:ok, data} = TestRunnerTool.get_widget_data(:test_stats, %{})
      assert data.total == 2
      assert data.passed == 1
      assert data.failed == 1
      assert data.skipped == 0
      assert data.success_rate == 50.0
      assert data.avg_duration == 200.0
      assert data.runner_status == :idle
      assert data.progress == 0.0
    end

    test ":execution_status mirrors TestRunner.get_test_status/0" do
      assert {:ok, data} = TestRunnerTool.get_widget_data(:execution_status, %{})
      assert data.status == :idle
      assert data.progress == 0.0
      assert data.current_app == nil
      assert data.current_test == nil
    end

    test ":recent_results formats stored results into a table shape" do
      insert_result("prismatic", "test_a", :passed, 42)

      assert {:ok, data} = TestRunnerTool.get_widget_data(:recent_results, %{})
      assert data.headers == ["Test", "App", "Status", "Duration", "Timestamp"]
      assert [row] = data.rows
      assert row == ["test_a", "prismatic", "passed", "42ms", Enum.at(row, 4)]
    end

    test ":test_timeline builds chart datasets from history entries" do
      timestamp = System.os_time(:second)
      stats = %{total: 2, passed: 1, failed: 1, skipped: 0, avg_duration: 25.0}
      :ets.insert(@history_table, {timestamp, stats})

      assert {:ok, data} = TestRunnerTool.get_widget_data(:test_timeline, %{})
      assert length(data.labels) == 1
      assert [passed_dataset, failed_dataset] = data.datasets
      assert passed_dataset.label == "Passed Tests"
      assert passed_dataset.data == [1]
      assert failed_dataset.label == "Failed Tests"
      assert failed_dataset.data == [1]
    end

    test "unknown widget type returns an error tuple" do
      assert TestRunnerTool.get_widget_data(:no_such_widget, %{}) == {:error, :unknown_widget_type}
    end

    test "rescues malformed stored status when formatting :recent_results" do
      # `Atom.to_string/1` requires an atom; a legacy/corrupted ETS record
      # storing `status` as a plain binary must not crash the dashboard.
      :ets.insert(
        @results_table,
        {{"prismatic", "malformed_status_case"},
         %{
           app: "prismatic",
           test_file: "test/prismatic/x_test.exs",
           test_name: "malformed_status_case",
           status: "passed",
           duration_ms: 10,
           failure_reason: nil,
           timestamp: DateTime.utc_now()
         }}
      )

      assert {:error, {:results_widget_error, reason}} =
               TestRunnerTool.get_widget_data(:recent_results, %{})

      assert reason =~ "ArgumentError"
    end

    test "rescues malformed history summary when formatting :test_timeline" do
      # Summary map missing the :passed/:failed keys the widget expects.
      :ets.insert(@history_table, {System.os_time(:second), %{total: 0}})

      assert {:error, {:timeline_widget_error, reason}} =
               TestRunnerTool.get_widget_data(:test_timeline, %{})

      assert reason =~ "KeyError"
    end

    test "rescues stat-computation failures for :test_stats" do
      insert_malformed_duration_result()

      assert {:error, {:stats_widget_error, reason}} =
               TestRunnerTool.get_widget_data(:test_stats, %{})

      assert reason =~ "ArithmeticError"
    end
  end

  # ---------------------------------------------------------------------------
  # search/1
  # ---------------------------------------------------------------------------

  describe "search/1 (TestRunner running)" do
    setup do
      %{test_runner: start_runner!()}
    end

    test "matches on test name (case-insensitive)" do
      insert_result("prismatic_web", "Widget Renders Correctly", :passed, 10)
      insert_result("prismatic", "unrelated case", :passed, 20)

      assert {:ok, [result]} = TestRunnerTool.search("widget")
      assert result.title == "Widget Renders Correctly (prismatic_web)"
      assert result.status == :passed
      assert result.duration == "10ms"
      assert result.url == "/dev/tests/prismatic_web?test=Widget Renders Correctly"
    end

    test "matches on failure reason" do
      insert_result("prismatic", "exploding_test", :failed, 5, failure_reason: "boom exploded")

      assert {:ok, [result]} = TestRunnerTool.search("BOOM")
      assert result.description == "boom exploded"
    end

    test "returns an empty list when nothing matches" do
      insert_result("prismatic", "test_a", :passed, 10)

      assert TestRunnerTool.search("no_such_query_string") == {:ok, []}
    end

    test "falls back to {:ok, []} for blank or non-binary queries" do
      assert TestRunnerTool.search("") == {:ok, []}
      assert TestRunnerTool.search(nil) == {:ok, []}
    end

    test "rescues malformed stored test names instead of crashing" do
      # `String.downcase/1` requires a binary; a legacy/corrupted ETS record
      # storing `test_name` as an atom must not crash the dashboard search.
      :ets.insert(
        @results_table,
        {{"prismatic", "malformed_name_case"},
         %{
           app: "prismatic",
           test_file: "test/prismatic/x_test.exs",
           test_name: :not_a_string,
           status: :passed,
           duration_ms: 10,
           failure_reason: nil,
           timestamp: DateTime.utc_now()
         }}
      )

      assert {:error, {:search_error, reason}} = TestRunnerTool.search("anything")
      assert reason =~ "FunctionClauseError"
    end
  end

  # ---------------------------------------------------------------------------
  # get_performance_metrics/0
  # ---------------------------------------------------------------------------

  describe "get_performance_metrics/0 (TestRunner running)" do
    setup do
      %{test_runner: start_runner!()}
    end

    test "reports 100% success rate and real memory usage with no results" do
      metrics = TestRunnerTool.get_performance_metrics()

      assert metrics.tests_executed == 0
      assert metrics.success_rate == 100
      assert metrics.runner_active == false
      assert is_integer(metrics.memory_usage)
      assert metrics.memory_usage > 0
    end

    test "computes success rate from stored results" do
      insert_result("prismatic", "test_a", :passed, 100)
      insert_result("prismatic", "test_b", :failed, 100)

      metrics = TestRunnerTool.get_performance_metrics()

      assert metrics.tests_executed == 2
      assert metrics.success_rate == 50.0
      assert metrics.avg_test_duration == 100.0
    end

    test "rescues stat-computation failures with a zeroed fallback map" do
      insert_malformed_duration_result()

      assert TestRunnerTool.get_performance_metrics() == %{
               last_response_time: 0,
               memory_usage: 0,
               error: true
             }
    end
  end
end
