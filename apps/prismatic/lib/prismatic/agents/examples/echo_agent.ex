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
      }})

      # Response:
      {:ok, %{echoed: %{message: "Hello, Agent!"}}, new_state}

  """

  use Prismatic.Agents.Agent

  @impl true
  def init(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)

    state = %{
      agent_id: agent_id,
      started_at: DateTime.utc_now(),
      echo_count: 0,
      last_echo: nil
    }

    Logger.info("[EchoAgent] Agent #{agent_id} initialized")
    {:ok, state}
  end

  @impl true
  def handle_task(task, state) do
    Logger.info("[EchoAgent] Processing task: #{task.id}")

    result = %{
      echoed: task.payload,
      timestamp: DateTime.utc_now(),
      agent_id: state.agent_id
    }

    new_state = %{
      state
      | echo_count: state.echo_count + 1,
        last_echo: result
    }

    {:ok, result, new_state}
  end

  @impl true
  def get_capabilities do
    ["echo", "testing", "demonstration"]
  end

  @impl true
  def health_check(state) do
    health = %{
      status: :healthy,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      echo_count: state.echo_count,
      last_echo_at: state.last_echo && state.last_echo.timestamp
    }

    {:ok, health}
  end

  @impl true
  def get_status(state) do
    %{
      agent_id: state.agent_id,
      status: :active,
      echo_count: state.echo_count,
      started_at: state.started_at
    }
  end
end
