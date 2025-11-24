ExUnit.start()

defmodule PrismaticAgentsTestHelper do
  @moduledoc """
  Enhanced test utilities for Prismatic Agents testing.

  Propagated from Enhanced Test Suite Template - provides:
  - Agent lifecycle testing utilities
  - GenServer process validation
  - OTP supervision tree testing
  - Task execution and coordination testing
  - Registry and state management helpers
  - Health monitoring and telemetry validation

  Based on AIAD Enhanced Test Suite Template (mycelial propagation).
  """

  import ExUnit.Assertions

  @doc """
  Creates a test agent with the given specification for testing.
  """
  def create_test_agent(spec \\ %{}) do
    default_spec = %{
      id: "test_agent_#{System.unique_integer()}",
      type: "test",
      capabilities: ["testing"],
      config: %{max_concurrent_tasks: 1, timeout: 5000},
      metadata: %{description: "Test agent for unit testing"}
    }

    merged_spec = Map.merge(default_spec, spec)

    case PrismaticAgents.start_agent(merged_spec) do
      {:ok, pid} -> {:ok, pid, merged_spec}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Validates agent state against expected structure and values.
  """
  def validate_agent_state(agent_pid, expected_fields \\ []) when is_pid(agent_pid) do
    try do
      state = :sys.get_state(agent_pid)

      missing_fields =
        expected_fields
        |> Enum.reject(fn field -> Map.has_key?(state, field) end)

      if Enum.empty?(missing_fields) do
        {:ok, state}
      else
        {:error, {:missing_fields, missing_fields}}
      end
    rescue
      e -> {:error, {:get_state_failed, e}}
    end
  end

  @doc """
  Asserts that an agent has the expected state structure.
  """
  def assert_agent_state(agent_pid, expected_fields) do
    case validate_agent_state(agent_pid, expected_fields) do
      {:ok, state} ->
        state
      {:error, {:missing_fields, missing}} ->
        flunk("Agent state missing expected fields: #{inspect(missing)}")
      {:error, {:get_state_failed, error}} ->
        flunk("Failed to get agent state: #{inspect(error)}")
    end
  end

  @doc """
  Executes a task on test agent and validates the execution pattern.
  """
  def assert_task_execution(agent_pid, task, expected_pattern \\ :success) do
    result = GenServer.call(agent_pid, {:execute_task, task})

    case {result, expected_pattern} do
      {{:ok, _data}, :success} ->
        result
      {{:error, _reason}, :error} ->
        result
      {{:ok, _data}, :error} ->
        flunk("Expected task to fail but it succeeded: #{inspect(result)}")
      {{:error, reason}, :success} ->
        flunk("Expected task to succeed but it failed: #{inspect(reason)}")
    end
  end

  @doc """
  Validates agent registry registration and metadata.
  """
  def assert_agent_registered(agent_id, expected_metadata \\ %{}) do
    case Registry.lookup(PrismaticAgents.Registry, agent_id) do
      [{pid, metadata}] when is_pid(pid) ->
        # Validate expected metadata fields
        missing_fields =
          expected_metadata
          |> Enum.reject(fn {key, expected_value} ->
            Map.get(metadata, key) == expected_value
          end)

        if Enum.empty?(missing_fields) do
          {:ok, pid, metadata}
        else
          flunk("Agent metadata mismatch. Expected: #{inspect(expected_metadata)}, Got: #{inspect(metadata)}")
        end
      [] ->
        flunk("Agent #{agent_id} not registered in Registry")
      multiple when length(multiple) > 1 ->
        flunk("Multiple agents registered with ID #{agent_id}: #{inspect(multiple)}")
    end
  end

  @doc """
  Validates supervision tree structure and health.
  """
  def assert_supervisor_health(supervisor_name \\ PrismaticAgents.Supervisor) do
    case Supervisor.which_children(supervisor_name) do
      children when is_list(children) ->
        # Check all children are alive
        dead_children =
          Enum.filter(children, fn
            {_id, :undefined, _type, _modules} -> true
            {_id, pid, _type, _modules} when is_pid(pid) -> not Process.alive?(pid)
            _ -> false
          end)

        if Enum.empty?(dead_children) do
          {:ok, children}
        else
          flunk("Dead children in supervision tree: #{inspect(dead_children)}")
        end
      :undefined ->
        flunk("Supervisor #{supervisor_name} not found")
    end
  end

  @doc """
  Validates telemetry event emission during agent operations.
  """
  def capture_telemetry_events(event_names, test_function) when is_list(event_names) do
    parent = self()
    ref = make_ref()

    # Attach temporary telemetry handlers
    handlers =
      Enum.map(event_names, fn event_name ->
        handler_id = "test_handler_#{System.unique_integer()}"

        :telemetry.attach(
          handler_id,
          event_name,
          fn name, measurements, metadata, _ ->
            send(parent, {:telemetry_event, ref, name, measurements, metadata})
          end,
          nil
        )

        handler_id
      end)

    try do
      # Execute test function
      result = test_function.()

      # Collect events with timeout
      events = collect_telemetry_events(ref, [], 1000)

      {result, events}
    after
      # Cleanup handlers
      Enum.each(handlers, &:telemetry.detach/1)
    end
  end

  @doc """
  Asserts that specific telemetry events were emitted.
  """
  def assert_telemetry_emitted(expected_events, test_function) do
    event_names = Enum.map(expected_events, fn {event_name, _} -> event_name end)

    {result, events} = capture_telemetry_events(event_names, test_function)

    # Validate expected events were captured
    missing_events =
      expected_events
      |> Enum.reject(fn {event_name, expected_metadata} ->
        Enum.any?(events, fn {captured_name, _measurements, metadata} ->
          captured_name == event_name and
          Map.take(metadata, Map.keys(expected_metadata)) == expected_metadata
        end)
      end)

    if Enum.empty?(missing_events) do
      result
    else
      flunk("Missing expected telemetry events: #{inspect(missing_events)}")
    end
  end

  @doc """
  Helper for testing agent coordination and task routing.
  """
  def assert_task_routing(task, expected_agent_id) do
    case PrismaticAgents.route_task(task) do
      {:ok, result} ->
        # Verify task was routed to expected agent
        if Map.get(result, :agent_id) == expected_agent_id do
          result
        else
          flunk("Task routed to #{inspect(result[:agent_id])}, expected #{expected_agent_id}")
        end
      {:error, reason} ->
        flunk("Task routing failed: #{inspect(reason)}")
    end
  end

  @doc """
  Creates multiple test agents for load testing scenarios.
  """
  def create_agent_pool(count, base_spec \\ %{}) do
    1..count
    |> Enum.map(fn i ->
      spec = Map.merge(base_spec, %{id: "test_agent_#{i}"})
      case create_test_agent(spec) do
        {:ok, pid, spec} -> {pid, spec}
        {:error, reason} -> {:error, reason}
      end
    end)
  end

  @doc """
  Cleanup helper for test agents and related processes.
  """
  def cleanup_test_agents(agent_pids) when is_list(agent_pids) do
    Enum.each(agent_pids, fn
      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          GenServer.stop(pid)
        end
      _ -> :ok
    end)
  end

  # Private helper for collecting telemetry events
  defp collect_telemetry_events(ref, events, timeout) do
    receive do
      {:telemetry_event, ^ref, name, measurements, metadata} ->
        collect_telemetry_events(ref, [{name, measurements, metadata} | events], timeout)
    after
      timeout -> Enum.reverse(events)
    end
  end
end
