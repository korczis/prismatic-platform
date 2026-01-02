defmodule PrismaticClaude.Launcher do
  @moduledoc """
  Runtime launcher API for executing agent runs.

  Manages lifecycle of agent executions using Task.Supervisor for
  concurrent run management with status tracking.

  ## Features
  - Start agent runs with configuration
  - Cancel running agent executions
  - Monitor run progress and status
  - Handle run lifecycle management
  - Track active runs in ETS for fast lookup

  ## Usage

      # Start a new agent run
      {:ok, run_id} = Launcher.start_run(%{
        agent_id: "agent-123",
        config: %{model: "gpt-4", temperature: 0.7},
        callback: fn result -> IO.inspect(result) end
      })

      # Check run status
      {:ok, status} = Launcher.get_run_status(run_id)

      # List all active runs
      runs = Launcher.list_active_runs()

      # Cancel a running execution
      :ok = Launcher.cancel_run(run_id)
  """

  require Logger
  use GenServer

  @ets_table :launcher_runs
  @type run_id :: String.t()
  @type run_status :: :pending | :running | :completed | :failed | :cancelled
  @type run_config :: map()

  # Client API

  @doc """
  Starts the Launcher GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.Launcher.start_link(arg_1)
    result

    iex> PrismaticClaude.Launcher.start_link(arg_2)
    result

    iex> PrismaticClaude.Launcher.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new agent run with the given configuration.

  ## Parameters
    - config: Map with keys:
      - :agent_id - Identifier for the agent to run
      - :config - Agent-specific configuration
      - :callback - Optional function to call on completion

  ## Returns
    - {:ok, run_id} - Run started successfully with unique ID
    - {:error, reason} - Run failed to start
  """
  @spec start_run(run_config()) :: {:ok, run_id()} | {:error, term()}
  @doc """
  Starts run given config.

    iex> PrismaticClaude.Launcher.start_run(%{})
    result

    iex> PrismaticClaude.Launcher.start_run(%{})
    result

    iex> PrismaticClaude.Launcher.start_run(%{})
    result
  """
  def start_run(config) do
    GenServer.call(__MODULE__, {:start_run, config}, 30_000)
  end

  @doc """
  Cancels a running agent execution gracefully.

  ## Parameters
    - run_id: Unique identifier for the run to cancel

  ## Returns
    - :ok - Run cancelled successfully
    - {:error, :run_not_found} - Run ID not found
    - {:error, :already_completed} - Run already finished
  """
  @spec cancel_run(run_id()) :: :ok | {:error, :run_not_found | :already_completed}
  @doc """
  Executes cancel run.

    iex> PrismaticClaude.Launcher.cancel_run("id_1")
    result

    iex> PrismaticClaude.Launcher.cancel_run("id_2")
    result

    iex> PrismaticClaude.Launcher.cancel_run("id_3")
    result
  """
  def cancel_run(run_id) do
    GenServer.call(__MODULE__, {:cancel_run, run_id}, 30_000)
  end

  @doc """
  Retrieves the current status of a run.

  ## Parameters
    - run_id: Unique identifier for the run

  ## Returns
    - {:ok, status_map} - Run status with details
    - {:error, :run_not_found} - Run ID not found

  Status map includes:
    - :status - :pending | :running | :completed | :failed | :cancelled
    - :started_at - Timestamp when run started
    - :completed_at - Timestamp when run completed (if applicable)
    - :result - Run result (if completed)
    - :error - Error details (if failed)
  """
  @spec get_run_status(run_id()) :: {:ok, map()} | {:error, :run_not_found}
  @doc """
  Gets run status given run id.

    iex> PrismaticClaude.Launcher.get_run_status("id_1")
    {:ok, result}

    iex> PrismaticClaude.Launcher.get_run_status("id_2")
    {:ok, result}

    iex> PrismaticClaude.Launcher.get_run_status("id_3")
    {:ok, result}
  """
  def get_run_status(run_id) do
    GenServer.call(__MODULE__, {:get_run_status, run_id}, 30_000)
  end

  @doc """
  Lists all currently active (pending or running) runs.

  ## Returns
    - List of run status maps with run_id included
  """
  @spec list_active_runs() :: [map()]
  def list_active_runs do
    GenServer.call(__MODULE__, :list_active_runs, 30_000)
  end

  @doc """
  Lists all runs (including completed, failed, cancelled).

  ## Returns
    - List of all run status maps with run_id included
  """
  @spec list_all_runs() :: [map()]
  def list_all_runs do
    GenServer.call(__MODULE__, :list_all_runs, 30_000)
  end

  @doc """
  Lists runs filtered by status.

  ## Parameters
    - status: Run status to filter by (:pending | :running | :completed | :failed | :cancelled)

  ## Returns
    - List of run status maps matching the status
  """
  @spec list_runs_by_status(run_status()) :: [map()]
  @doc """
  Lists runs by status given status.

    iex> PrismaticClaude.Launcher.list_runs_by_status(arg_1)
    [...]

    iex> PrismaticClaude.Launcher.list_runs_by_status(arg_2)
    [...]

    iex> PrismaticClaude.Launcher.list_runs_by_status(arg_3)
    [...]
  """
  def list_runs_by_status(status) do
    GenServer.call(__MODULE__, {:list_runs_by_status, status}, 30_000)
  end

  @doc """
  Lists runs filtered by agent ID.

  ## Parameters
    - agent_id: Agent identifier to filter by

  ## Returns
    - List of run status maps for the specified agent
  """
  @spec list_runs_by_agent(String.t()) :: [map()]
  @doc """
  Lists runs by agent given agent id.

    iex> PrismaticClaude.Launcher.list_runs_by_agent("id_1")
    [...]

    iex> PrismaticClaude.Launcher.list_runs_by_agent("id_2")
    [...]

    iex> PrismaticClaude.Launcher.list_runs_by_agent("id_3")
    [...]
  """
  def list_runs_by_agent(agent_id) do
    GenServer.call(__MODULE__, {:list_runs_by_agent, agent_id}, 30_000)
  end

  @doc """
  Get summary statistics for all runs.

  ## Returns
    - Map with statistics:
      - :total_runs - Total number of runs
      - :runs_by_status - Breakdown by status
      - :runs_by_agent - Breakdown by agent
      - :avg_duration_ms - Average duration for completed runs
      - :success_rate - Ratio of successful runs to total
  """
  @spec get_run_statistics() :: map()
  def get_run_statistics do
    GenServer.call(__MODULE__, :get_run_statistics, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Launcher.init([])
    result

    iex> PrismaticClaude.Launcher.init([])
    result

    iex> PrismaticClaude.Launcher.init([])
    result
  """
  def init(_opts) do
    # Create ETS table for run tracking
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])
    Logger.info("Launcher started with ETS table: #{@ets_table}")
    {:ok, %{}}
  end

  @impl true
  def handle_call({:start_run, config}, _from, state) do
    run_id = generate_run_id()

    # Validate config
    case validate_config(config) do
      :ok ->
        agent_id = Map.get(config, :agent_id) || config["agent_id"]

        # Start task asynchronously
        task =
          Task.Supervisor.async_nolink(PrismaticClaude.TaskSup, fn ->
            execute_agent_run(run_id, config)
          end)

        # Store run metadata in ETS
        run_metadata = %{
          run_id: run_id,
          status: :running,
          task_ref: task.ref,
          task_pid: task.pid,
          config: config,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          completed_at: nil,
          result: nil,
          error: nil
        }

        :ets.insert(@ets_table, {run_id, run_metadata})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_claude, :launcher, :run_started],
          %{},
          %{run_id: run_id, agent_id: agent_id}
        )

        Logger.info("Started agent run: #{run_id}")
        {:reply, {:ok, run_id}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:cancel_run, run_id}, _from, state) do
    case :ets.lookup(@ets_table, run_id) do
      [{^run_id, metadata}] ->
        case metadata.status do
          status when status in [:completed, :failed, :cancelled] ->
            {:reply, {:error, :already_completed}, state}

          _ ->
            # Attempt to kill the task
            if Process.alive?(metadata.task_pid) do
              Process.exit(metadata.task_pid, :kill)
            end

            # Update status
            updated_metadata = %{metadata | status: :cancelled, completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}
            :ets.insert(@ets_table, {run_id, updated_metadata})

            # Emit telemetry
            :telemetry.execute(
              [:prismatic_claude, :launcher, :run_cancelled],
              %{},
              %{run_id: run_id}
            )

            Logger.info("Cancelled agent run: #{run_id}")
            {:reply, :ok, state}
        end

      [] ->
        {:reply, {:error, :run_not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_run_status, run_id}, _from, state) do
    case :ets.lookup(@ets_table, run_id) do
      [{^run_id, metadata}] ->
        # Return sanitized status (remove internal fields)
        status = Map.drop(metadata, [:task_ref, :task_pid, :config])
        {:reply, {:ok, status}, state}

      [] ->
        {:reply, {:error, :run_not_found}, state}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.Launcher.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticClaude.Launcher.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticClaude.Launcher.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:list_active_runs, _from, state) do
    active_runs =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn {_run_id, metadata} ->
        metadata.status in [:pending, :running]
      end)
      |> Enum.map(fn {_run_id, metadata} ->
        Map.drop(metadata, [:task_ref, :task_pid])
      end)

    {:reply, active_runs, state}
  end

  @impl true
  def handle_call(:list_all_runs, _from, state) do
    all_runs =
      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_run_id, metadata} ->
        Map.drop(metadata, [:task_ref, :task_pid])
      end)

    {:reply, all_runs, state}
  end

  @impl true
  def handle_call({:list_runs_by_status, status}, _from, state) do
    runs =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn {_run_id, metadata} ->
        metadata.status == status
      end)
      |> Enum.map(fn {_run_id, metadata} ->
        Map.drop(metadata, [:task_ref, :task_pid])
      end)

    {:reply, runs, state}
  end

  @impl true
  def handle_call({:list_runs_by_agent, agent_id}, _from, state) do
    runs =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn {_run_id, metadata} ->
        config_agent_id = Map.get(metadata.config, :agent_id) || Map.get(metadata.config, "agent_id")
        config_agent_id == agent_id
      end)
      |> Enum.map(fn {_run_id, metadata} ->
        Map.drop(metadata, [:task_ref, :task_pid])
      end)

    {:reply, runs, state}
  end

  @impl true
  def handle_call(:get_run_statistics, _from, state) do
    all_runs = :ets.tab2list(@ets_table)
    total_runs = length(all_runs)

    # Group by status
    runs_by_status =
      all_runs
      |> Enum.group_by(fn {_run_id, metadata} -> metadata.status end)
      |> Enum.map(fn {status, runs} -> {status, length(runs)} end)
      |> Enum.into(%{})

    # Group by agent
    runs_by_agent =
      all_runs
      |> Enum.group_by(fn {_run_id, metadata} ->
        Map.get(metadata.config, :agent_id) || metadata.config["agent_id"]
      end)
      |> Enum.map(fn {agent_id, runs} -> {agent_id, length(runs)} end)
      |> Enum.into(%{})

    # Calculate average duration for completed runs
    completed_runs =
      all_runs
      |> Enum.filter(fn {_run_id, metadata} ->
        metadata.status == :completed && metadata.completed_at != nil
      end)

    avg_duration_ms =
      if completed_runs != [] do
        total_duration =
          completed_runs
          |> Enum.map(fn {_run_id, metadata} ->
            DateTime.diff(metadata.completed_at, metadata.started_at, :millisecond)
          end)
          |> Enum.sum()

        div(total_duration, length(completed_runs))
      else
        0
      end

    # Calculate success rate
    successful_count = Map.get(runs_by_status, :completed, 0)

    success_rate =
      if total_runs > 0 do
        successful_count / total_runs
      else
        0.0
      end

    statistics = %{
      total_runs: total_runs,
      runs_by_status: runs_by_status,
      runs_by_agent: runs_by_agent,
      avg_duration_ms: avg_duration_ms,
      success_rate: success_rate
    }

    {:reply, statistics, state}
  end

  @impl true
  def handle_info({ref, result}, state) when is_reference(ref) do
    # Task completed successfully
    case find_run_by_ref(ref) do
      {:ok, run_id, metadata} ->
        duration_ms =
          DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), metadata.started_at, :millisecond)

        updated_metadata = %{
          metadata
          | status: :completed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            result: result
        }

        :ets.insert(@ets_table, {run_id, updated_metadata})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_claude, :launcher, :run_completed],
          %{duration_ms: duration_ms},
          %{run_id: run_id}
        )

        # Call callback if provided
        if callback = get_in(metadata.config, [:callback]) do
          callback.(result)
        end

        Logger.info("Agent run completed: #{run_id}")

      :not_found ->
        Logger.warning("Received result for unknown run: #{inspect(ref)}")
    end

    # Demonitor the task
    Process.demonitor(ref, [:flush])
    {:noreply, state}
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    # Task failed or was killed
    case find_run_by_ref(ref) do
      {:ok, run_id, metadata} ->
        status =
          case reason do
            :normal -> :completed
            :killed -> :cancelled
            _ -> :failed
          end

        updated_metadata = %{
          metadata
          | status: status,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            error: if(status == :failed, do: reason, else: nil)
        }

        :ets.insert(@ets_table, {run_id, updated_metadata})

        # Emit telemetry based on status
        case status do
          :failed ->
            :telemetry.execute(
              [:prismatic_claude, :launcher, :run_failed],
              %{},
              %{run_id: run_id, error: reason}
            )

          :cancelled ->
            :telemetry.execute(
              [:prismatic_claude, :launcher, :run_cancelled],
              %{},
              %{run_id: run_id}
            )

          _ ->
            :ok
        end

        Logger.info("Agent run #{status}: #{run_id}")

      :not_found ->
        Logger.warning("Received DOWN for unknown run: #{inspect(ref)}")
    end

    {:noreply, state}
  end

  # Private Helpers

  defp generate_run_id do
    "run-" <> (:rand.uniform(1_000_000_000) |> Integer.to_string(36) |> String.downcase())
  end

  defp validate_config(config) do
    cond do
      !is_map(config) ->
        {:error, :invalid_config}

      !Map.has_key?(config, :agent_id) && !Map.has_key?(config, "agent_id") ->
        {:error, :missing_agent_id}

      true ->
        :ok
    end
  end

  defp execute_agent_run(run_id, config) do
    # This is where actual agent execution would happen
    # In production, this would call the appropriate agent runtime
    Logger.debug("Executing agent run: #{run_id} with config: #{inspect(config)}")

    agent_id = Map.get(config, :agent_id) || config["agent_id"]

    # Stub result - in production, this would be the actual agent output
    %{
      run_id: run_id,
      agent_id: agent_id,
      status: :completed,
      output: "Agent execution completed successfully (stub)",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp find_run_by_ref(target_ref) do
    # ETS match doesn't support map pattern matching
    # Instead, iterate through all entries and find by task_ref
    case :ets.tab2list(@ets_table)
         |> Enum.find(fn {_run_id, metadata} -> metadata.task_ref == target_ref end) do
      {run_id, metadata} -> {:ok, run_id, metadata}
      nil -> :not_found
    end
  end
end
