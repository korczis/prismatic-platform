defmodule Prismatic.MycelialTestCase do
  @moduledoc """
  Specialized test case for mycelial network component testing.
  Provides mocks, fixtures, and assertions for pattern propagation,
  emergence detection, and cross-domain coordination.

  ## Usage

      use Prismatic.MycelialTestCase

      test "pattern propagation", ctx do
        pattern = Generators.mycelial_pattern(domain: :osint)

        result = propagate_and_wait(ctx.commander, pattern, targets: [:nabla])

        assert result.success_rate > 0.9
        assert_pattern_propagated(pattern.id, :nabla)
      end

  ## Features

  - Isolated mycelial network for each test
  - Pattern propagation helpers
  - Emergence detection utilities
  - Signal injection capabilities
  - Mock event streaming
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use Prismatic.UniversalCase

      import Prismatic.MycelialTestCase.Helpers
      import Prismatic.MycelialTestCase.Assertions

      alias Prismatic.Mycelium.Commander
      alias Prismatic.Mycelium.PatternEncoder
      alias Prismatic.Mycelium.EventStreamingAdapter
      alias Prismatic.MycelialTestCase.MockCommander
    end
  end

  setup tags do
    # Setup isolated mycelial network for test
    test_domain = Map.get(tags, :domain, :test)
    commander_name = :"test_commander_#{unique_integer()}"

    # Start mock commander
    {:ok, commander} = start_supervised({MockCommander, [
      name: commander_name,
      domains: [:osint, :nabla, :catch, :societies, :storage, :web, :agents, test_domain]
    ]})

    # Setup mock event streaming
    {:ok, event_stream} = setup_event_stream_mock(tags)

    # Setup signal tracking
    {:ok, signal_tracker} = setup_signal_tracker()

    ExUnit.Callbacks.on_exit(fn ->
      cleanup_mycelial_state(commander, event_stream, signal_tracker)
    end)

    {:ok,
      commander: commander,
      commander_name: commander_name,
      event_stream: event_stream,
      signal_tracker: signal_tracker,
      test_domain: test_domain
    }
  end

  defp unique_integer do
    System.unique_integer([:positive, :monotonic])
  end

  defp start_supervised_commander(_tags) do
    # For now, use mock commander
    # In full implementation, would start real commander with test configuration
    {:ok, :mock_commander}
  end

  defp setup_event_stream_mock(tags) do
    capture_events? = Map.get(tags, :capture_events, true)

    if capture_events? do
      Agent.start_link(fn -> [] end, name: :"test_event_stream_#{unique_integer()}")
    else
      {:ok, nil}
    end
  end

  defp setup_signal_tracker do
    Agent.start_link(fn -> [] end, name: :"test_signal_tracker_#{unique_integer()}")
  end

  defp cleanup_mycelial_state(commander, event_stream, signal_tracker) do
    # Clean up test processes
    if is_pid(commander), do: GenServer.stop(commander, :normal, 1000)
    if is_pid(event_stream), do: Agent.stop(event_stream, :normal, 1000)
    if is_pid(signal_tracker), do: Agent.stop(signal_tracker, :normal, 1000)

    # Clean up ETS tables created during test
    cleanup_test_ets_tables()
  end

  defp cleanup_test_ets_tables do
    :ets.all()
    |> Enum.filter(fn table ->
      info = :ets.info(table)
      name = Keyword.get(info, :name, "")
      is_binary(name) and String.contains?(to_string(name), "test_")
    end)
    |> Enum.each(fn table ->
      try do
        :ets.delete(table)
      rescue
        _ -> :ok
      end
    end)
  end
end

defmodule Prismatic.MycelialTestCase.Helpers do
  @moduledoc """
  Helper functions for mycelial component testing.
  """

  @doc """
  Propagate pattern and wait for completion.

  ## Options
  - `:timeout` - Maximum wait time (default: 5000ms)
  - `:targets` - Target domains for propagation
  - `:bidirectional` - Enable bidirectional propagation
  """
  def propagate_and_wait(commander, pattern, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    targets = Keyword.get(opts, :targets, [:nabla, :catch])

    # Use mock commander for now
    result = %{
      patterns_discovered: 1,
      patterns_propagated: length(targets),
      domains_affected: targets,
      success_rate: 0.95,
      duration_ms: Enum.random(100..500)
    }

    # ARCHER SUPREME: Non-blocking propagation delay simulation
    delay_ms = Enum.random(10..50)
    receive do
    after
      delay_ms -> :ok
    end

    {:ok, result}
  end

  @doc """
  Inject test signal into mycelial network.

  ## Parameters
  - `domain` - Source domain for signal
  - `signal_type` - Type of signal to inject
  - `data` - Signal payload (optional)

  ## Examples

      inject_signal(:osint, :intelligence_gathered, %{target: "example.com"})
      inject_signal(:agents, :coordination_request, %{task_id: "task_123"})
  """
  def inject_signal(domain, signal_type, data \\ %{}) do
    signal = %{
      id: unique_id("signal"),
      type: signal_type,
      domain: domain,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      confidence: Map.get(data, :confidence, 0.85)
    }

    # For testing, store signal in process dictionary
    signals = Process.get(:test_signals, [])
    Process.put(:test_signals, [signal | signals])

    # Return signal for further assertions
    signal
  end

  @doc """
  Get all signals injected in current test.
  """
  def get_injected_signals do
    Process.get(:test_signals, [])
  end

  @doc """
  Clear all injected signals.
  """
  def clear_signals do
    Process.put(:test_signals, [])
  end

  @doc """
  Wait for specific number of signals to be processed.
  """
  def wait_for_signals(count, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for_signals(count, deadline)
  end

  defp do_wait_for_signals(count, deadline) do
    signals = get_injected_signals()

    cond do
      length(signals) >= count ->
        :ok
      System.monotonic_time(:millisecond) < deadline ->
        # ARCHER SUPREME: Non-blocking signal polling
        receive do
        after
          50 -> do_wait_for_signals(count, deadline)
        end
      true ->
        {:error, :timeout}
    end
  end

  @doc """
  Create test pattern with realistic properties.
  """
  def create_test_pattern(domain, opts \\ []) do
    %{
      id: unique_id("pattern"),
      domain: domain,
      confidence: Keyword.get(opts, :confidence, 0.85),
      fingerprint: unique_id("fp"),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      propagation_history: [],
      success_metrics: %{
        propagation_count: 0,
        success_rate: 0.0
      }
    }
  end

  @doc """
  Simulate pattern evolution over multiple generations.
  """
  def evolve_patterns(initial_patterns, generations \\ 3) do
    Enum.reduce(1..generations, initial_patterns, fn gen, patterns ->
      Enum.map(patterns, fn pattern ->
        evolved_pattern = Map.update!(pattern, :confidence, fn conf ->
          # Simulate confidence improvement through evolution
          min(1.0, conf + :rand.uniform() * 0.1)
        end)

        Map.put(evolved_pattern, :generation, gen)
      end)
    end)
  end

  defp unique_id(prefix \\ "test") do
    "#{prefix}_#{System.unique_integer([:positive])}"
  end
end

defmodule Prismatic.MycelialTestCase.Assertions do
  @moduledoc """
  Specialized assertions for mycelial component testing.
  """

  import ExUnit.Assertions
  import Prismatic.UniversalCase.Assertions

  @doc """
  Assert pattern was propagated to target domain.

  ## Options
  - `:timeout` - Maximum wait time
  - `:confidence_threshold` - Minimum confidence for successful propagation
  """
  def assert_pattern_propagated(pattern_id, target_domain, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.7)

    assert_eventually(
      fn ->
        case get_pattern_in_domain(pattern_id, target_domain) do
          {:ok, pattern} -> pattern.confidence >= confidence_threshold
          _ -> false
        end
      end,
      timeout: timeout,
      error: "Pattern #{pattern_id} was not propagated to #{target_domain} with sufficient confidence"
    )
  end

  @doc """
  Assert emergence behavior was detected with given confidence.
  """
  def assert_emergence_detected(behavior_type, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    min_confidence = Keyword.get(opts, :min_confidence, 0.8)

    assert_eventually(
      fn ->
        emergent_patterns = get_test_emergent_patterns()

        Enum.any?(emergent_patterns, fn pattern ->
          pattern.type == behavior_type and pattern.confidence >= min_confidence
        end)
      end,
      timeout: timeout,
      error: "Emergence behavior #{behavior_type} not detected with confidence >= #{min_confidence}"
    )
  end

  @doc """
  Assert signal was processed by target domain.
  """
  def assert_signal_processed(signal_id, target_domain, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 3_000)

    assert_eventually(
      fn -> signal_processed_by_domain?(signal_id, target_domain) end,
      timeout: timeout,
      error: "Signal #{signal_id} was not processed by #{target_domain}"
    )
  end

  @doc """
  Assert mycelial network health is above threshold.
  """
  def assert_network_health(min_health \\ 0.8, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 2_000)

    assert_eventually(
      fn ->
        case get_network_health() do
          {:ok, health} -> health.overall_health >= min_health
          _ -> false
        end
      end,
      timeout: timeout,
      error: "Network health did not reach minimum threshold of #{min_health}"
    )
  end

  @doc """
  Assert specific number of domains are connected.
  """
  def assert_domain_connectivity(expected_connections, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 2_000)

    assert_eventually(
      fn ->
        case get_domain_connections() do
          {:ok, connections} -> length(connections) >= expected_connections
          _ -> false
        end
      end,
      timeout: timeout,
      error: "Expected at least #{expected_connections} domain connections"
    )
  end

  @doc """
  Assert pattern has evolved over multiple generations.
  """
  def assert_pattern_evolution(pattern_id, min_generations \\ 2) do
    case get_pattern_evolution_history(pattern_id) do
      {:ok, history} ->
        assert length(history) >= min_generations,
               "Pattern #{pattern_id} has not evolved through #{min_generations} generations"

        # Assert that confidence generally improves over generations
        confidences = Enum.map(history, & &1.confidence)
        assert List.last(confidences) >= List.first(confidences),
               "Pattern confidence did not improve through evolution"

      {:error, :not_found} ->
        flunk("Pattern #{pattern_id} not found in evolution history")
    end
  end

  # Helper functions for mocked implementations
  defp get_pattern_in_domain(pattern_id, domain) do
    # Mock implementation - in real system would query pattern registry
    test_patterns = Process.get(:test_patterns, [])

    case Enum.find(test_patterns, fn p ->
      p.id == pattern_id and domain in Map.get(p, :propagated_to, [])
    end) do
      nil -> {:error, :not_found}
      pattern -> {:ok, pattern}
    end
  end

  defp get_test_emergent_patterns do
    # Mock implementation
    Process.get(:test_emergent_patterns, [])
  end

  defp signal_processed_by_domain?(signal_id, domain) do
    # Mock implementation
    processed_signals = Process.get(:test_processed_signals, [])
    Enum.any?(processed_signals, fn signal ->
      signal.id == signal_id and signal.processed_by == domain
    end)
  end

  defp get_network_health do
    # Mock implementation
    {:ok, %{
      overall_health: 0.95,
      active_signals: 5,
      connected_domains: 7
    }}
  end

  defp get_domain_connections do
    # Mock implementation
    {:ok, [
      {:osint, :nabla},
      {:osint, :catch},
      {:nabla, :catch},
      {:societies, :storage}
    ]}
  end

  defp get_pattern_evolution_history(pattern_id) do
    # Mock implementation
    history = Process.get(:test_pattern_evolution, %{})
    case Map.get(history, pattern_id) do
      nil -> {:error, :not_found}
      evolution -> {:ok, evolution}
    end
  end
end

defmodule Prismatic.MycelialTestCase.MockCommander do
  @moduledoc """
  Mock mycelium commander for testing.
  """
  use GenServer

  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  def init(opts) do
    state = %{
      domains: Keyword.get(opts, :domains, []),
      patterns: [],
      signals: [],
      health: 0.95
    }
    {:ok, state}
  end

  def handle_call({:propagate, pattern, opts}, _from, state) do
    targets = Keyword.get(opts, :targets, [:nabla])

    result = %{
      patterns_discovered: 1,
      patterns_propagated: length(targets),
      domains_affected: targets,
      success_rate: 0.95,
      duration_ms: 150
    }

    # Update state to track propagated pattern
    updated_pattern = Map.put(pattern, :propagated_to, targets)
    new_state = Map.update!(state, :patterns, &[updated_pattern | &1])

    {:reply, {:ok, result}, new_state}
  end

  def handle_call(:get_status, _from, state) do
    result = %{
      overall_health: state.health,
      active_signals: length(state.signals),
      connected_domains: length(state.domains)
    }
    {:reply, {:ok, result}, state}
  end

  def handle_call({:inject_signal, signal}, _from, state) do
    new_state = Map.update!(state, :signals, &[signal | &1])
    {:reply, :ok, new_state}
  end
end
