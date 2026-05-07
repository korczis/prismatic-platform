defmodule Prismatic.Agents.Examples.EchoAgent do
  @moduledoc """
  Simple echo agent for demonstration and testing.

  Echoes back any task it receives, demonstrating basic agent functionality:
  - Task handling
  - State management
  - Health monitoring
  - Capability reporting

  ## Usage

      # Start via Supervisor
      {:ok, pid} = Prismatic.Agents.Supervisor.start_agent(
        Prismatic.Agents.Examples.EchoAgent,
        agent_id: "echo-001"
      )

      # Send task
      GenServer.call(pid, {:execute_task, %{
        id: "task-123",
        type: :echo,
        payload: %{message: "Hello, Agent!"}
      }}, 5_000)

      # Response:
      {:ok, %{echoed: %{message: "Hello, Agent!"}}, new_state}

  """

  use Prismatic.Agents.Agent

  @impl true
  def init(opts) do
    # Call parent init to get standard state structure
    {:ok, base_state} = super(opts)

    # Add custom fields to custom_state
    custom_state = %{
      echo_count: 0,
      last_echo: nil
    }

    state = %{base_state | custom_state: custom_state}

    Logger.info("[EchoAgent] Agent #{state.agent_id} initialized")
    {:ok, state}
  end

  @impl true
  @spec handle_task(term(), term()) :: term()
  def handle_task(task, state) do
    Logger.info("[EchoAgent] Processing task: #{task.id}")

    result = %{
      echoed: task.payload,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      agent_id: state.agent_id
    }

    # Update custom_state
    new_custom_state = %{
      state.custom_state
      | echo_count: state.custom_state.echo_count + 1,
        last_echo: result
    }

    new_state = %{state | custom_state: new_custom_state, task_count: state.task_count + 1}

    {:ok, result, new_state}
  end

  @impl true
  @spec get_capabilities() :: {:ok, term()} | {:error, term()}
  def get_capabilities do
    ["echo", "testing", "demonstration"]
  end

  @impl true
  @spec health_check(term()) :: term()
  def health_check(state) do
    health = %{
      status: :healthy,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      echo_count: state.custom_state.echo_count,
      last_echo_at: state.custom_state.last_echo && state.custom_state.last_echo.timestamp
    }

    {:ok, health}
  end

  @impl true
  @spec get_status(term()) :: {:ok, term()} | {:error, term()}
  def get_status(state) do
    %{
      agent_id: state.agent_id,
      status: :active,
      echo_count: state.custom_state.echo_count,
      started_at: state.started_at,
      task_count: state.task_count
    }
  end
end
