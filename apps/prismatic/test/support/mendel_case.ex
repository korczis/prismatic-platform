defmodule Prismatic.MendelCase do
  @moduledoc """
  🧬 Mendel Test Case - Mycelial Testing Infrastructure

  Comprehensive testing framework for the Mendel ecosystem with living test patterns
  that evolve and adapt like a mycelial network.

  ## Mycelial Testing Principles 🍄

  1. **Living Tests**: Tests that adapt and evolve with system behavior
  2. **Symbiotic Validation**: Cross-component integration testing
  3. **Organic Growth**: Test coverage expands naturally with new features
  4. **Nutrient Flow**: Shared test utilities and data flows
  5. **Self-Healing**: Tests recover gracefully from component failures

  ## Test Categories

  ### Unit Tests
  - **Pure Functions**: Planner, Assignment logic
  - **GenServer Behavior**: Engine, Health, Telemetry
  - **State Transitions**: Circuit breakers, learning algorithms
  - **Data Transformations**: Metric aggregation, result normalization

  ### Integration Tests
  - **Component Coordination**: Engine → Registry → Dispatcher flows
  - **Health Monitoring**: Circuit breaker integration with components
  - **Telemetry Flow**: Event emission → aggregation → storage
  - **Dashboard Updates**: Real-time data flow to LiveView

  ### Property-Based Tests
  - **Plan Generation**: DAG validity, topological sorting
  - **Assignment Optimization**: Scoring algorithm properties
  - **Circuit Breaker Logic**: State transition correctness
  - **Metric Aggregation**: Statistical accuracy

  ### End-to-End Tests
  - **Complete Workflows**: Backlog → Plan → Execute → Learn
  - **Failure Recovery**: Component restart and state restoration
  - **Load Testing**: High-volume execution scenarios
  - **Hot-Swap Testing**: Code upgrade without downtime

  ## Kaktus Testing Philosophy 🌵

  Like a desert cactus, our tests are:
  - Resilient under stress (high load, failures, race conditions)
  - Resource-efficient (minimal setup, fast execution)
  - Self-sufficient (independent, isolated, deterministic)
  - Drought-resistant (work without external dependencies)
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use ExUnit.Case, async: true

      import Prismatic.MendelCase
      import Prismatic.MendelCase.Helpers
      import Prismatic.MendelCase.Factories
      import Prismatic.MendelCase.Assertions

      alias Prismatic.Mendel
      alias Prismatic.Mendel.{Assignment, Health, Planner, Telemetry}
      alias Prismatic.Mendel.MCP.{Dispatcher, Registry}

      # Test helpers
      require Logger
    end
  end

  setup tags do
    # Setup test context based on tags
    context = %{
      test_id: generate_test_id(),
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      tags: tags
    }

    # Conditional setup based on test requirements
    context = setup_test_environment(context, tags)

    {:ok, context}
  end

  # ===== Test Environment Setup =====

  @doc """
  Setup test environment based on test tags and requirements.
  """
  def setup_test_environment(context, tags) do
    context
    |> maybe_setup_mendel_engine(tags)
    |> maybe_setup_mcp_components(tags)
    |> maybe_setup_health_monitoring(tags)
    |> maybe_setup_telemetry(tags)
    |> maybe_setup_test_data(tags)
  end

  defp maybe_setup_mendel_engine(context, tags) do
    if Map.get(tags, :mendel_engine, false) do
      # Start test Mendel engine
      {:ok, pid} =
        start_supervised(
          {Prismatic.Mendel, [name: test_process_name(:mendel_engine, context.test_id)]}
        )

      Map.put(context, :mendel_engine_pid, pid)
    else
      context
    end
  end

  defp maybe_setup_mcp_components(context, tags) do
    if Map.get(tags, :mcp_components, false) do
      # Start MCP Registry and Dispatcher for testing
      {:ok, registry_pid} =
        start_supervised(
          {Prismatic.Mendel.MCP.Registry,
           [name: test_process_name(:mcp_registry, context.test_id)]}
        )

      {:ok, dispatcher_pid} =
        start_supervised(
          {Prismatic.Mendel.MCP.Dispatcher,
           [name: test_process_name(:mcp_dispatcher, context.test_id)]}
        )

      context
      |> Map.put(:mcp_registry_pid, registry_pid)
      |> Map.put(:mcp_dispatcher_pid, dispatcher_pid)
    else
      context
    end
  end

  defp maybe_setup_health_monitoring(context, tags) do
    if Map.get(tags, :health_monitoring, false) do
      # Start Health Monitor for testing
      {:ok, pid} =
        start_supervised(
          {Prismatic.Mendel.Health, [name: test_process_name(:health_monitor, context.test_id)]}
        )

      Map.put(context, :health_monitor_pid, pid)
    else
      context
    end
  end

  defp maybe_setup_telemetry(context, tags) do
    if Map.get(tags, :telemetry, false) do
      # Start Telemetry for testing
      {:ok, pid} =
        start_supervised(
          {Prismatic.Mendel.Telemetry, [name: test_process_name(:telemetry, context.test_id)]}
        )

      Map.put(context, :telemetry_pid, pid)
    else
      context
    end
  end

  defp maybe_setup_test_data(context, tags) do
    if Map.get(tags, :test_data, false) do
      # Generate test data based on requirements
      test_data = %{
        sample_backlog: generate_sample_backlog(),
        sample_tasks: generate_sample_tasks(),
        sample_metrics: generate_sample_metrics(),
        sample_tools: generate_sample_tools()
      }

      Map.put(context, :test_data, test_data)
    else
      context
    end
  end

  # ===== Test Utilities =====

  @doc """
  Generate unique test ID for process isolation.
  """
  def generate_test_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  @doc """
  Generate unique process name for test isolation.
  """
  def test_process_name(component, test_id) do
    :"#{component}_test_#{test_id}"
  end

  @doc """
  Wait for a process to reach a specific state.
  """
  def wait_for_state(pid, expected_state, timeout \\ 5000) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn loop ->
      current_time = System.monotonic_time(:millisecond)

      if current_time - start_time > timeout do
        {:error, :timeout}
      else
        try do
          state = :sys.get_state(pid)

          if state_matches?(state, expected_state) do
            {:ok, state}
          else
            loop.(loop)
          end
        rescue
          _ ->
            loop.(loop)
        end
      end
    end

    wait_loop.(wait_loop)
  end

  defp state_matches?(state, expected) when is_function(expected) do
    expected.(state)
  end

  defp state_matches?(state, expected) when is_map(expected) do
    Enum.all?(expected, fn {key, value} ->
      Map.get(state, key) == value
    end)
  end

  defp state_matches?(state, expected) do
    state == expected
  end

  @doc """
  Capture telemetry events during test execution.
  """
  def capture_telemetry_events(event_patterns, fun) do
    collector_pid = self()
    captured_events = []

    handler_id = "test_telemetry_#{generate_test_id()}"

    :telemetry.attach_many(
      handler_id,
      event_patterns,
      fn event_name, measurements, metadata, _config ->
        send(collector_pid, {:telemetry_event, event_name, measurements, metadata})
      end,
      nil
    )

    try do
      result = fun.()

      # Collect events
      events = collect_telemetry_events(captured_events, 1000)

      {result, events}
    after
      :telemetry.detach(handler_id)
    end
  end

  defp collect_telemetry_events(events, timeout) do
    receive do
      {:telemetry_event, event_name, measurements, metadata} ->
        event = %{
          name: event_name,
          measurements: measurements,
          metadata: metadata,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        collect_telemetry_events([event | events], timeout)
    after
      timeout ->
        Enum.reverse(events)
    end
  end

  # ===== Test Data Generators =====

  defp generate_sample_backlog do
    [
      %{
        id: "task_1",
        type: :analysis,
        description: "Analyze user behavior patterns",
        priority: :high,
        dependencies: [],
        estimated_duration_ms: 5000,
        requirements: %{
          capabilities: [:data_analysis, :pattern_recognition],
          resources: %{cpu: 0.3, memory: 512}
        }
      },
      %{
        id: "task_2",
        type: :data_processing,
        description: "Process incoming data streams",
        priority: :normal,
        dependencies: [],
        estimated_duration_ms: 3000,
        requirements: %{
          capabilities: [:data_processing, :streaming],
          resources: %{cpu: 0.2, memory: 256}
        }
      },
      %{
        id: "task_3",
        type: :reporting,
        description: "Generate analysis report",
        priority: :low,
        dependencies: ["task_1", "task_2"],
        estimated_duration_ms: 2000,
        requirements: %{
          capabilities: [:report_generation, :visualization],
          resources: %{cpu: 0.1, memory: 128}
        }
      }
    ]
  end

  defp generate_sample_tasks do
    [
      %{
        id: "exec_1",
        tool_name: "data_analyzer",
        arguments: %{"dataset" => "user_sessions", "algorithm" => "clustering"},
        priority: :high,
        timeout_ms: 30_000
      },
      %{
        id: "exec_2",
        tool_name: "llm_summarizer",
        arguments: %{"text" => "Long analysis results...", "max_length" => 200},
        priority: :normal,
        timeout_ms: 15_000
      }
    ]
  end

  defp generate_sample_metrics do
    %{
      "mendel.execution.duration" => [150, 200, 180, 220, 165],
      "mendel.health.score" => [95.2, 94.8, 96.1, 93.5, 97.0],
      "mendel.queue.size" => [5, 3, 8, 2, 6],
      "mendel.circuit_breaker.trips" => [0, 0, 1, 0, 0]
    }
  end

  defp generate_sample_tools do
    [
      %{
        name: "data_analyzer",
        type: :mcp_tool,
        capabilities: [:data_analysis, :pattern_recognition],
        health: :healthy,
        last_used: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      %{
        name: "llm_summarizer",
        type: :llm_adapter,
        capabilities: [:text_processing, :summarization],
        health: :healthy,
        last_used: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      %{
        name: "report_generator",
        type: :custom_tool,
        capabilities: [:report_generation, :visualization],
        health: :degraded,
        last_used:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -3600,
            :second
          )
      }
    ]
  end
end
