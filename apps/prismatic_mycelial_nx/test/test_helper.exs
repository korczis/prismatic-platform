# Test helper for PrismaticMycelialNx
# =============================================================================
#
# Test Infrastructure Configuration
# =============================================================================

# Start ExUnit with default configuration
ExUnit.start()

# Configure ExUnit for different test environments
ExUnit.configure(
  exclude: [:skip, :benchmark],
  formatters: [ExUnit.CLIFormatter],
  max_failures: :infinity,
  timeout: 60_000,
  capture_log: true,
  colors: [enabled: true],
  trace: false
)

# =============================================================================
# Property Test Configuration
# =============================================================================

if Code.ensure_loaded?(ExUnitProperties) do
  # Configure StreamData for property tests
  Application.put_env(:stream_data, :max_runs, 100)
  Application.put_env(:stream_data, :initial_size, 1)
  Application.put_env(:stream_data, :max_size, 100)
end

# =============================================================================
# Test Support Modules
# =============================================================================

defmodule PrismaticMycelialNx.TestCase do
  @moduledoc """
  Base test case module for Mycelial NX tests.

  ## Usage

      defmodule MyTest do
        use PrismaticMycelialNx.TestCase
        # ...
      end
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      # Import common test helpers
      import PrismaticMycelialNx.TestCase.Helpers

      # Alias common modules
      alias PrismaticMycelialNx.Graph.{DAG, Node, Edge}
      alias PrismaticMycelialNx.Cache.{Store, Hasher}
      alias PrismaticMycelialNx.Pipeline.{Producer, Processor, Consumer, Event}
      alias PrismaticMycelialNx.Testing.Generators, as: Gen
    end
  end

  setup _tags do
    # Common setup for all tests
    {:ok, started_at: System.monotonic_time(:millisecond)}
  end
end

defmodule PrismaticMycelialNx.TestCase.Helpers do
  @moduledoc """
  Common test helper functions.
  """

  @doc """
  Creates a test DAG with the given size and edge probability.
  """
  @spec create_test_dag(keyword()) :: PrismaticMycelialNx.Graph.DAG.t()
  def create_test_dag(opts \\ []) do
    size = Keyword.get(opts, :size, 10)
    density = Keyword.get(opts, :density, 0.3)

    alias PrismaticMycelialNx.Graph.{DAG, Node, Edge}

    nodes = for i <- 1..size, do: Node.new("node-#{i}")

    edges =
      for i <- 1..(size - 1),
          j <- (i + 1)..size,
          :rand.uniform() < density do
        Edge.new("node-#{i}", "node-#{j}")
      end

    dag = DAG.new()

    dag =
      Enum.reduce(nodes, dag, fn node, acc ->
        case DAG.add_node(acc, node) do
          {:ok, new_dag} -> new_dag
          _ -> acc
        end
      end)

    Enum.reduce(edges, dag, fn edge, acc ->
      case DAG.add_edge(acc, edge.source, edge.target) do
        {:ok, new_dag} -> new_dag
        _ -> acc
      end
    end)
  end

  @doc """
  Starts a test cache with a unique name.
  """
  @spec start_test_cache(keyword()) :: {:ok, atom()}
  def start_test_cache(opts \\ []) do
    name = Keyword.get(opts, :name, :"test_cache_#{System.unique_integer([:positive])}")
    {:ok, _pid} = PrismaticMycelialNx.Cache.Store.start_link(name: name)
    {:ok, name}
  end

  @doc """
  Creates test events for pipeline testing.
  """
  @spec create_test_events(non_neg_integer(), keyword()) :: [PrismaticMycelialNx.Pipeline.Event.t()]
  def create_test_events(count, opts \\ []) do
    type = Keyword.get(opts, :type, :test)
    domain = Keyword.get(opts, :domain, :test)

    for i <- 1..count do
      PrismaticMycelialNx.Pipeline.Event.new(
        type: type,
        data: %{index: i, domain: domain}
      )
    end
  end

  @doc """
  Waits for a condition with timeout.
  """
  @spec wait_for((() -> boolean()), keyword()) :: :ok | {:error, :timeout}
  def wait_for(condition_fn, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    interval = Keyword.get(opts, :interval, 50)

    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for(condition_fn, deadline, interval)
  end

  defp do_wait_for(condition_fn, deadline, interval) do
    if System.monotonic_time(:millisecond) > deadline do
      {:error, :timeout}
    else
      if condition_fn.() do
        :ok
      else
        Process.sleep(interval)
        do_wait_for(condition_fn, deadline, interval)
      end
    end
  end

  @doc """
  Asserts that a process eventually exits.
  """
  @spec assert_process_exits(pid(), timeout()) :: :ok
  def assert_process_exits(pid, timeout \\ 5000) do
    ref = Process.monitor(pid)

    receive do
      {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
    after
      timeout ->
        Process.demonitor(ref, [:flush])
        raise ExUnit.AssertionError, message: "Process #{inspect(pid)} did not exit within #{timeout}ms"
    end
  end

  @doc """
  Captures telemetry events during test execution.
  """
  @spec capture_telemetry([atom()], (() -> any())) :: {any(), [map()]}
  def capture_telemetry(event_names, fun) when is_list(event_names) and is_function(fun, 0) do
    parent = self()
    ref = make_ref()

    handler_id = {__MODULE__, ref}

    :telemetry.attach_many(
      handler_id,
      event_names,
      fn event, measurements, metadata, _ ->
        send(parent, {ref, :telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    try do
      result = fun.()

      # Collect all events
      events = collect_events(ref, [])

      {result, events}
    after
      :telemetry.detach(handler_id)
    end
  end

  defp collect_events(ref, acc) do
    receive do
      {^ref, :telemetry_event, event, measurements, metadata} ->
        collect_events(ref, [%{event: event, measurements: measurements, metadata: metadata} | acc])
    after
      0 ->
        Enum.reverse(acc)
    end
  end
end

# =============================================================================
# Test Tags Documentation
# =============================================================================
#
# Available test tags:
#
#   @tag :unit         - Unit tests (default, always run)
#   @tag :property     - Property-based tests using StreamData
#   @tag :benchmark    - Performance benchmark tests
#   @tag :integration  - Integration tests (Flow/Broadway)
#   @tag :contract     - Contract/behavior tests
#   @tag :crdt         - CRDT-specific tests
#   @tag :slow         - Slow-running tests
#   @tag :skip         - Skipped tests
#
# To run specific tags:
#
#   mix test --only property
#   mix test --exclude benchmark
#   mix test --include integration
#
# =============================================================================
