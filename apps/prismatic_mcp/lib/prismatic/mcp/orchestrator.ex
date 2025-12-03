defmodule Prismatic.MCP.Orchestrator do
  @moduledoc """
  Orchestrator for MCP Gateway - Phase 6.

  Provides leader election and worker coordination:
  - Leader election with automatic failover
  - Worker registration and heartbeat
  - Task distribution and assignment
  - Health monitoring and rebalancing

  ## Architecture

  - One leader instance coordinates all workers
  - Workers send heartbeats every 10 seconds
  - Leader assigns tasks based on worker capabilities
  - Automatic leader re-election on failure

  ## Roles

  - **Leader**: Coordinates task distribution, monitors workers
  - **Worker**: Executes tasks, sends heartbeats to leader
  - **Candidate**: Participating in leader election
  """

  use GenServer
  require Logger

  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter
  alias Prismatic.MCP.{Context, PubSub, Capability}

  # 10 seconds
  @heartbeat_interval 10_000
  # 30 seconds
  @leader_timeout 30_000
  # 5 seconds
  @election_timeout 5_000

  # Client API

  @doc """
  Starts the Orchestrator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    instance_id = Keyword.get(opts, :instance_id, generate_instance_id())

    GenServer.start_link(__MODULE__, Keyword.put(opts, :instance_id, instance_id),
      name: __MODULE__
    )
  end

  @doc """
  Get current leader instance ID.

  ## Examples

      iex> Orchestrator.get_leader()
      {:ok, "instance-1"}

      iex> Orchestrator.get_leader()
      {:error, :no_leader}
  """
  @spec get_leader() :: {:ok, term()} | {:error, term()}
  def get_leader do
    case Context.get("orchestrator:leader", namespace: "config") do
      {:ok, leader_info} -> {:ok, leader_info.instance_id}
      {:error, :not_found} -> {:error, :no_leader}
    end
  end

  @doc """
  Get current role of this instance.

  Returns `:leader`, `:worker`, or `:candidate`.
  """
  @spec get_role() :: {:ok, term()} | {:error, term()}
  def get_role do
    GenServer.call(__MODULE__, :get_role, 30_000)
  end

  @doc """
  Assign a task to a worker.

  Leader-only operation. Returns worker instance ID that will execute the task.

  ## Examples

      iex> Orchestrator.assign_task(%{
      ...>   id: "task-123",
      ...>   type: :tool_execution,
      ...>   requirements: %{capability: "tools", version: "~> 1.0"}
      ...> })
      {:ok, "instance-2"}
  """
  @spec assign_task(term()) :: term()
  def assign_task(task) do
    GenServer.call(__MODULE__, {:assign_task, task}, 30_000)
  end

  @doc """
  Get list of all workers with their status.

  ## Examples

      # Returns list of worker status maps
      Orchestrator.list_workers()
      # => [
      #   %{instance_id: "instance-2", status: :healthy, last_heartbeat: ~U[2025-01-01 00:00:00Z]},
      #   %{instance_id: "instance-3", status: :healthy, last_heartbeat: ~U[2025-01-01 00:00:00Z]}
      # ]
  """
  @spec list_workers() :: list()
  def list_workers do
    GenServer.call(__MODULE__, :list_workers, 30_000)
  end

  @doc """
  Force leader election.

  Used for testing or manual failover.
  """
  @spec trigger_election() :: term()
  def trigger_election do
    GenServer.cast(__MODULE__, :trigger_election)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    instance_id = Keyword.fetch!(opts, :instance_id)

    # Subscribe to coordination events
    PubSub.subscribe("mcp:coordination")

    state = %{
      instance_id: instance_id,
      role: :candidate,
      leader_id: nil,
      workers: %{},
      tasks: %{},
      election_term: 0,
      last_leader_seen: nil
    }

    # Start leader election process
    schedule_election_check()
    trigger_election()

    Logger.info("MCP Orchestrator started: #{instance_id}")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_role, _from, state) do
    {:reply, state.role, state}
  end

  @impl true
  def handle_call({:assign_task, task}, _from, state) do
    if state.role != :leader do
      {:reply, {:error, :not_leader}, state}
    else
      # Find suitable worker based on task requirements
      result =
        case find_suitable_worker(task, state) do
          {:ok, worker_id} ->
            # Store task assignment
            task_id = Map.get(task, :id, generate_task_id())

            task_info =
              Map.merge(task, %{
                assigned_to: worker_id,
                assigned_at: DateTime.utc_now() |> DateTime.truncate(:second),
                status: :assigned
              })

            Context.put("task:#{task_id}", task_info, namespace: "task")

            # Emit mycelial step_enqueued event
            RuntimeAdapter.step_enqueued(
              "mcp-orchestrator",
              task_id,
              "task-assignment",
              %{
                task_type: Map.get(task, :type),
                worker_id: worker_id,
                requirements: Map.get(task, :requirements, %{}),
                assigned_by: state.instance_id
              },
              []
            )

            # Broadcast task assignment
            PubSub.broadcast_coordination(:task_assigned, %{
              task_id: task_id,
              worker_id: worker_id
            })

            {:ok, worker_id}

          error ->
            error
        end

      {:reply, result, state}
    end
  end

  @impl true
  def handle_call(:list_workers, _from, state) do
    workers =
      Enum.map(state.workers, fn {id, info} ->
        %{
          instance_id: id,
          status: worker_status(info),
          last_heartbeat: info.last_heartbeat,
          capabilities: info.capabilities
        }
      end)

    {:reply, workers, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast(:trigger_election, state) do
    Logger.info("Starting leader election (term #{state.election_term + 1})")

    new_term = state.election_term + 1

    # Emit mycelial event for election start
    RuntimeAdapter.step_enqueued(
      "mcp-orchestrator",
      "election-#{new_term}",
      "election-start",
      %{
        instance_id: state.instance_id,
        term: new_term,
        previous_leader: state.leader_id
      },
      []
    )

    # Broadcast election candidacy
    PubSub.broadcast_coordination(:election_started, %{
      instance_id: state.instance_id,
      term: new_term
    })

    # Wait for election timeout, then check if we should become leader
    Process.send_after(self(), {:election_timeout, new_term}, @election_timeout)

    {:noreply, %{state | role: :candidate, election_term: new_term}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info({:election_timeout, term}, state) do
    if state.election_term == term and state.role == :candidate do
      # Become leader
      Logger.info("Becoming leader (term #{term})")

      elected_at = DateTime.utc_now() |> DateTime.truncate(:second)

      Context.put(
        "orchestrator:leader",
        %{
          instance_id: state.instance_id,
          term: term,
          elected_at: elected_at
        },
        namespace: "config"
      )

      # Emit mycelial event for leader election
      RuntimeAdapter.step_finished(
        "mcp-orchestrator",
        "election-#{term}",
        "election-complete",
        %{
          role: :leader,
          term: term,
          instance_id: state.instance_id
        },
        :success,
        [],
        %{}
      )

      PubSub.broadcast_coordination(:leader_elected, %{
        leader: state.instance_id,
        term: term
      })

      schedule_leader_heartbeat()

      {:noreply, %{state | role: :leader, leader_id: state.instance_id}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:leader_heartbeat, state) do
    if state.role == :leader do
      # Send leader heartbeat
      PubSub.broadcast_coordination(:leader_heartbeat, %{
        leader: state.instance_id,
        term: state.election_term
      })

      # Check worker health
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      healthy_workers =
        Enum.filter(state.workers, fn {_id, info} ->
          DateTime.diff(now, info.last_heartbeat, :millisecond) < @leader_timeout
        end)
        |> Enum.into(%{})

      schedule_leader_heartbeat()

      {:noreply, %{state | workers: healthy_workers}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:election_check, state) do
    # Check if we need to start election
    if state.role == :worker do
      case state.last_leader_seen do
        nil ->
          trigger_election()

        last_seen ->
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          if DateTime.diff(now, last_seen, :millisecond) > @leader_timeout do
            Logger.warning("Leader timeout, starting election")
            trigger_election()
          end
      end
    end

    schedule_election_check()
    {:noreply, state}
  end

  @impl true
  def handle_info({:mcp_event, event}, state) do
    case event.type do
      :leader_elected ->
        handle_leader_elected(event.data, state)

      :leader_heartbeat ->
        handle_leader_heartbeat(event.data, state)

      :worker_heartbeat ->
        handle_worker_heartbeat(event.data, state)

      :election_started ->
        handle_election_started(event.data, state)

      _ ->
        {:noreply, state}
    end
  end

  # Private Helpers

  defp handle_leader_elected(data, state) do
    leader_id = data.leader
    term = data.term

    if leader_id != state.instance_id and term >= state.election_term do
      Logger.info("Leader elected: #{leader_id} (term #{term})")

      # Emit mycelial event for becoming worker
      RuntimeAdapter.step_started(
        "mcp-orchestrator",
        "worker-role-#{state.instance_id}",
        "become-worker",
        %{
          role: :worker,
          leader_id: leader_id,
          term: term,
          instance_id: state.instance_id
        },
        []
      )

      # Become worker and send heartbeat
      schedule_worker_heartbeat()

      {:noreply,
       %{
         state
         | role: :worker,
           leader_id: leader_id,
           election_term: term,
           last_leader_seen: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    else
      {:noreply, state}
    end
  end

  defp handle_leader_heartbeat(data, state) do
    if state.role == :worker and data.leader == state.leader_id do
      {:noreply, %{state | last_leader_seen: DateTime.utc_now() |> DateTime.truncate(:second)}}
    else
      {:noreply, state}
    end
  end

  defp handle_worker_heartbeat(data, state) do
    if state.role == :leader do
      worker_id = data.worker_id
      is_new_worker = not Map.has_key?(state.workers, worker_id)

      worker_info = %{
        last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
        capabilities: Map.get(data, :capabilities, [])
      }

      updated_workers = Map.put(state.workers, worker_id, worker_info)

      # Emit mycelial event for new worker registration
      if is_new_worker do
        RuntimeAdapter.step_started(
          "mcp-orchestrator",
          "worker-#{worker_id}",
          "worker-registered",
          %{
            worker_id: worker_id,
            capabilities: Map.get(data, :capabilities, []),
            leader: state.instance_id,
            term: state.election_term
          },
          []
        )
      end

      {:noreply, %{state | workers: updated_workers}}
    else
      {:noreply, state}
    end
  end

  defp handle_election_started(data, state) do
    # Another instance started election
    if data.term > state.election_term and state.role != :leader do
      Logger.info("Election started by #{data.instance_id} (term #{data.term})")
      {:noreply, %{state | election_term: data.term, role: :candidate}}
    else
      {:noreply, state}
    end
  end

  defp find_suitable_worker(task, state) do
    requirements = Map.get(task, :requirements, %{})

    # Filter workers by capability if required
    suitable_workers =
      if Map.has_key?(requirements, :capability) do
        cap_name = requirements.capability
        cap_version = Map.get(requirements, :version)

        capable_instances = Capability.find_instances(cap_name, version: cap_version)

        state.workers
        |> Enum.filter(fn {id, _info} -> id in capable_instances end)
        |> Enum.into(%{})
      else
        state.workers
      end

    case Map.keys(suitable_workers) do
      [] -> {:error, :no_suitable_workers}
      [worker_id | _] -> {:ok, worker_id}
    end
  end

  defp worker_status(info) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    diff_ms = DateTime.diff(now, info.last_heartbeat, :millisecond)

    cond do
      diff_ms < 15_000 -> :healthy
      diff_ms < 30_000 -> :degraded
      true -> :unhealthy
    end
  end

  defp schedule_election_check do
    Process.send_after(self(), :election_check, @leader_timeout)
  end

  defp schedule_leader_heartbeat do
    Process.send_after(self(), :leader_heartbeat, @heartbeat_interval)
  end

  defp schedule_worker_heartbeat do
    # Send immediate heartbeat
    send(self(), :worker_heartbeat)
    Process.send_after(self(), :worker_heartbeat, @heartbeat_interval)
  end

  defp generate_instance_id do
    "mcp-#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp generate_task_id do
    "task-#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end
end
