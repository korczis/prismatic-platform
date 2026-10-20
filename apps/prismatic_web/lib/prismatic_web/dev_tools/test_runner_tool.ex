defmodule PrismaticWeb.DevTools.TestRunnerTool do
  @moduledoc """
  Test Runner DevTool for the Prismatic Platform.

  Provides comprehensive test execution, monitoring, and reporting capabilities.
  Integrates with the enhanced DevTool system for real-time updates and widgets.
  """

  use PrismaticWeb.DevToolEnhanced

  alias PrismaticWeb.DevTools.TestRunner

  register_enhanced_tool(%{
    slug: "test-runner",
    title: "Test Runner",
    icon: "hero-beaker",
    description: "Execute tests with real-time results, coverage tracking, and performance monitoring",
    category: :testing,
    widgets: [
      %{
        type: :metrics,
        title: "Test Statistics",
        size: :large,
        realtime: true,
        data_source: :test_stats
      },
      %{
        type: :chart,
        title: "Test Results Timeline",
        size: :medium,
        realtime: true,
        data_source: :test_timeline,
        chart_type: "line"
      },
      %{
        type: :table,
        title: "Recent Test Results",
        size: :large,
        realtime: true,
        data_source: :recent_results
      },
      %{
        type: :terminal,
        title: "Test Execution Status",
        size: :medium,
        realtime: true,
        data_source: :execution_status
      }
    ],
    shortcuts: [
      %{key: "t", action: :run_all_tests, description: "Run all tests"},
      %{key: "f", action: :run_failed_tests, description: "Re-run failed tests"},
      %{key: "c", action: :run_with_coverage, description: "Run tests with coverage"},
      %{key: "w", action: :toggle_watcher, description: "Toggle file watcher"},
      %{key: "s", action: :stop_tests, description: "Stop running tests"}
    ],
    pubsub_topics: ["test_runner_status", "test_runner_results"],
    search_indexes: ["test_names", "failure_reasons"],
    performance_critical: true,
    mobile_optimized: true,
    pwa_enabled: false
  })

  @impl true
  def get_enhanced_summary do
    stats = TestRunner.get_test_stats()
    status = TestRunner.get_test_status()

    summary = %{
      total_tests: stats.total,
      passed: stats.passed,
      failed: stats.failed,
      success_rate: if(stats.total > 0, do: stats.passed / stats.total * 100, else: 0),
      avg_duration: stats.avg_duration,
      runner_status: status.status
    }

    {:ok,
     %{
       status: if(stats.failed > 0, do: :warning, else: :healthy),
       message: "#{stats.passed}/#{stats.total} tests passing",
       stats: summary,
       last_updated: DateTime.utc_now()
     }}
  rescue
    # ZERO:RESCUE_OK - dev-tools summary widget must survive TestRunner GenServer/ETS shape
    # drift (arbitrary failure in whatever test data is currently stored) without crashing dashboard
    error ->
      {:error, {:test_runner_error, inspect(error)}}
  end

  @impl true
  def refresh_enhanced do
    TestRunner.run_tests()
    :ok
  rescue
    # ZERO:RESCUE_OK - dev-tools refresh trigger must survive arbitrary TestRunner failures
    # without crashing the devtool session
    error ->
      {:error, {:refresh_failed, inspect(error)}}
  end

  @impl true
  def get_realtime_data("test_runner_status") do
    status = TestRunner.get_test_status()
    stats = TestRunner.get_test_stats()

    {:ok,
     %{
       status: status,
       stats: stats,
       timestamp: DateTime.utc_now()
     }}
  rescue
    # ZERO:RESCUE_OK - realtime status widget must survive TestRunner GenServer/ETS failures
    # without crashing the LiveView socket
    error ->
      {:error, {:realtime_data_error, inspect(error)}}
  end

  @impl true
  def get_realtime_data("test_runner_results") do
    results = Enum.take(TestRunner.get_test_results(), 20)

    {:ok,
     %{
       recent_results: results,
       timestamp: DateTime.utc_now()
     }}
  rescue
    # ZERO:RESCUE_OK - realtime results widget must survive malformed/legacy ETS test-result
    # shapes without crashing the LiveView socket
    error ->
      {:error, {:results_data_error, inspect(error)}}
  end

  @impl true
  def get_realtime_data(_topic), do: {:error, :unknown_topic}

  @impl true
  def handle_shortcut(:run_all_tests) do
    TestRunner.run_tests(%{coverage: false, parallel: true})
    :ok
  rescue
    # ZERO:RESCUE_OK - shortcut dispatch must survive arbitrary TestRunner (mix test / Port
    # execution) failures without crashing the devtool session
    error ->
      {:error, {:run_all_failed, inspect(error)}}
  end

  @impl true
  def handle_shortcut(:run_failed_tests) do
    # Get failed tests and re-run them
    failed_results = Enum.filter(TestRunner.get_test_results(), &(&1.status == :failed))

    if failed_results == [] do
      {:ok, %{message: "No failed tests to re-run"}}
    else
      failed_apps = failed_results |> Enum.map(& &1.app) |> Enum.uniq()
      TestRunner.run_tests(%{apps: failed_apps, parallel: true})
      :ok
    end
  rescue
    # ZERO:RESCUE_OK - shortcut dispatch must survive arbitrary TestRunner (mix test / Port
    # execution) failures without crashing the devtool session
    error ->
      {:error, {:run_failed_failed, inspect(error)}}
  end

  @impl true
  def handle_shortcut(:run_with_coverage) do
    TestRunner.run_tests(%{coverage: true, parallel: true})
    :ok
  rescue
    # ZERO:RESCUE_OK - shortcut dispatch must survive arbitrary TestRunner (mix test / Port
    # execution) failures without crashing the devtool session
    error ->
      {:error, {:coverage_run_failed, inspect(error)}}
  end

  @impl true
  def handle_shortcut(:toggle_watcher) do
    # Why a real toggle: this shortcut used to only ever start, stacking watchers.
    if TestRunner.watcher_status().running do
      :ok = TestRunner.stop_watcher()
      {:ok, %{action: :watcher_stopped}}
    else
      case TestRunner.start_watcher() do
        {:ok, _started_or_running} -> {:ok, %{action: :watcher_started}}
        {:error, reason} -> {:error, {:watcher_unavailable, reason}}
      end
    end
  catch
    # The TestRunner calls are GenServer calls: an absent or stuck runner surfaces as an exit,
    # which must not crash the devtool session.
    :exit, reason ->
      {:error, {:watcher_toggle_failed, inspect(reason)}}
  end

  @impl true
  def handle_shortcut(:stop_tests) do
    TestRunner.stop_tests()
    :ok
  rescue
    # ZERO:RESCUE_OK - shortcut dispatch must survive arbitrary TestRunner process-termination
    # failures without crashing the devtool session
    error ->
      {:error, {:stop_failed, inspect(error)}}
  end

  @impl true
  def handle_shortcut(_action), do: {:error, :unknown_shortcut}

  @impl true
  def get_widget_data(:test_stats, _params) do
    stats = TestRunner.get_test_stats()
    status = TestRunner.get_test_status()

    widget_data = %{
      total: stats.total,
      passed: stats.passed,
      failed: stats.failed,
      skipped: stats.skipped,
      success_rate: if(stats.total > 0, do: Float.round(stats.passed / stats.total * 100, 1), else: 0),
      avg_duration: Float.round(stats.avg_duration, 2),
      runner_status: status.status,
      progress: status.progress
    }

    {:ok, widget_data}
  rescue
    # ZERO:RESCUE_OK - stats widget must survive TestRunner GenServer/ETS shape drift without
    # crashing the dashboard render
    error ->
      {:error, {:stats_widget_error, inspect(error)}}
  end

  @impl true
  def get_widget_data(:test_timeline, _params) do
    history = TestRunner.get_test_history(10)

    timeline_data = %{
      labels: Enum.map(history, &DateTime.to_iso8601(&1.timestamp)),
      datasets: [
        %{
          label: "Passed Tests",
          data: Enum.map(history, & &1.summary.passed),
          borderColor: "rgb(34, 197, 94)",
          backgroundColor: "rgba(34, 197, 94, 0.2)"
        },
        %{
          label: "Failed Tests",
          data: Enum.map(history, & &1.summary.failed),
          borderColor: "rgb(239, 68, 68)",
          backgroundColor: "rgba(239, 68, 68, 0.2)"
        }
      ]
    }

    {:ok, timeline_data}
  rescue
    # ZERO:RESCUE_OK - timeline widget formats historical ETS entries (DateTime/Float ops) whose
    # shape isn't statically guaranteed here; must survive drift without crashing the dashboard
    error ->
      {:error, {:timeline_widget_error, inspect(error)}}
  end

  @impl true
  def get_widget_data(:recent_results, _params) do
    results = Enum.take(TestRunner.get_test_results(), 20)

    widget_data = %{
      headers: ["Test", "App", "Status", "Duration", "Timestamp"],
      rows:
        Enum.map(results, fn result ->
          [
            result.test_name,
            result.app,
            Atom.to_string(result.status),
            "#{result.duration_ms}ms",
            DateTime.to_iso8601(result.timestamp)
          ]
        end)
    }

    {:ok, widget_data}
  rescue
    # ZERO:RESCUE_OK - results widget formats ETS test-result records (Atom.to_string on stored
    # status) whose shape isn't statically guaranteed here; must survive drift without crashing
    error ->
      {:error, {:results_widget_error, inspect(error)}}
  end

  @impl true
  def get_widget_data(:execution_status, _params) do
    status = TestRunner.get_test_status()

    status_data = %{
      status: status.status,
      progress: status.progress,
      current_app: status.current_app,
      current_test: status.current_test
    }

    {:ok, status_data}
  rescue
    # ZERO:RESCUE_OK - execution-status widget must survive TestRunner GenServer/ETS shape drift
    # without crashing the dashboard render
    error ->
      {:error, {:execution_status_error, inspect(error)}}
  end

  @impl true
  def get_widget_data(_widget_type, _params), do: {:error, :unknown_widget_type}

  @impl true
  def search(query) when is_binary(query) and query != "" do
    results =
      TestRunner.get_test_results()
      |> Enum.filter(fn result ->
        String.contains?(String.downcase(result.test_name), String.downcase(query)) or
          String.contains?(String.downcase(result.app), String.downcase(query)) or
          (result.failure_reason && String.contains?(String.downcase(result.failure_reason), String.downcase(query)))
      end)
      |> Enum.take(50)

    formatted_results =
      Enum.map(results, fn result ->
        %{
          title: "#{result.test_name} (#{result.app})",
          status: result.status,
          duration: "#{result.duration_ms}ms",
          description: result.failure_reason || "Test #{result.status}",
          url: "/dev/tests/#{result.app}?test=#{result.test_name}",
          timestamp: result.timestamp
        }
      end)

    {:ok, formatted_results}
  rescue
    # ZERO:RESCUE_OK - search filters ETS test-result records (String.contains?/downcase on
    # potentially non-binary stored fields); must survive drift without crashing the dashboard
    error ->
      {:error, {:search_error, inspect(error)}}
  end

  @impl true
  def search(_query), do: {:ok, []}

  @impl true
  def get_performance_metrics do
    stats = TestRunner.get_test_stats()
    status = TestRunner.get_test_status()

    %{
      # Would be tracked by performance monitor
      last_response_time: 0,
      memory_usage: :erlang.memory(:processes),
      tests_executed: stats.total,
      avg_test_duration: stats.avg_duration,
      runner_active: status.status != :idle,
      success_rate: if(stats.total > 0, do: stats.passed / stats.total * 100, else: 100)
    }
  rescue
    # ZERO:RESCUE_OK - performance-metrics tile must never crash the dashboard; falls back to
    # zeroed metrics on any TestRunner/ETS failure
    _error ->
      %{last_response_time: 0, memory_usage: 0, error: true}
  end
end
