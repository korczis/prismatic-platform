defmodule Prismatic.Test.OrchestratorCase do
  @moduledoc """
  Test case template for mycelial orchestrator E2E testing.

  Provides:
  - Automatic setup/teardown for event capture
  - Common fixtures and test data
  - Helper functions for orchestrator testing
  - Performance profiling utilities

  ## Usage

      defmodule Prismatic.MyOrchestratorE2ETest do
        use Prismatic.Test.OrchestratorCase

        test "orchestrator emits lifecycle events" do
          # Test automatically subscribed to runtime events
          {:ok, result} = MyOrchestrator.execute(valid_params())

          assert_receive_event(:step_enqueued)
          assert_receive_event(:step_started)
          assert_receive_event(:step_finished)
        end
      end
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import Prismatic.Test.EventCaptureHelper
      import Prismatic.Test.OrchestratorCase

      # Automatically subscribe to runtime events for all tests
      setup do
        :ok = subscribe_to_runtime_events()

        on_exit(fn ->
          # Clean up any remaining events in mailbox
          flush_runtime_events()
          unsubscribe_from_runtime_events()
        end)

        :ok
      end
    end
  end

  setup tags do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)

    unless tags[:async] do
      Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, {:shared, self()})
    end

    :ok
  end

  @doc """
  Flushes all pending runtime events from the mailbox.

  Useful for cleanup between tests or test sections.
  """
  def flush_runtime_events do
    receive do
      {:runtime_event, _, _} -> flush_runtime_events()
    after
      0 -> :ok
    end
  end

  @doc """
  Waits for the orchestrator to reach a specific state.

  Polls the orchestrator state until condition is met or timeout.

  ## Examples

      wait_for_state(orchestrator_pid, fn state ->
        state.status == :idle
      end)
  """
  def wait_for_state(pid, condition_fn, opts \\ []) when is_function(condition_fn, 1) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    poll_interval = Keyword.get(opts, :poll_interval, 100)

    wait_for_state_impl(pid, condition_fn, timeout, poll_interval)
  end

  defp wait_for_state_impl(pid, condition_fn, timeout, poll_interval)
       when timeout > 0 do
    try do
      state = :sys.get_state(pid)

      if condition_fn.(state) do
        {:ok, state}
      else
        # Non-blocking AsyncQueue Retry Pattern with Process.send_after
        # Instead of Process.sleep which blocks, schedule async retry message
        receive do
          :retry_state_check ->
            wait_for_state_impl(pid, condition_fn, timeout - poll_interval, poll_interval)
        after
          poll_interval ->
            wait_for_state_impl(pid, condition_fn, timeout - poll_interval, poll_interval)
        end
      end
    rescue
      _error ->
        {:error, :process_not_available}
    end
  end

  defp wait_for_state_impl(_pid, _condition_fn, _timeout, _poll_interval) do
    {:error, :timeout}
  end

  @doc """
  Executes a function and measures its execution time.

  Returns `{duration_ms, result}`.

  ## Examples

      {duration, result} = measure(fn ->
        MyOrchestrator.execute(params)
      end)

      assert duration < 1000, "Execution took #{duration}ms (expected < 1000ms)"
  """
  def measure(fun) when is_function(fun, 0) do
    {duration_micros, result} = :timer.tc(fun)
    duration_ms = duration_micros / 1000
    {duration_ms, result}
  end

  @doc """
  Runs a performance benchmark for an orchestrator operation.

  Executes the operation N times and returns performance metrics.

  ## Options

  - `:iterations` - Number of iterations to run (default: 100)
  - `:warmup` - Number of warmup iterations (default: 10)

  ## Returns

  Map with performance metrics:
  - `:mean` - Mean execution time (ms)
  - `:median` - Median execution time (ms)
  - `:p95` - 95th percentile (ms)
  - `:p99` - 99th percentile (ms)
  - `:min` - Minimum execution time (ms)
  - `:max` - Maximum execution time (ms)
  - `:throughput` - Operations per second

  ## Examples

      metrics = benchmark(fn -> MyOrchestrator.execute(params) end, iterations: 100)

      assert metrics.mean < 100, "Mean latency: \#{metrics.mean}ms"
      assert metrics.throughput > 10, "Throughput: \#{metrics.throughput} ops/sec"
  """
  def benchmark(fun, opts \\ []) when is_function(fun, 0) do
    iterations = Keyword.get(opts, :iterations, 100)
    warmup = Keyword.get(opts, :warmup, 10)

    # Warmup
    Enum.each(1..warmup, fn _ -> fun.() end)

    # Collect timing samples
    durations =
      Enum.map(1..iterations, fn _ ->
        {duration_ms, _result} = measure(fun)
        duration_ms
      end)

    # Calculate statistics
    sorted_durations = Enum.sort(durations)
    total_duration = Enum.sum(durations)

    %{
      mean: total_duration / iterations,
      median: percentile(sorted_durations, 0.5),
      p95: percentile(sorted_durations, 0.95),
      p99: percentile(sorted_durations, 0.99),
      min: Enum.min(durations),
      max: Enum.max(durations),
      throughput: iterations / (total_duration / 1000)
    }
  end

  defp percentile(sorted_list, p) do
    index = round(length(sorted_list) * p) - 1
    index = max(0, min(index, length(sorted_list) - 1))
    Enum.at(sorted_list, index)
  end

  @doc """
  Creates a unique test ID for orchestrator runs.

  Useful for ensuring test isolation.

  ## Examples

      run_id = test_id("societies")
      # => "test-societies-12345678"
  """
  def test_id(prefix \\ "test") do
    random_suffix = :rand.uniform(100_000_000)
    "#{prefix}-#{random_suffix}"
  end

  @doc """
  Asserts that orchestrator metrics meet expected thresholds.

  ## Examples

      assert_performance_metrics(metrics,
        mean: [:<, 100],
        p95: [:<, 200],
        throughput: [:>, 10]
      )
  """
  def assert_performance_metrics(metrics, expectations) do
    Enum.each(expectations, fn {metric, [operator, threshold]} ->
      value = Map.get(metrics, metric)

      passes =
        case operator do
          :< -> value < threshold
          :> -> value > threshold
          :<= -> value <= threshold
          :>= -> value >= threshold
          :== -> value == threshold
        end

      unless passes do
        ExUnit.Assertions.flunk("""
        Performance metric '#{metric}' failed:
        Expected: #{metric} #{operator} #{threshold}
        Actual: #{metric} = #{value}

        All metrics:
        #{inspect(metrics, pretty: true)}
        """)
      end
    end)
  end

  @doc """
  Verifies that Runtime.Coordinator state reflects orchestrator execution.

  ## Examples

      verify_coordinator_state(run_id, fn state ->
        assert Map.has_key?(state.active_runs, run_id)
        assert state.total_events > 0
      end)
  """
  def verify_coordinator_state(run_id, assertion_fun) when is_function(assertion_fun, 1) do
    # Get coordinator state (if running)
    case Process.whereis(Prismatic.Runtime.Coordinator) do
      nil ->
        ExUnit.Assertions.flunk("""
        Runtime.Coordinator is not running.

        Make sure the coordinator is started in your test setup.
        """)

      pid ->
        state = :sys.get_state(pid)
        assertion_fun.(state)
    end
  end

  @doc """
  Verifies that ReplayManager captured events for the given run_id.

  ## Examples

      verify_replay_timeline(run_id, fn timeline ->
        assert length(timeline) >= 3
        assert Enum.any?(timeline, &(&1.event_type == :step_finished))
      end)
  """
  def verify_replay_timeline(run_id, assertion_fun) when is_function(assertion_fun, 1) do
    case Prismatic.Runtime.ReplayManager.get_timeline(run_id) do
      {:ok, timeline} ->
        assertion_fun.(timeline)

      {:error, :not_found} ->
        ExUnit.Assertions.flunk("""
        No replay timeline found for run_id: #{run_id}

        Possible causes:
        - ReplayManager not capturing events
        - Events not yet persisted (try waiting longer)
        - run_id incorrect
        """)

      {:error, reason} ->
        ExUnit.Assertions.flunk("""
        Failed to retrieve replay timeline: #{inspect(reason)}
        """)
    end
  end

  @doc """
  Creates mock parameters for testing orchestrators.

  Returns a map with minimal valid parameters for orchestrator execution.
  Override in tests with merge/2 to customize.

  ## Examples

      params = mock_orchestrator_params()
      custom_params = Map.merge(params, %{timeout: 60_000})
  """
  def mock_orchestrator_params do
    %{
      test_id: test_id(),
      timeout: 30_000,
      priority: :normal,
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  @doc """
  Creates invalid parameters for testing error scenarios.
  """
  def invalid_orchestrator_params do
    %{
      test_id: nil,
      timeout: -1,
      invalid_field: "causes_error"
    }
  end
end
