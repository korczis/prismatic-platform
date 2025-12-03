defmodule Prismatic.Kernel.AiPlatform do
  @moduledoc """
  Main AI Platform Integration module for the Prismatic Kernel.

  This module coordinates all AI system integrations within the kernel,
  providing automated platform development through AI systems including:

  - Prompt IDE Integration - Automated prompt generation and optimization
  - Agent Registry Coordination - Automated agent deployment and management
  - Blackboard System Sync - Knowledge management and synchronization
  - LLM Hub Optimization - Provider optimization and load balancing
  - Society Coordination - Multi-agent society management and orchestration

  ## Features

  - Real-time AI system status monitoring
  - Automated cross-system integration workflows
  - Intelligent resource allocation and optimization
  - Self-healing AI system coordination
  - Advanced analytics and performance metrics
  - Automated platform development capabilities
  """

  use GenServer

  require Logger

  alias Prismatic.Kernel.AiPlatform.{
    PromptGenerator,
    AgentDeployer,
    BlackboardSync,
    LlmOptimizer,
    SocietyCoordinator
  }

  @doc """
  Starts the AI Platform integration system.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Sets the auto mode for AI platform automation.
  """
  @spec set_auto_mode(term()) :: term()
  def set_auto_mode(enabled) when is_boolean(enabled) do
    GenServer.call(__MODULE__, {:set_auto_mode, enabled}, 30_000)
  end

  @doc """
  Triggers emergency stop for all AI automation.
  """
  @spec emergency_stop() :: term()
  def emergency_stop do
    GenServer.call(__MODULE__, :emergency_stop, 30_000)
  end

  @doc """
  Gets the current status of the AI platform.
  """
  @spec get_status() :: {:ok, term()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 30_000)
  end

  @doc """
  Triggers automatic synchronization of all AI systems.
  """
  @spec auto_sync_systems() :: term()
  def auto_sync_systems do
    GenServer.cast(__MODULE__, :auto_sync_systems)
  end

  @doc """
  Gets active automation workflows.
  """
  @spec get_active_workflows() :: {:ok, term()} | {:error, term()}
  def get_active_workflows do
    GenServer.call(__MODULE__, :get_active_workflows, 30_000)
  end

  # GenServer Callbacks

  @impl true
@spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("Starting AI Platform Integration System")

    if connected?() do
      # Subscribe to AI system events
      Phoenix.PubSub.subscribe(Prismatic.Kernel.PubSub, "ai_platform:*")

      # Start periodic sync if auto mode is enabled
      :timer.send_interval(30_000, self(), :periodic_sync)
    end

    state = %{
      auto_mode: true,
      status: :healthy,
      workflows: [],
      last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{
        sync_count: 0,
        error_count: 0,
        optimization_count: 0
      }
    }

    {:ok, state}
  end

  @impl true
@spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:set_auto_mode, enabled}, _from, state) do
    Logger.info("AI Platform auto mode #{if enabled, do: "enabled", else: "disabled"}")

    new_state = %{state | auto_mode: enabled}

    # Broadcast status change
    Phoenix.PubSub.broadcast(
      Prismatic.Kernel.PubSub,
      "ai_platform:status",
      {:auto_mode_changed, enabled}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:emergency_stop, _from, state) do
    Logger.warning("AI Platform emergency stop activated")

    new_state = %{state | auto_mode: false, status: :emergency_stopped}

    # Broadcast emergency stop
    Phoenix.PubSub.broadcast(
      Prismatic.Kernel.PubSub,
      "ai_platform:emergency",
      {:emergency_stop_activated, DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      auto_mode: state.auto_mode,
      status: state.status,
      last_sync: state.last_sync,
      metrics: state.metrics,
      uptime: get_uptime()
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_active_workflows, _from, state) do
    {:reply, state.workflows, state}
  end

  @impl true
@spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast(:auto_sync_systems, %{auto_mode: true} = state) do
    Logger.debug("Triggering automatic AI systems sync")

    # Trigger sync for all AI systems
    spawn(fn -> sync_all_systems() end)

    new_state = %{state |
      last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{state.metrics | sync_count: state.metrics.sync_count + 1}
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:auto_sync_systems, state) do
    Logger.debug("Auto sync skipped - auto mode disabled")
    {:noreply, state}
  end

  @impl true
@spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:periodic_sync, %{auto_mode: true} = state) do
    spawn(fn -> auto_sync_systems() end)
    {:noreply, state}
  end

  @impl true
  def handle_info(:periodic_sync, state) do
    {:noreply, state}
  end

  @impl true
  def handle_info({:ai_system_event, event}, state) do
    Logger.debug("Received AI system event: #{inspect(event)}")
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp connected? do
    Process.whereis(Prismatic.Kernel.PubSub) != nil
  end

  defp sync_all_systems do
    systems = [:prompts, :agents, :blackboard, :llm, :societies]

    Enum.each(systems, fn system ->
      case sync_system(system) do
        :ok ->
          Logger.debug("Successfully synced #{system}")
        {:error, reason} ->
          Logger.warning("Failed to sync #{system}: #{inspect(reason)}")
      end
    end)
  end

  defp sync_system(:prompts), do: PromptGenerator.sync_with_prompt_ide()
  defp sync_system(:agents), do: AgentDeployer.sync_with_agent_registry()
  defp sync_system(:blackboard), do: BlackboardSync.sync_knowledge_base()
  defp sync_system(:llm), do: LlmOptimizer.sync_providers()
  defp sync_system(:societies), do: SocietyCoordinator.sync_societies()
  defp sync_system(_), do: {:error, :unknown_system}

  defp get_uptime do
    case :erlang.statistics(:wall_clock) do
      {uptime_ms, _} -> div(uptime_ms, 1000)
      _ -> 0
    end
  end
end
