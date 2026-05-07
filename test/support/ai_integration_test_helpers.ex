defmodule PrismaticWeb.AiIntegrationTestHelpers do
  @moduledoc """
  Test helpers for AI Platform integration testing.

  Provides utilities for:
  - Component setup and teardown
  - Event assertion helpers
  - Mock data generation
  - Performance measurement
  - Error simulation
  """

  import ExUnit.Assertions
  import Phoenix.LiveViewTest

  alias Prismatic.Kernel.AiPlatform
  alias PrismaticWeb.Schemas.{LlmAgents, LlmSocieties, LlmConversations}
  alias Prismatic.Blackboard

  @doc """
  Sets up a complete test society with agents for integration testing.

  ## Examples

      {society, agents} = setup_test_society("Test Society", [
        %{name: "Agent 1", provider: "openai", model: "gpt-3.5-turbo"},
        %{name: "Agent 2", provider: "anthropic", model: "claude-3-haiku-20240307"}
      ])
  """
  def setup_test_society(society_name, agent_specs) do
    {:ok, society} = LlmSocieties.create_society(%{
      name: society_name,
      description: "Society created for integration testing"
    })

    agents = for agent_spec <- agent_specs do
      {:ok, agent} = LlmAgents.create_agent(Map.merge(agent_spec, %{
        society_id: society.id,
        system_prompt: agent_spec[:system_prompt] || "You are a helpful AI assistant for testing."
      }))
      agent
    end

    {society, agents}
  end

  @doc """
  Creates a test conversation for an agent.
  """
  def create_test_conversation(agent, title \\ "Test Conversation") do
    {:ok, conversation} = LlmConversations.create_conversation(%{
      title: title,
      agent_id: agent.id
    })
    conversation
  end

  @doc """
  Waits for a specific PubSub event with timeout.

  ## Examples

      assert_pubsub_event("ai_platform:*", {:ai_platform_sync, :prompts, :started}, 5_000)
  """
  def assert_pubsub_event(topic, expected_event, timeout \\ 5_000) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

    receive do
      ^expected_event -> :ok
      other -> flunk("Expected #{inspect(expected_event)}, got #{inspect(other)}")
    after
      timeout -> flunk("Expected event #{inspect(expected_event)} not received within #{timeout}ms")
    end
  end

  @doc """
  Waits for element to appear in LiveView with timeout.

  Uses non-blocking async coordination instead of Process.sleep/1 for better
  test performance and reliability (PLAT-4002).
  """
  def assert_eventually(view, selector, timeout \\ 1000) do
    deadline = System.monotonic_time(:millisecond) + timeout
    poll_interval = 50

    wait_for_element_async(view, selector, deadline, poll_interval)
  end

  # Non-blocking async element waiting (PLAT-4002 implementation)
  # Replaces blocking Process.sleep/1 with async message passing
  defp wait_for_element_async(view, selector, deadline, poll_interval) do
    current_time = System.monotonic_time(:millisecond)

    if has_element?(view, selector) do
      :ok
    else
      if current_time >= deadline do
        timeout = deadline - (current_time - poll_interval)
        flunk("Element #{selector} not found after #{timeout}ms")
      else
        # Render to update LiveView state
        render(view)

        # Non-blocking async delay using Process.send_after/3
        ref = make_ref()
        Process.send_after(self(), {:poll_retry, ref}, poll_interval)

        receive do
          {:poll_retry, ^ref} ->
            wait_for_element_async(view, selector, deadline, poll_interval)
        after
          deadline - current_time ->
            timeout = deadline - (current_time - poll_interval)
            flunk("Element #{selector} not found after #{timeout}ms")
        end
      end
    end
  end

  @doc """
  Measures execution time of a function.

  ## Examples

      {result, time_ms} = measure_execution_time(fn ->
        expensive_operation()
      end)
  """
  def measure_execution_time(fun) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    end_time = System.monotonic_time(:millisecond)

    {result, end_time - start_time}
  end

  @doc """
  Creates a test frame for Blackboard testing.
  """
  def create_test_frame(type, content, metadata \\ %{}) do
    %{
      id: "test_frame_#{System.unique_integer()}",
      type: type,
      content: content,
      metadata: Map.merge(%{
        source: "integration_test",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }, metadata)
    }
  end

  @doc """
  Simulates system load by creating multiple concurrent operations.
  """
  def simulate_system_load(operation_count, operation_fun) do
    tasks = for i <- 1..operation_count do
      Task.async(fn ->
        try do
          {result, time} = measure_execution_time(operation_fun)
          {:ok, i, result, time}
        rescue
          error -> {:error, i, error}
        end
      end)
    end

    results = Enum.map(tasks, &Task.await(&1, 30_000))

    # Analyze results
    successful = for {:ok, i, result, time} <- results, do: {i, result, time}
    failed = for {:error, i, error} <- results, do: {i, error}

    %{
      total: operation_count,
      successful: length(successful),
      failed: length(failed),
      success_rate: length(successful) / operation_count,
      avg_time: if(not Enum.empty?(successful), do: Enum.sum(Enum.map(successful, &elem(&1, 2))) / length(successful), else: 0),
      errors: failed
    }
  end

  @doc """
  Validates system health after operations.
  """
  def validate_system_health do
    # Check AI Platform status
    ai_platform_status = AiPlatform.get_status()

    # Check Blackboard stats
    blackboard_stats = try do
      Blackboard.get_stats()
    rescue
      _ -> %{error: "Blackboard unavailable"}
    end

    # Check execution supervisor stats
    execution_stats = try do
      PrismaticWeb.Prompts.ExecutionSupervisor.get_execution_stats()
    rescue
      _ -> %{error: "ExecutionSupervisor unavailable"}
    end

    %{
      ai_platform: ai_platform_status,
      blackboard: blackboard_stats,
      execution_supervisor: execution_stats,
      overall_health: determine_overall_health([ai_platform_status, blackboard_stats, execution_stats])
    }
  end

  @doc """
  Cleans up test data across all systems.
  """
  def cleanup_integration_test_data do
    # Clean Blackboard frames
    try do
      Blackboard.clear_all_frames()
    rescue
      _ -> :ok
    end

    # Reset AI Platform state
    try do
      AiPlatform.emergency_stop()
      AiPlatform.set_auto_mode(true)
    rescue
      _ -> :ok
    end

    # Clean up any test processes
    cleanup_test_processes()

    :ok
  end

  @doc """
  Creates a standard test agent configuration.
  """
  def get_test_agent_config(provider \\ "openai", model \\ "gpt-3.5-turbo") do
    %{
      id: "test_agent_#{System.unique_integer()}",
      provider: provider,
      model: model,
      settings: %{
        "temperature" => 0.7,
        "max_tokens" => 1000
      }
    }
  end

  @doc """
  Validates telemetry event structure.
  """
  def validate_telemetry_event(event_name, measurements, metadata) do
    assert is_list(event_name)
    assert is_map(measurements)
    assert is_map(metadata)

    # Validate common telemetry patterns
    case event_name do
      [:prismatic, :blackboard, :frame, :posted] ->
        assert measurements[:count] >= 1

      [:prismatic, :blackboard, :ks, :activated] ->
        assert measurements[:count] >= 1
        assert metadata[:knowledge_source] != nil

      [:prismatic_kernel, :health_check, :start] ->
        assert measurements[:timestamp] != nil

      [:prismatic_kernel, :health_check, :stop] ->
        assert measurements[:duration] > 0
        assert measurements[:score] >= 0

      _ ->
        # Generic validation
        :ok
    end
  end

  # Private helper functions

  defp determine_overall_health(component_statuses) do
    healthy_count = Enum.count(component_statuses, fn status ->
      case status do
        %{status: :healthy} -> true
        %{error: _} -> false
        _ -> false
      end
    end)

    total_count = length(component_statuses)

    cond do
      healthy_count == total_count -> :healthy
      healthy_count >= total_count * 0.7 -> :degraded
      true -> :unhealthy
    end
  end

  defp cleanup_test_processes do
    # Clean up any lingering test processes
    Process.get()
    |> Enum.filter(fn
      {{:test_process, _}, _} -> true
      _ -> false
    end)
    |> Enum.each(fn {key, pid} ->
      if is_pid(pid) and Process.alive?(pid) do
        Process.exit(pid, :kill)
      end
      Process.delete(key)
    end)
  end
end
