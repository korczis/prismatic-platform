defmodule Prismatic.Devcode.MyceliumWorker do
  @moduledoc """
  DevCode MyceliumWorker - Distributed worker for LLM-powered code generation.

  This GenServer registers with the Mycelium network as a DevCode worker,
  enabling distributed discovery and task coordination via the mycelium
  coordination layer.

  ## Architecture

  ```
  DevCodeLive (UI) --> MyceliumRegistry.discover_workers()
                           |
                           v
                   PrismaticAgents.Mycelium.find_agents([:code_execution, :devcode, :llm_worker])
                           |
                           v
                   MyceliumWorker (this module) <-- Task execution requests
                           |
                           v
                   RuntimeAdapter --> LLM Provider (Ollama/OpenAI/Anthropic)
  ```

  ## Features

  - **Mycelium Registration**: Auto-registers with capabilities on startup
  - **Heartbeat Monitoring**: Periodic heartbeat to maintain worker health status
  - **Task Execution**: Handles code generation requests via RuntimeAdapter
  - **Signal Emission**: Emits mycelium signals for task lifecycle events
  - **Graceful Degradation**: Safe fallback when Mycelium not available

  ## Capabilities

  The worker registers with the following capabilities:
  - `:code_execution` - Can execute code generation tasks
  - `:devcode` - DevCode-specific worker
  - `:llm_worker` - Uses LLM providers for processing

  ## Usage

      # Start the worker (typically via supervision tree)
      {:ok, pid} = MyceliumWorker.start_link([])

      # Execute a task
      {:ok, result} = MyceliumWorker.execute_task(%{
        prompt: "Write an Elixir GenServer for caching",
        provider: :ollama,
        session_id: "session_123"
      })

      # Get worker status
      {:ok, status} = MyceliumWorker.get_status()

  ## Configuration

  The worker can be configured via Application config:

      config :prismatic, Prismatic.Devcode.MyceliumWorker,
        heartbeat_interval: 30_000,  # 30 seconds
        default_provider: :ollama,
        task_timeout: 60_000         # 60 seconds

  ## Telemetry Events

  - `[:prismatic, :devcode, :worker, :started]` - Worker started
  - `[:prismatic, :devcode, :worker, :registered]` - Registered with Mycelium
  - `[:prismatic, :devcode, :worker, :heartbeat]` - Heartbeat emitted
  - `[:prismatic, :devcode, :worker, :task, :start]` - Task execution started
  - `[:prismatic, :devcode, :worker, :task, :stop]` - Task execution completed
  """

  use GenServer

  require Logger

  alias Phoenix.PubSub
  alias Prismatic.LLM.RuntimeAdapter

  # Worker capabilities for Mycelium discovery (matches DevCodeLive expectations)
  @capabilities [:code_execution, :devcode, :llm_worker]

  # Default heartbeat interval: 30 seconds
  @default_heartbeat_interval 30_000

  # Default task timeout: 60 seconds
  @default_task_timeout 60_000

  # PubSub topics
  @mycelium_topic "mycelium:devcode"
  @worker_topic "dev_code:workers"

  @type task_params :: %{
          prompt: String.t(),
          provider: atom(),
          session_id: String.t(),
          priority: atom() | nil,
          context: map() | nil
        }

  @type worker_status :: %{
          id: String.t(),
          status: :idle | :busy | :error,
          node: node(),
          capabilities: [atom()],
          started_at: DateTime.t(),
          current_task: String.t() | nil,
          task_count: non_neg_integer(),
          success_count: non_neg_integer(),
          error_count: non_neg_integer(),
          last_heartbeat: DateTime.t()
        }

  # Client API

  @doc """
  Starts the MyceliumWorker GenServer.

  ## Options

  - `:name` - Registered name (default: `__MODULE__`)
  - `:heartbeat_interval` - Heartbeat interval in ms (default: 30_000)
  - `:default_provider` - Default LLM provider (default: :ollama)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Executes a code generation task.

  ## Parameters

  - `task_params` - Map with:
    - `:prompt` (required) - The code generation prompt
    - `:provider` - LLM provider (:ollama, :openai, :anthropic)
    - `:session_id` - Session identifier for RuntimeAdapter
    - `:priority` - Task priority (:low, :normal, :high)
    - `:context` - Additional context map

  ## Returns

  - `{:ok, result}` - Successful task execution with result
  - `{:error, reason}` - Task execution failed

  ## Examples

      {:ok, result} = MyceliumWorker.execute_task(%{
        prompt: "Write an Elixir GenServer",
        provider: :ollama,
        session_id: "session_123"
      })
  """
  @spec execute_task(task_params()) :: {:ok, map()} | {:error, term()}
  def execute_task(task_params) do
    GenServer.call(__MODULE__, {:execute_task, task_params}, @default_task_timeout)
  end

  @doc """
  Gets the current worker status.

  ## Returns

  - `{:ok, status}` - Worker status map

  ## Examples

      {:ok, status} = MyceliumWorker.get_status()
      # => %{id: "mycelium_worker", status: :idle, ...}
  """
  @spec get_status() :: {:ok, worker_status()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Gets worker capabilities.

  ## Returns

  List of capability atoms.

  ## Examples

      [:code_execution, :devcode, :llm_worker] = MyceliumWorker.capabilities()
  """
  @spec capabilities() :: [atom()]
  def capabilities, do: @capabilities

  @doc """
  Checks if the worker is available for task execution.

  ## Returns

  - `true` - Worker is idle and can accept tasks
  - `false` - Worker is busy or in error state
  """
  @spec available?() :: boolean()
  def available? do
    case GenServer.call(__MODULE__, :get_status, 5_000) do
      {:ok, %{status: :idle}} -> true
      _ -> false
    end
  rescue
    _ -> false
  end

  # Server Callbacks

  @impl GenServer
  def init(opts) do
    Logger.info("[MyceliumWorker] Initializing DevCode Mycelium worker")

    # Get configuration with defaults
    heartbeat_interval =
      Keyword.get(
        opts,
        :heartbeat_interval,
        Application.get_env(:prismatic, __MODULE__)[:heartbeat_interval] ||
          @default_heartbeat_interval
      )

    default_provider =
      Keyword.get(
        opts,
        :default_provider,
        Application.get_env(:prismatic, __MODULE__)[:default_provider] || :ollama
      )

    worker_id = generate_worker_id()
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    state = %{
      id: worker_id,
      status: :idle,
      node: node(),
      capabilities: @capabilities,
      started_at: now,
      current_task: nil,
      task_count: 0,
      success_count: 0,
      error_count: 0,
      last_heartbeat: now,
      heartbeat_interval: heartbeat_interval,
      default_provider: default_provider,
      config: %{
        heartbeat_interval: heartbeat_interval,
        default_provider: default_provider
      }
    }

    # Emit telemetry - worker started
    :telemetry.execute(
      [:prismatic, :devcode, :worker, :started],
      %{timestamp: System.system_time()},
      %{worker_id: worker_id, node: node(), capabilities: @capabilities}
    )

    # Register with Mycelium network (async to not block init)
    send(self(), :register_with_mycelium)

    # Schedule first heartbeat
    schedule_heartbeat(heartbeat_interval)

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute_task, task_params}, _from, state) do
    case execute_task_impl(task_params, state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      id: state.id,
      status: state.status,
      node: state.node,
      capabilities: state.capabilities,
      started_at: state.started_at,
      current_task: state.current_task,
      task_count: state.task_count,
      success_count: state.success_count,
      error_count: state.error_count,
      last_heartbeat: state.last_heartbeat
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_info(:register_with_mycelium, state) do
    case register_with_mycelium(state) do
      :ok ->
        Logger.info("[MyceliumWorker] Successfully registered with Mycelium network")

        :telemetry.execute(
          [:prismatic, :devcode, :worker, :registered],
          %{timestamp: System.system_time()},
          %{worker_id: state.id, capabilities: @capabilities}
        )

        {:noreply, state}

      {:error, reason} ->
        Logger.warning(
          "[MyceliumWorker] Failed to register with Mycelium: #{inspect(reason)}. Will retry on next heartbeat."
        )

        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info(:heartbeat, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    new_state = %{state | last_heartbeat: now}

    # Send heartbeat to Mycelium
    case send_heartbeat(new_state) do
      :ok ->
        :telemetry.execute(
          [:prismatic, :devcode, :worker, :heartbeat],
          %{timestamp: System.system_time()},
          %{worker_id: state.id, status: state.status}
        )

      {:error, reason} ->
        Logger.debug("[MyceliumWorker] Heartbeat failed: #{inspect(reason)}")
        # Try to re-register on next heartbeat
        send(self(), :register_with_mycelium)
    end

    # Schedule next heartbeat
    schedule_heartbeat(state.heartbeat_interval)

    {:noreply, new_state}
  end

  # Handle mycelium task requests from network
  @impl GenServer
  def handle_info({:mycelium_task_request, task_params}, state) do
    Logger.debug("[MyceliumWorker] Received task request from mycelium: #{inspect(task_params)}")

    case execute_task_impl(task_params, state) do
      {:ok, result, new_state} ->
        # Emit completion signal
        emit_task_signal(:task_completed, %{
          task_id: Map.get(task_params, :task_id, "unknown"),
          worker_id: state.id,
          result: result
        })

        {:noreply, new_state}

      {:error, reason, new_state} ->
        emit_task_signal(:task_failed, %{
          task_id: Map.get(task_params, :task_id, "unknown"),
          worker_id: state.id,
          reason: reason
        })

        {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[MyceliumWorker] Received unknown message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl GenServer
  def terminate(reason, state) do
    Logger.info("[MyceliumWorker] Shutting down: #{inspect(reason)}")

    # Depart from Mycelium network
    depart_from_mycelium(state)

    :ok
  end

  # Private Functions

  defp execute_task_impl(task_params, state) do
    task_id = Map.get(task_params, :task_id) || generate_task_id()
    busy_state = prepare_task_execution(task_id, task_params, state)
    start_time = System.monotonic_time(:millisecond)

    result = execute_llm_request(task_params, task_id, state)
    duration = System.monotonic_time(:millisecond) - start_time

    finalize_task_execution(result, task_id, duration, busy_state, state)
  end

  defp prepare_task_execution(task_id, task_params, state) do
    busy_state = %{state | status: :busy, current_task: task_id}

    emit_task_signal(:task_started, %{
      task_id: task_id,
      worker_id: state.id,
      prompt: String.slice(Map.get(task_params, :prompt, ""), 0, 100)
    })

    broadcast_worker_status(busy_state)

    :telemetry.execute(
      [:prismatic, :devcode, :worker, :task, :start],
      %{system_time: System.system_time()},
      %{worker_id: state.id, task_id: task_id}
    )

    busy_state
  end

  defp execute_llm_request(task_params, task_id, state) do
    provider = Map.get(task_params, :provider) || state.default_provider
    prompt = Map.get(task_params, :prompt, "")
    session_id = Map.get(task_params, :session_id) || "devcode_#{state.id}"
    context = Map.get(task_params, :context, %{})

    try do
      if runtime_adapter_available?() do
        RuntimeAdapter.send_request(
          provider: provider,
          prompt: prompt,
          session_id: session_id,
          context:
            Map.merge(context, %{worker_id: state.id, task_id: task_id, feature: "devcode"})
        )
      else
        Logger.warning("[MyceliumWorker] RuntimeAdapter not available, using mock result")
        create_mock_response(prompt, provider)
      end
    rescue
      error ->
        Logger.error("[MyceliumWorker] Task execution error: #{inspect(error)}")
        {:error, {:execution_error, Exception.message(error)}}
    end
  end

  defp create_mock_response(prompt, provider) do
    {:ok,
     %{
       content: "[Mock] Code generation result for: #{String.slice(prompt, 0, 50)}...",
       provider: provider,
       mock: true,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  defp finalize_task_execution({:ok, response}, task_id, duration, busy_state, state) do
    new_state = %{
      busy_state
      | status: :idle,
        current_task: nil,
        task_count: busy_state.task_count + 1,
        success_count: busy_state.success_count + 1
    }

    emit_task_telemetry(state.id, task_id, duration, :success)
    broadcast_worker_status(new_state)

    {:ok, Map.put(response, :task_id, task_id), new_state}
  end

  defp finalize_task_execution({:error, reason}, task_id, duration, busy_state, state) do
    new_state = %{
      busy_state
      | status: :idle,
        current_task: nil,
        task_count: busy_state.task_count + 1,
        error_count: busy_state.error_count + 1
    }

    emit_task_telemetry(state.id, task_id, duration, :error, reason)
    broadcast_worker_status(new_state)

    {:error, reason, new_state}
  end

  defp emit_task_telemetry(worker_id, task_id, duration, status, reason \\ nil) do
    metadata = %{worker_id: worker_id, task_id: task_id, status: status}
    metadata = if reason, do: Map.put(metadata, :reason, reason), else: metadata

    :telemetry.execute(
      [:prismatic, :devcode, :worker, :task, :stop],
      %{duration: duration},
      metadata
    )
  end

  defp register_with_mycelium(state) do
    if mycelium_available?() do
      agent_state = %{
        capabilities: @capabilities,
        status: state.status,
        node: state.node,
        started_at: state.started_at,
        worker_type: :devcode
      }

      PrismaticAgents.Mycelium.announce_agent(state.id, agent_state)
      :ok
    else
      Logger.debug("[MyceliumWorker] Mycelium not available, using PubSub fallback")

      # Fallback: broadcast via PubSub
      PubSub.broadcast(
        Prismatic.PubSub,
        @mycelium_topic,
        {:worker_registered, state.id,
         %{
           capabilities: @capabilities,
           status: state.status,
           node: state.node
         }}
      )

      :ok
    end
  rescue
    error ->
      {:error, error}
  end

  defp send_heartbeat(state) do
    if mycelium_available?() do
      # Re-announce to update status (acts as heartbeat)
      agent_state = %{
        capabilities: @capabilities,
        status: state.status,
        node: state.node,
        started_at: state.started_at,
        last_heartbeat: state.last_heartbeat,
        task_count: state.task_count,
        worker_type: :devcode
      }

      PrismaticAgents.Mycelium.announce_agent(state.id, agent_state)
      :ok
    else
      # Fallback: broadcast status via PubSub
      PubSub.broadcast(Prismatic.PubSub, @worker_topic, {:worker_status, state.id, state.status})
      :ok
    end
  rescue
    error ->
      {:error, error}
  end

  defp depart_from_mycelium(state) do
    if mycelium_available?() do
      PrismaticAgents.Mycelium.agent_departing(state.id)
    end

    # Also broadcast via PubSub for UI updates
    PubSub.broadcast(Prismatic.PubSub, @worker_topic, {:worker_departed, state.id})
  rescue
    _ -> :ok
  end

  defp emit_task_signal(signal_type, metadata) do
    enriched_metadata =
      metadata
      |> Map.put(:source, :devcode_worker)
      |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    if mycelium_signals_available?() do
      mycelium_signal = signal_type_to_mycelium(signal_type)
      strength = signal_strength(signal_type)

      Prismatic.Mycelium.Signals.emit(mycelium_signal, strength, enriched_metadata)
    else
      # Fallback: broadcast via PubSub
      PubSub.broadcast(
        Prismatic.PubSub,
        @mycelium_topic,
        {:task_signal, signal_type, enriched_metadata}
      )
    end
  rescue
    _ -> :ok
  end

  defp broadcast_worker_status(state) do
    status_data = %{
      status: state.status,
      node: state.node,
      current_task: state.current_task,
      capabilities: state.capabilities,
      task_count: state.task_count
    }

    PubSub.broadcast(
      Prismatic.PubSub,
      @worker_topic,
      {:worker_status, state.id, status_data}
    )
  rescue
    _ -> :ok
  end

  # Check if Mycelium module is available
  defp mycelium_available? do
    Code.ensure_loaded?(PrismaticAgents.Mycelium) and
      function_exported?(PrismaticAgents.Mycelium, :announce_agent, 2)
  end

  # Check if Mycelium Signals module is available
  defp mycelium_signals_available? do
    Code.ensure_loaded?(Prismatic.Mycelium.Signals) and
      function_exported?(Prismatic.Mycelium.Signals, :emit, 3)
  end

  # Check if RuntimeAdapter is available
  defp runtime_adapter_available? do
    Code.ensure_loaded?(Prismatic.LLM.RuntimeAdapter) and
      function_exported?(Prismatic.LLM.RuntimeAdapter, :send_request, 1) and
      Process.whereis(Prismatic.LLM.RuntimeAdapter) != nil
  end

  # Map signal types to Mycelium signal types
  defp signal_type_to_mycelium(:task_started), do: :assembly_call
  defp signal_type_to_mycelium(:task_completed), do: :nutrient_flow
  defp signal_type_to_mycelium(:task_failed), do: :pathway_blocked
  defp signal_type_to_mycelium(:worker_busy), do: :nutrient_scarce
  defp signal_type_to_mycelium(:worker_idle), do: :nutrient_abundant
  defp signal_type_to_mycelium(_), do: :nutrient_flow

  # Determine signal strength based on type
  defp signal_strength(:task_started), do: :strong
  defp signal_strength(:task_completed), do: :moderate
  defp signal_strength(:task_failed), do: :critical
  defp signal_strength(_), do: :moderate

  defp schedule_heartbeat(interval) do
    Process.send_after(self(), :heartbeat, interval)
  end

  defp generate_worker_id do
    node_str = node() |> Atom.to_string() |> String.replace("@", "_")
    "devcode_worker_#{node_str}_#{:erlang.unique_integer([:positive, :monotonic])}"
  end

  defp generate_task_id do
    "devcode_task_#{:erlang.unique_integer([:positive, :monotonic])}"
  end
end
