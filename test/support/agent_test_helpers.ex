defmodule PrismaticPlatform.AgentTestHelpers do
  @moduledoc """
  Comprehensive test helpers for PrismaticAgents testing.

  Provides utilities for:
  - Agent creation and lifecycle testing
  - Orchestrator behavior verification
  - Task routing tests
  - Load balancing validation
  - Agent communication mocking
  - Performance measurement

  ## Usage

  ```elixir
  defmodule MyAgentTest do
    use ExUnit.Case, async: true
    import PrismaticPlatform.AgentTestHelpers

    setup do
      {:ok, agent} = create_test_agent(:osint_agent)
      on_exit(fn -> cleanup_test_agent(agent) end)
      {:ok, agent: agent}
    end

    test "agent handles task correctly", %{agent: agent} do
      result = execute_agent_task(agent, :data_gathering, %{target: "example.com"})
      assert_agent_result_success(result)
    end
  end
  ```
  """

  alias PrismaticAgents.{Orchestrator, Registry, TaskRouter}

  # ===========================================================================
  # Agent Creation Helpers
  # ===========================================================================

  @doc """
  Creates a test agent with default or custom configuration.

  ## Options

  - `:type` - Agent type (default: :test)
  - `:capabilities` - List of capabilities (default: ["test"])
  - `:config` - Agent configuration map
  - `:metadata` - Additional metadata

  ## Examples

      {:ok, agent} = create_test_agent(:my_agent)
      {:ok, agent} = create_test_agent(:osint, type: :osint, capabilities: ["osint", "web_scraping"])
  """
  def create_test_agent(id, opts \\ []) do
    spec = build_agent_spec(id, opts)

    case PrismaticAgents.create_agent(spec) do
      {:ok, agent} ->
        {:ok, agent}

      {:error, {:already_started, _pid}} ->
        # Agent already exists, retrieve it
        {:ok, Registry.get_agent(id)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Creates multiple test agents with a pattern.

  ## Examples

      agents = create_test_agents("worker_", 5)
      # Creates worker_1 through worker_5
  """
  def create_test_agents(prefix, count, opts \\ []) do
    1..count
    |> Enum.map(fn i ->
      id = :"#{prefix}#{i}"
      {:ok, agent} = create_test_agent(id, opts)
      agent
    end)
  end

  @doc """
  Creates a mock agent that returns predefined responses.
  """
  def create_mock_agent(id, responses \\ %{}) do
    spec = %{
      id: id,
      type: :mock,
      capabilities: ["mock"],
      config: %{mock_responses: responses},
      handler: &mock_handler/2
    }

    PrismaticAgents.create_agent(spec)
  end

  defp mock_handler(task, config) do
    responses = config[:mock_responses] || %{}
    Map.get(responses, task.type, {:ok, %{result: "mock_result"}})
  end

  defp build_agent_spec(id, opts) do
    %{
      id: id,
      type: Keyword.get(opts, :type, :test),
      capabilities: Keyword.get(opts, :capabilities, ["test"]),
      config: Keyword.get(opts, :config, %{}),
      metadata: Keyword.get(opts, :metadata, %{}),
      priority: Keyword.get(opts, :priority, 5)
    }
  end

  # ===========================================================================
  # Agent Cleanup Helpers
  # ===========================================================================

  @doc """
  Cleans up a test agent after test completion.
  """
  def cleanup_test_agent(agent) when is_map(agent) do
    cleanup_test_agent(agent.id)
  end

  def cleanup_test_agent(agent_id) when is_atom(agent_id) do
    PrismaticAgents.stop_agent(agent_id)
  rescue
    _ -> :ok
  end

  @doc """
  Cleans up all test agents matching a pattern.
  """
  def cleanup_test_agents_matching(pattern) do
    Registry.list_agents()
    |> Enum.filter(fn agent -> String.match?(to_string(agent.id), pattern) end)
    |> Enum.each(&cleanup_test_agent/1)
  end

  @doc """
  Cleans up all test agents.
  """
  def cleanup_all_test_agents do
    cleanup_test_agents_matching(~r/^test_/)
  end

  # ===========================================================================
  # Task Execution Helpers
  # ===========================================================================

  @doc """
  Executes a task on an agent and returns the result.

  ## Options

  - `:timeout` - Execution timeout in milliseconds (default: 5000)
  - `:async` - Return task reference instead of waiting (default: false)

  ## Examples

      result = execute_agent_task(agent, :analyze, %{data: "test"})
      assert result.status == :success
  """
  def execute_agent_task(agent, task_type, payload \\ %{}, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    async = Keyword.get(opts, :async, false)

    task = %{
      type: task_type,
      payload: payload,
      metadata: %{
        test: true,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    agent_id = if is_map(agent), do: agent.id, else: agent

    if async do
      Task.async(fn ->
        PrismaticAgents.execute_task(agent_id, task)
      end)
    else
      case PrismaticAgents.execute_task(agent_id, task, timeout: timeout) do
        {:ok, result} -> result
        {:error, reason} -> %{status: :error, reason: reason}
      end
    end
  end

  @doc """
  Executes multiple tasks in parallel on different agents.
  """
  def execute_parallel_tasks(agents, task_type, payload \\ %{}) do
    tasks =
      agents
      |> Enum.map(fn agent ->
        Task.async(fn ->
          execute_agent_task(agent, task_type, payload)
        end)
      end)

    Task.await_many(tasks, :timer.seconds(30))
  end

  @doc """
  Queues a task without waiting for result.
  """
  def queue_agent_task(agent, task_type, payload \\ %{}) do
    task = %{
      type: task_type,
      payload: payload,
      metadata: %{test: true, queued_at: DateTime.utc_now() |> DateTime.truncate(:second)}
    }

    agent_id = if is_map(agent), do: agent.id, else: agent
    TaskRouter.enqueue(agent_id, task)
  end

  # ===========================================================================
  # Assertion Helpers
  # ===========================================================================

  @doc """
  Asserts that an agent task result was successful.
  """
  def assert_agent_result_success(result) do
    case result do
      %{status: :success} -> :ok
      %{status: :ok} -> :ok
      {:ok, _} -> :ok
      other -> raise ExUnit.AssertionError, message: "Expected success, got: #{inspect(other)}"
    end
  end

  @doc """
  Asserts that an agent task result was an error.
  """
  def assert_agent_result_error(result, expected_reason \\ nil) do
    case result do
      %{status: :error, reason: reason} ->
        if expected_reason && reason != expected_reason do
          raise ExUnit.AssertionError,
            message: "Expected error reason #{inspect(expected_reason)}, got: #{inspect(reason)}"
        end

        :ok

      {:error, reason} ->
        if expected_reason && reason != expected_reason do
          raise ExUnit.AssertionError,
            message: "Expected error reason #{inspect(expected_reason)}, got: #{inspect(reason)}"
        end

        :ok

      other ->
        raise ExUnit.AssertionError, message: "Expected error, got: #{inspect(other)}"
    end
  end

  @doc """
  Asserts that an agent is in the expected state.
  """
  def assert_agent_state(agent_id, expected_state) do
    case Registry.get_agent_state(agent_id) do
      {:ok, ^expected_state} ->
        :ok

      {:ok, actual_state} ->
        raise ExUnit.AssertionError,
          message: "Expected agent state #{inspect(expected_state)}, got: #{inspect(actual_state)}"

      {:error, reason} ->
        raise ExUnit.AssertionError,
          message: "Failed to get agent state: #{inspect(reason)}"
    end
  end

  @doc """
  Asserts that an agent has specific capabilities.
  """
  def assert_agent_capabilities(agent, expected_capabilities) do
    agent_id = if is_map(agent), do: agent.id, else: agent

    case Registry.get_agent(agent_id) do
      {:ok, agent_data} ->
        missing = expected_capabilities -- agent_data.capabilities

        if Enum.empty?(missing) do
          :ok
        else
          raise ExUnit.AssertionError,
            message: "Agent missing capabilities: #{inspect(missing)}"
        end

      {:error, reason} ->
        raise ExUnit.AssertionError,
          message: "Failed to get agent: #{inspect(reason)}"
    end
  end

  @doc """
  Asserts agent metrics are within expected bounds.
  """
  def assert_agent_metrics(agent_id, assertions) do
    case PrismaticAgents.get_metrics(agent_id) do
      {:ok, metrics} ->
        Enum.each(assertions, fn {key, assertion_fn} ->
          value = Map.get(metrics, key)

          unless assertion_fn.(value) do
            raise ExUnit.AssertionError,
              message: "Metric #{key} = #{inspect(value)} failed assertion"
          end
        end)

        :ok

      {:error, reason} ->
        raise ExUnit.AssertionError,
          message: "Failed to get agent metrics: #{inspect(reason)}"
    end
  end

  # ===========================================================================
  # Orchestrator Helpers
  # ===========================================================================

  @doc """
  Creates a test workflow for orchestrator testing.

  ## Examples

      workflow = create_test_workflow(
        steps: [
          %{name: "gather", agent_pattern: "osint-*"},
          %{name: "analyze", agent_pattern: "analysis-*", depends_on: ["gather"]}
        ]
      )
  """
  def create_test_workflow(opts \\ []) do
    name = Keyword.get(opts, :name, "test_workflow_#{System.unique_integer([:positive])}")
    steps = Keyword.get(opts, :steps, [])

    %{
      name: name,
      description: Keyword.get(opts, :description, "Test workflow"),
      steps: Enum.map(steps, &normalize_step/1),
      tags: Keyword.get(opts, :tags, [:test]),
      config: Keyword.get(opts, :config, %{})
    }
  end

  defp normalize_step(step) when is_map(step) do
    %{
      name: Map.get(step, :name, "step_#{System.unique_integer([:positive])}"),
      agent_pattern: Map.get(step, :agent_pattern, "*"),
      depends_on: Map.get(step, :depends_on, []),
      timeout_ms: Map.get(step, :timeout_ms, 30_000),
      retry_count: Map.get(step, :retry_count, 0)
    }
  end

  @doc """
  Executes a workflow through the orchestrator.
  """
  def execute_workflow(workflow, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 60_000)
    Orchestrator.execute(workflow, timeout: timeout)
  end

  @doc """
  Asserts workflow execution result.
  """
  def assert_workflow_success(result) do
    case result do
      {:ok, %{status: :completed}} -> :ok
      {:ok, %{status: :success}} -> :ok
      other -> raise ExUnit.AssertionError, message: "Expected workflow success, got: #{inspect(other)}"
    end
  end

  # ===========================================================================
  # Load Balancing Helpers
  # ===========================================================================

  @doc """
  Creates a pool of agents for load balancing tests.
  """
  def create_agent_pool(pool_name, size, opts \\ []) do
    agents =
      1..size
      |> Enum.map(fn i ->
        {:ok, agent} = create_test_agent(:"#{pool_name}_#{i}", opts)
        agent
      end)

    {:ok, agents}
  end

  @doc """
  Verifies load distribution across agents.
  """
  def assert_load_distribution(agents, expected_min_ratio \\ 0.5) do
    task_counts =
      agents
      |> Enum.map(fn agent ->
        case PrismaticAgents.get_metrics(agent.id) do
          {:ok, metrics} -> metrics.task_count || 0
          _ -> 0
        end
      end)

    total = Enum.sum(task_counts)
    expected_per_agent = total / length(agents)

    Enum.each(task_counts, fn count ->
      ratio = if expected_per_agent > 0, do: count / expected_per_agent, else: 1.0

      unless ratio >= expected_min_ratio do
        raise ExUnit.AssertionError,
          message: "Load distribution unbalanced. Ratio: #{ratio}, Min expected: #{expected_min_ratio}"
      end
    end)

    :ok
  end

  # ===========================================================================
  # Performance Measurement Helpers
  # ===========================================================================

  @doc """
  Measures execution time of an agent task.

  Returns `{duration_ms, result}`.
  """
  def measure_task_execution(agent, task_type, payload \\ %{}) do
    start_time = System.monotonic_time(:millisecond)
    result = execute_agent_task(agent, task_type, payload)
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    {duration, result}
  end

  @doc """
  Runs a benchmark on agent task execution.

  Returns statistics about execution times.
  """
  def benchmark_agent(agent, task_type, iterations \\ 100) do
    times =
      1..iterations
      |> Enum.map(fn _ ->
        {duration, _} = measure_task_execution(agent, task_type)
        duration
      end)

    %{
      min: Enum.min(times),
      max: Enum.max(times),
      avg: Enum.sum(times) / length(times),
      p50: percentile(times, 50),
      p95: percentile(times, 95),
      p99: percentile(times, 99)
    }
  end

  defp percentile(list, p) do
    sorted = Enum.sort(list)
    rank = p / 100 * (length(sorted) - 1)
    lower = floor(rank)
    upper = ceil(rank)

    if lower == upper do
      Enum.at(sorted, lower)
    else
      lower_val = Enum.at(sorted, lower)
      upper_val = Enum.at(sorted, upper)
      lower_val + (upper_val - lower_val) * (rank - lower)
    end
  end

  @doc """
  Asserts task execution time is within SLA.
  """
  def assert_execution_time_under(agent, task_type, max_ms, payload \\ %{}) do
    {duration, _result} = measure_task_execution(agent, task_type, payload)

    unless duration <= max_ms do
      raise ExUnit.AssertionError,
        message: "Execution time #{duration}ms exceeded SLA of #{max_ms}ms"
    end

    :ok
  end

  # ===========================================================================
  # State Inspection Helpers
  # ===========================================================================

  @doc """
  Gets current agent count in registry.
  """
  def agent_count do
    length(Registry.list_agents())
  end

  @doc """
  Gets count of agents matching a pattern.
  """
  def agent_count_matching(pattern) do
    Registry.list_agents()
    |> Enum.count(fn agent -> String.match?(to_string(agent.id), pattern) end)
  end

  @doc """
  Gets all agents with a specific capability.
  """
  def agents_with_capability(capability) do
    Registry.list_agents()
    |> Enum.filter(fn agent -> capability in agent.capabilities end)
  end

  @doc """
  Waits for an agent to reach a specific state.
  """
  def wait_for_agent_state(agent_id, expected_state, timeout \\ 5000) do
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for_state(agent_id, expected_state, deadline)
  end

  defp do_wait_for_state(agent_id, expected_state, deadline) do
    case Registry.get_agent_state(agent_id) do
      {:ok, ^expected_state} ->
        :ok

      {:ok, _other_state} ->
        if System.monotonic_time(:millisecond) < deadline do
          # ARCHER SUPREME: Non-blocking async polling with Process.send_after
          receive do
          after
            50 ->
              do_wait_for_state(agent_id, expected_state, deadline)
          end
        else
          {:error, :timeout}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===========================================================================
  # Mock Setup Helpers
  # ===========================================================================

  @doc """
  Sets up agent mocks for testing.
  """
  def setup_agent_mocks(opts \\ []) do
    Mox.defmock(PrismaticAgents.MockRegistry, for: PrismaticAgents.RegistryBehaviour)
    Mox.defmock(PrismaticAgents.MockOrchestrator, for: PrismaticAgents.OrchestratorBehaviour)

    if Keyword.get(opts, :stub_all, true) do
      Mox.stub_with(PrismaticAgents.MockRegistry, PrismaticAgents.Registry)
      Mox.stub_with(PrismaticAgents.MockOrchestrator, PrismaticAgents.Orchestrator)
    end

    :ok
  end

  @doc """
  Sets up expectations for agent interactions.
  """
  def expect_agent_execution(agent_id, task_type, response) do
    Mox.expect(PrismaticAgents.MockOrchestrator, :execute_task, fn ^agent_id, task ->
      if task.type == task_type do
        response
      else
        {:error, :unexpected_task_type}
      end
    end)
  end
end
