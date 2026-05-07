defmodule Prismatic.Agents.Runtime.EnhancedAgent do
  @moduledoc """
  Enhanced Agent with Modalities, LLM Provider, and MCP integration.

  This module extends the basic Agent implementation with:
  - **Modalities** - Dynamic psychological/cognitive state
  - **LLM Provider** - Unified AI model interface
  - **MCP Communication** - Model Context Protocol over PubSub
  - **Society Membership** - Integration with agent societies
  - **Blackboard Integration** - Shared knowledge workspace

  ## Architecture

  Each agent is a GenServer process with:
  - Unique identity (agent_id)
  - Bound LLM provider (Claude, OpenAI, Ollama, etc.)
  - Dynamic modalities (focus, energy, stress, etc.)
  - MCP channels (coordination, artifacts, chat)
  - Society memberships
  - Task queue and execution

  ## Usage

      # Start an enhanced agent
      {:ok, pid} = EnhancedAgent.start_link(
        agent_id: "analyst-001",
        llm_provider: :claude,
        modalities: [
          %{id: :focus, value: 0.8, decay_rate: -0.01},
          %{id: :energy, value: 1.0, decay_rate: -0.02}
        ],
        societies: ["epistemic-lab"]
      )

      # Send a task
      EnhancedAgent.execute_task(pid, %{
        type: :analysis,
        content: "Analyze market trends",
        priority: :high
      })

      # Get agent state
      {:ok, state} = EnhancedAgent.get_state(pid)

      # Update modality
      EnhancedAgent.update_modality(pid, :focus, 0.95)

      # Send MCP message
      EnhancedAgent.send_mcp_message(pid, "other-agent", %{
        type: :coordination_request,
        content: "Need assistance with task"
      })
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard
  alias Prismatic.LLM.Provider
  alias Prismatic.LLM.ProviderRegistry
  alias Prismatic.Modalities.{AgentModality, Engine}

  @type agent_id :: String.t()
  @type task :: map()
  @type state :: %{
          agent_id: agent_id(),
          llm_provider: Provider.t(),
          modalities: [AgentModality.t()],
          societies: [String.t()],
          task_queue: [task()],
          active_tasks: [task()],
          metadata: map(),
          started_at: DateTime.t()
        }

  # Client API

  @doc """
  Starts an enhanced agent process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(agent_id))
  end

  @doc """
  Executes a task using the agent.
  """
  @spec execute_task(GenServer.server(), task()) :: {:ok, any()} | {:error, term()}
  def execute_task(agent, task) do
    GenServer.call(agent, {:execute_task, task}, 60_000)
  end

  @doc """
  Gets the current agent state.
  """
  @spec get_state(GenServer.server()) :: {:ok, state()}
  def get_state(agent) do
    GenServer.call(agent, :get_state, 5_000)
  end

  @doc """
  Updates a modality value for the agent.
  """
  @spec update_modality(GenServer.server(), atom(), any()) :: :ok
  def update_modality(agent, modality_id, value) do
    GenServer.cast(agent, {:update_modality, modality_id, value})
  end

  @doc """
  Sends an MCP message to another agent.
  """
  @spec send_mcp_message(GenServer.server(), String.t(), map()) :: :ok
  def send_mcp_message(agent, recipient_id, message) do
    GenServer.cast(agent, {:send_mcp_message, recipient_id, message})
  end

  # Server Callbacks

  @impl GenServer
  def init(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    llm_provider_id = Keyword.get(opts, :llm_provider, :claude)
    modalities = Keyword.get(opts, :modalities, [])
    societies = Keyword.get(opts, :societies, [])

    # Get LLM provider
    llm_provider = ProviderRegistry.get_provider(llm_provider_id)

    # Register modalities with Engine
    if Process.whereis(Engine) do
      Engine.register_agent(agent_id, modalities)
    end

    # Subscribe to MCP channels
    subscribe_to_mcp_channels(agent_id)

    # Join societies
    Enum.each(societies, fn society_id ->
      join_society(agent_id, society_id)
    end)

    # Post to Blackboard
    post_agent_startup(agent_id)

    state = %{
      agent_id: agent_id,
      llm_provider: llm_provider,
      modalities: modalities,
      societies: societies,
      task_queue: [],
      active_tasks: [],
      metadata: Keyword.get(opts, :metadata, %{}),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Enhanced agent #{agent_id} started with LLM provider #{llm_provider_id}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute_task, task}, _from, state) do
    Logger.info("Agent #{state.agent_id} executing task: #{inspect(Map.get(task, :type))}")

    # Check modalities to determine if agent can execute
    case check_execution_readiness(state) do
      {:ok, :ready} ->
        # Execute task using LLM provider
        result = execute_task_with_llm(task, state)

        # Update modalities based on task execution
        update_modalities_after_task(state.agent_id, task, result)

        # Post result to Blackboard
        post_task_result(state.agent_id, task, result)

        {:reply, result, state}

      {:error, reason} ->
        Logger.warning("Agent #{state.agent_id} not ready: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_state, _from, state) do
    # Get current modalities from Engine
    modalities =
      case Engine.get_agent_modalities(state.agent_id) do
        {:ok, mods} -> mods
        {:error, _} -> state.modalities
      end

    enriched_state = %{state | modalities: modalities}
    {:reply, {:ok, enriched_state}, state}
  end

  @impl GenServer
  def handle_cast({:update_modality, modality_id, value}, state) do
    # Update modality via Engine
    Engine.update_modality(state.agent_id, modality_id, value, %{
      source: "agent_self",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    {:noreply, state}
  end

  @impl GenServer
  def handle_cast({:send_mcp_message, recipient_id, message}, state) do
    # Broadcast MCP message
    mcp_message = %{
      from: state.agent_id,
      to: recipient_id,
      type: Map.get(message, :type),
      content: Map.get(message, :content),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:agents:#{recipient_id}",
      {:mcp_message, mcp_message}
    )

    # Also post to Blackboard for coordination
    Blackboard.post_frame(%{
      id: "mcp:#{state.agent_id}:#{recipient_id}:#{System.unique_integer([:positive])}",
      type: :event,
      content: mcp_message,
      source: state.agent_id
    })

    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:mcp_message, message}, state) do
    Logger.info("Agent #{state.agent_id} received MCP message: #{inspect(message)}")

    # Process incoming MCP message
    handle_mcp_message(message, state)

    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:modality_changed, event}, state) do
    Logger.debug(
      "Agent #{state.agent_id} modality changed: #{event.modality_id} = #{event.new_value}"
    )

    # React to modality changes if needed
    react_to_modality_change(event, state)

    {:noreply, state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("Agent #{state.agent_id} received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp via_tuple(agent_id) do
    {:via, Registry, {Prismatic.AgentRegistry, agent_id}}
  end

  defp subscribe_to_mcp_channels(agent_id) do
    # Subscribe to agent-specific MCP channel
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents:#{agent_id}")

    # Subscribe to coordination channel
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")

    # Subscribe to modality changes
    Engine.subscribe(agent_id, :all)
  end

  defp join_society(agent_id, society_id) do
    # Subscribe to society PubSub topic
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:#{society_id}")

    # Post join event to Blackboard
    Blackboard.post_frame(%{
      id: "society:join:#{agent_id}:#{society_id}:#{System.unique_integer([:positive])}",
      type: :event,
      content: %{
        action: :join,
        agent_id: agent_id,
        society_id: society_id
      },
      source: agent_id
    })
  rescue
    _ -> :ok
  end

  defp post_agent_startup(agent_id) do
    Blackboard.post_frame(%{
      id: "agent:startup:#{agent_id}:#{System.unique_integer([:positive])}",
      type: :event,
      content: %{
        event: :agent_started,
        agent_id: agent_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      source: agent_id
    })
  rescue
    _ -> :ok
  end

  defp check_execution_readiness(state) do
    # Check energy and focus modalities
    case Engine.get_agent_modalities(state.agent_id) do
      {:ok, modalities} ->
        energy = Enum.find(modalities, fn m -> m.id == :energy end)
        focus = Enum.find(modalities, fn m -> m.id == :focus end)

        cond do
          energy && energy.value < 0.2 ->
            {:error, :low_energy}

          focus && focus.value < 0.3 ->
            {:error, :low_focus}

          true ->
            {:ok, :ready}
        end

      {:error, _} ->
        # No modalities, proceed anyway
        {:ok, :ready}
    end
  end

  defp execute_task_with_llm(task, state) do
    # Build prompt for LLM
    prompt = build_task_prompt(task, state)

    # Get current modalities for context
    modalities_context =
      case Engine.get_agent_modalities(state.agent_id) do
        {:ok, mods} -> Enum.map(mods, &AgentModality.to_map/1)
        {:error, _} -> []
      end

    # Execute with LLM provider
    context = %{
      agent_id: state.agent_id,
      modalities: modalities_context,
      societies: state.societies
    }

    case Provider.chat(state.llm_provider, prompt, context) do
      {:ok, response} ->
        {:ok, %{result: response, task: task}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_task_prompt(task, state) do
    [
      %{
        role: :system,
        content: """
        You are agent #{state.agent_id}, an enhanced AI agent with dynamic modalities.
        You are part of the Prismatic Living AI Society.
        """
      },
      %{
        role: :user,
        content: "Task: #{Map.get(task, :content) || inspect(task)}"
      }
    ]
  end

  defp update_modalities_after_task(agent_id, _task, result) do
    # Task execution consumes energy and focus
    Engine.update_modality(agent_id, :energy, -0.1, %{reason: :task_execution})
    Engine.update_modality(agent_id, :focus, -0.05, %{reason: :task_execution})

    # Successful tasks increase confidence
    case result do
      {:ok, _} ->
        Engine.update_modality(agent_id, :confidence, 0.05, %{reason: :task_success})

      {:error, _} ->
        Engine.update_modality(agent_id, :stress, 0.1, %{reason: :task_failure})
    end
  rescue
    _ -> :ok
  end

  defp post_task_result(agent_id, task, result) do
    Blackboard.post_frame(%{
      id: "task:result:#{agent_id}:#{System.unique_integer([:positive])}",
      type: :result,
      content: %{
        agent_id: agent_id,
        task: task,
        result: result
      },
      source: agent_id
    })
  rescue
    _ -> :ok
  end

  defp handle_mcp_message(message, state) do
    # Handle different MCP message types
    case Map.get(message, :type) do
      :coordination_request ->
        # Handle coordination request
        Logger.info("Agent #{state.agent_id} handling coordination request")

      :task_delegation ->
        # Handle task delegation
        Logger.info("Agent #{state.agent_id} handling task delegation")

      _ ->
        Logger.debug(
          "Agent #{state.agent_id} received unknown MCP message type: #{Map.get(message, :type)}"
        )
    end
  end

  defp react_to_modality_change(event, state) do
    # React to critical modality changes
    cond do
      event.modality_id == :energy && event.new_value < 0.3 ->
        Logger.warning("Agent #{state.agent_id} low energy: #{event.new_value}")

      event.modality_id == :stress && event.new_value > 0.8 ->
        Logger.warning("Agent #{state.agent_id} high stress: #{event.new_value}")

      true ->
        :ok
    end
  end
end
