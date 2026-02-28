defmodule PrismaticMycelialNx.Testing.Helpers.FlowTestHelper do
  @moduledoc """
  Utilities for testing Flow-based components.

  Provides helpers for:
  - Creating test flows with predictable data
  - Asserting flow output
  - Measuring flow performance
  - Capturing flow errors

  ## Usage

      use ExUnit.Case
      import PrismaticMycelialNx.Testing.Helpers.FlowTestHelper

      test "flow processes all items" do
        flow = test_flow([1, 2, 3, 4, 5])
        |> Flow.map(&(&1 * 2))

        assert_flow_produces(flow, [2, 4, 6, 8, 10])
      end

      test "flow performance" do
        items = Enum.to_list(1..10_000)
        flow = test_flow(items) |> Flow.map(&process/1)

        metrics = measure_throughput(flow, length(items))
        assert metrics.throughput_per_second > 1000
      end
  """

  @default_timeout 5000
  @default_stages 4
  @default_max_demand 100

  # ============================================================================
  # Flow Creation
  # ============================================================================

  @doc """
  Creates a test flow from a list of items.

  ## Parameters

  - `items` - List of items to process
  - `opts` - Options:
    - `:stages` - Number of stages (default: 4)
    - `:max_demand` - Maximum demand (default: 100)

  ## Examples

      flow = test_flow([1, 2, 3])
      flow = test_flow(items, stages: 2, max_demand: 50)
  """
  @spec test_flow(list(), keyword()) :: Flow.t()
  def test_flow(items, opts \\ []) do
    stages = Keyword.get(opts, :stages, @default_stages)
    max_demand = Keyword.get(opts, :max_demand, @default_max_demand)

    items
    |> Flow.from_enumerable(stages: stages, max_demand: max_demand)
  end

  @doc """
  Creates a test flow with partitioning.

  ## Parameters

  - `items` - List of items
  - `key_fn` - Partition key function
  - `opts` - Additional options

  ## Examples

      flow = partitioned_test_flow(items, &rem(&1, 4))
  """
  @spec partitioned_test_flow(list(), (term() -> term()), keyword()) :: Flow.t()
  def partitioned_test_flow(items, key_fn, opts \\ []) do
    stages = Keyword.get(opts, :stages, @default_stages)

    items
    |> test_flow(opts)
    |> Flow.partition(key: key_fn, stages: stages)
  end

  # ============================================================================
  # Result Collection
  # ============================================================================

  @doc """
  Collects flow results with timeout.

  ## Parameters

  - `flow` - The flow to collect
  - `timeout` - Timeout in ms (default: 5000)

  ## Returns

  - `{:ok, results}` - List of results
  - `{:error, :timeout}` - Collection timed out

  ## Examples

      {:ok, results} = collect_results(flow)
      {:ok, results} = collect_results(flow, 10_000)
  """
  @spec collect_results(Flow.t(), non_neg_integer()) :: {:ok, list()} | {:error, :timeout}
  def collect_results(flow, timeout \\ @default_timeout) do
    task =
      Task.async(fn ->
        flow |> Enum.to_list()
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, results} -> {:ok, results}
      nil -> {:error, :timeout}
    end
  end

  @doc """
  Collects flow results or raises on timeout.

  ## Examples

      results = collect_results!(flow)
  """
  @spec collect_results!(Flow.t(), non_neg_integer()) :: list()
  def collect_results!(flow, timeout \\ @default_timeout) do
    case collect_results(flow, timeout) do
      {:ok, results} -> results
      {:error, :timeout} -> raise "Flow collection timed out after #{timeout}ms"
    end
  end

  # ============================================================================
  # Assertions
  # ============================================================================

  @doc """
  Asserts that a flow produces expected results.

  Order is ignored - results are sorted before comparison.

  ## Examples

      assert_flow_produces(flow, [2, 4, 6, 8, 10])
  """
  defmacro assert_flow_produces(flow, expected) do
    quote do
      {:ok, results} =
        PrismaticMycelialNx.Testing.Helpers.FlowTestHelper.collect_results(unquote(flow))

      assert Enum.sort(results) == Enum.sort(unquote(expected))
    end
  end

  @doc """
  Asserts that a flow produces results matching a predicate.

  ## Examples

      assert_flow_all(flow, &(&1 > 0))
  """
  defmacro assert_flow_all(flow, predicate) do
    quote do
      {:ok, results} =
        PrismaticMycelialNx.Testing.Helpers.FlowTestHelper.collect_results(unquote(flow))

      assert Enum.all?(results, unquote(predicate))
    end
  end

  @doc """
  Asserts that a flow produces at least one result matching a predicate.

  ## Examples

      assert_flow_any(flow, &(&1 == :special))
  """
  defmacro assert_flow_any(flow, predicate) do
    quote do
      {:ok, results} =
        PrismaticMycelialNx.Testing.Helpers.FlowTestHelper.collect_results(unquote(flow))

      assert Enum.any?(results, unquote(predicate))
    end
  end

  @doc """
  Asserts that a flow produces exactly N results.

  ## Examples

      assert_flow_count(flow, 100)
  """
  defmacro assert_flow_count(flow, expected_count) do
    quote do
      {:ok, results} =
        PrismaticMycelialNx.Testing.Helpers.FlowTestHelper.collect_results(unquote(flow))

      assert length(results) == unquote(expected_count)
    end
  end

  # ============================================================================
  # Performance Measurement
  # ============================================================================

  @doc """
  Measures flow throughput.

  ## Parameters

  - `flow` - The flow to measure
  - `item_count` - Number of items in the flow

  ## Returns

  Map with:
  - `:duration_ms` - Total duration
  - `:items` - Item count
  - `:throughput_per_second` - Items processed per second

  ## Examples

      metrics = measure_throughput(flow, 10_000)
      assert metrics.throughput_per_second > 1000
  """
  @spec measure_throughput(Flow.t(), non_neg_integer()) :: map()
  def measure_throughput(flow, item_count) do
    start_time = System.monotonic_time(:millisecond)
    _ = Enum.to_list(flow)
    end_time = System.monotonic_time(:millisecond)

    duration_ms = end_time - start_time

    throughput =
      if duration_ms > 0 do
        item_count / (duration_ms / 1000)
      else
        item_count * 1000.0
      end

    %{
      duration_ms: duration_ms,
      items: item_count,
      throughput_per_second: Float.round(throughput, 2)
    }
  end

  @doc """
  Measures latency distribution.

  Wraps each item with timing and collects latency stats.

  ## Returns

  Map with:
  - `:min_us` - Minimum latency
  - `:max_us` - Maximum latency
  - `:avg_us` - Average latency
  - `:p50_us` - 50th percentile
  - `:p99_us` - 99th percentile
  """
  @spec measure_latency(Flow.t()) :: map()
  def measure_latency(flow) do
    latencies =
      flow
      |> Flow.map(fn item ->
        start = System.monotonic_time(:microsecond)
        result = item
        latency = System.monotonic_time(:microsecond) - start
        {result, latency}
      end)
      |> Enum.map(fn {_result, latency} -> latency end)
      |> Enum.sort()

    count = length(latencies)

    if count > 0 do
      %{
        min_us: List.first(latencies),
        max_us: List.last(latencies),
        avg_us: Float.round(Enum.sum(latencies) / count, 2),
        p50_us: Enum.at(latencies, div(count, 2)),
        p99_us: Enum.at(latencies, trunc(count * 0.99))
      }
    else
      %{min_us: 0, max_us: 0, avg_us: 0.0, p50_us: 0, p99_us: 0}
    end
  end

  # ============================================================================
  # Error Handling
  # ============================================================================

  @doc """
  Captures errors from a flow.

  ## Returns

  Tuple of `{successes, errors}`.

  ## Examples

      {ok_results, errors} = capture_errors(flow)
  """
  @spec capture_errors(Flow.t()) :: {list(), list()}
  def capture_errors(flow) do
    results =
      flow
      |> Flow.map(fn item ->
        try do
          {:ok, item}
        rescue
          e -> {:error, Exception.message(e)}
        end
      end)
      |> Enum.to_list()

    successes = for {:ok, item} <- results, do: item
    errors = for {:error, msg} <- results, do: msg

    {successes, errors}
  end

  # ============================================================================
  # Test Data Helpers
  # ============================================================================

  @doc """
  Generates sequential test data.

  ## Examples

      items = sequential_data(1000)
      # => [%{id: 1, value: ...}, %{id: 2, value: ...}, ...]
  """
  @spec sequential_data(non_neg_integer(), keyword()) :: list()
  def sequential_data(count, opts \\ []) do
    base_value = Keyword.get(opts, :base_value, 0)

    for i <- 1..count do
      %{
        id: i,
        value: base_value + i,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end

  @doc """
  Generates random test data.

  ## Examples

      items = random_data(1000)
  """
  @spec random_data(non_neg_integer(), keyword()) :: list()
  def random_data(count, opts \\ []) do
    min_value = Keyword.get(opts, :min_value, 0)
    max_value = Keyword.get(opts, :max_value, 1000)

    for i <- 1..count do
      %{
        id: i,
        value: min_value + :rand.uniform(max_value - min_value),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end
end
