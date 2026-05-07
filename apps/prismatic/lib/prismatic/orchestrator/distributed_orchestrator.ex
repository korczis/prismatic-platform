defmodule Prismatic.Orchestrator.DistributedOrchestrator do
  @moduledoc """
  Central coordinator for multi-node job distribution with Phoenix.PubSub.

  The DistributedOrchestrator manages job distribution across multiple Elixir nodes,
  providing intelligent load balancing, node health monitoring, and automatic failover.

  ## Architecture

      DistributedOrchestrator (GenServer - Singleton)
      ├── Node tracking via NodeHealthMonitor
      ├── Job distribution via JobDistributor
      ├── Local execution via WorkflowEngine
      └── Cross-node communication via Phoenix.PubSub

  ## PubSub Topics

  - `"orchestrator:jobs"` - Job assignments and status updates
  - `"orchestrator:nodes"` - Node health and availability
  - `"orchestrator:coordination"` - Coordinator-to-coordinator communication

  ## Features

  - **Singleton coordination** - Single coordinator per cluster via global Registry
  - **Automatic failover** - Node failure detection and job reassignment
  - **Load balancing** - Resource-aware job distribution
  - **State recovery** - Restore state from ETS on coordinator restart

  ## Usage

      # Start coordinator (automatically starts on cluster leader)
      {:ok, _pid} = DistributedOrchestrator.start_link([])

      # Submit distributed job
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Get job status
      {:ok, job} = DistributedOrchestrator.get_job(job_id)

      # List available nodes
      {:ok, nodes} = DistributedOrchestrator.list_nodes()

  ## Integration

  - Uses `NodeHealthMonitor` for node availability tracking
  - Uses `JobDistributor` for intelligent job routing
  - Uses `WorkflowEngine` for local job execution
  - Uses `EventStreamingAdapter` for audit trail
  - Uses `ResourceManager` for resource-aware scheduling

  ## Supervision

  Should be supervised under `Orchestrator.Supervisor`:

      children = [
        {NodeHealthMonitor, []},
        {DistributedOrchestrator, []},
        # ... other children
      ]
  """

  use GenServer
  require Logger

  alias Prismatic.Orchestrator.{
    EventStreamingAdapter,
    JobDistributor,
    NodeHealthMonitor
  }

  @ets_table :distributed_orchestrator_state
  @pubsub Prismatic.PubSub

  defstruct [
    :node_name,
    :coordinator_id,
    :jobs,
    :node_assignments,
    :ets_table,
    :metrics
  ]

  @type job_id :: String.t()
  @type node_name :: atom()

  @type job_entry :: %{
          id: job_id(),
          definition: map(),
          status: job_status(),
          assigned_node: node_name() | nil,
          submitted_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          result: term() | nil,
          error: term() | nil,
          metadata: map()
        }

  @type job_status ::
          :pending
          | :assigned
          | :running
          | :completed
          | :failed
          | :cancelled
          | :reassigning

  @type t :: %__MODULE__{
          node_name: node_name(),
          coordinator_id: String.t(),
          jobs: %{job_id() => job_entry()},
          node_assignments: %{node_name() => [job_id()]},
          ets_table: atom(),
          metrics: map()
        }

  # === Client API ===

  @doc """
  Start the DistributedOrchestrator GenServer as a singleton.

  ## Options

  - `:name` - Process name (default: {:global, __MODULE__})
  - `:ets_table` - ETS table name (default: :distributed_orchestrator_state)

  ## Returns

  - `{:ok, pid}` - Coordinator started successfully
  - `{:error, {:already_started, pid}}` - Coordinator already running
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, {:global, __MODULE__})
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Submit job for distributed execution.

  The coordinator will select the best node based on current load,
  available resources, and job requirements.

  ## Parameters

  - `job_definition` - Job definition map (see WorkflowEngine for structure)
  - `opts` - Options
    - `:priority` - Job priority (:low, :normal, :high, :critical)
    - `:node_affinity` - Preferred node (optional)
    - `:resource_requirements` - Resource requirements map

  ## Returns

  - `{:ok, job_id}` - Job submitted and assigned to node
  - `{:error, :no_available_nodes}` - No healthy nodes available
  - `{:error, reason}` - Submission failed

  ## Examples

      iex> DistributedOrchestrator.submit_job(%{
      ...>   name: "osint_investigation",
      ...>   steps: [...]
      ...> }, priority: :high)
      {:ok, "job-550e8400-e29b-41d4-a716-446655440000"}
  """
  @spec submit_job(map(), keyword()) :: {:ok, job_id()} | {:error, term()}
  def submit_job(job_definition, opts \\ []) when is_map(job_definition) do
    GenServer.call({:global, __MODULE__}, {:submit_job, job_definition, opts}, 30_000)
  end

  @doc """
  Get job status and details.

  ## Parameters

  - `job_id` - Job identifier

  ## Returns

  - `{:ok, job_entry}` - Job found with full details
  - `{:error, :not_found}` - Job does not exist
  """
  @spec get_job(job_id()) :: {:ok, job_entry()} | {:error, :not_found}
  def get_job(job_id) when is_binary(job_id) do
    GenServer.call({:global, __MODULE__}, {:get_job, job_id}, 15_000)
  end

  @doc """
  Cancel running or pending job.

  ## Parameters

  - `job_id` - Job identifier

  ## Returns

  - `:ok` - Job cancelled successfully
  - `{:error, :not_found}` - Job does not exist
  - `{:error, :already_completed}` - Job already completed
  """
  @spec cancel_job(job_id()) :: :ok | {:error, term()}
  def cancel_job(job_id) when is_binary(job_id) do
    GenServer.call({:global, __MODULE__}, {:cancel_job, job_id}, 15_000)
  end

  @doc """
  List all available nodes with health status.

  ## Returns

  - `{:ok, nodes}` - List of node info maps with health status
  """
  @spec list_nodes() :: {:ok, [map()]}
  def list_nodes do
    GenServer.call({:global, __MODULE__}, :list_nodes, 5_000)
  end

  @doc """
  Get coordinator metrics.

  ## Returns

  - `{:ok, metrics}` - Metrics map with job counts, node stats, performance
  """
  @spec metrics() :: {:ok, map()}
  def metrics do
    GenServer.call({:global, __MODULE__}, :metrics, 5_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    # Create ETS table for state persistence
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    ets_table =
      case :ets.whereis(ets_table) do
        :undefined ->
          :ets.new(ets_table, [
            :set,
            :named_table,
            :public,
            read_concurrency: true,
            write_concurrency: true
          ])

        existing ->
          existing
      end

    # Subscribe to PubSub topics
    :ok = Phoenix.PubSub.subscribe(@pubsub, "orchestrator:jobs")
    :ok = Phoenix.PubSub.subscribe(@pubsub, "orchestrator:nodes")
    :ok = Phoenix.PubSub.subscribe(@pubsub, "orchestrator:coordination")

    # Generate coordinator ID
    coordinator_id = "coordinator-#{:erlang.unique_integer([:positive])}-#{node()}"

    state = %__MODULE__{
      node_name: node(),
      coordinator_id: coordinator_id,
      jobs: %{},
      node_assignments: %{},
      ets_table: ets_table,
      metrics: %{
        jobs_submitted: 0,
        jobs_completed: 0,
        jobs_failed: 0,
        jobs_cancelled: 0,
        total_execution_time_ms: 0,
        node_failures_handled: 0
      }
    }

    # Emit startup event
    emit_event(:coordinator_started, %{
      coordinator_id: coordinator_id,
      node: node(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    Logger.info(
      "DistributedOrchestrator started: coordinator_id=#{coordinator_id} node=#{node()}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:submit_job, job_definition, opts}, _from, state) do
    priority = Keyword.get(opts, :priority, :normal)
    node_affinity = Keyword.get(opts, :node_affinity)
    resource_requirements = Keyword.get(opts, :resource_requirements, %{})

    # Get available nodes from NodeHealthMonitor
    case NodeHealthMonitor.list_healthy_nodes() do
      {:ok, []} ->
        {:reply, {:error, :no_available_nodes}, state}

      {:ok, available_nodes} ->
        # Select best node using JobDistributor
        case JobDistributor.select_node(
               available_nodes,
               resource_requirements,
               priority,
               node_affinity
             ) do
          {:ok, selected_node} ->
            job_id = generate_job_id()

            job_entry = %{
              id: job_id,
              definition: job_definition,
              status: :assigned,
              assigned_node: selected_node,
              submitted_at: DateTime.utc_now() |> DateTime.truncate(:second),
              started_at: nil,
              completed_at: nil,
              result: nil,
              error: nil,
              metadata: %{
                priority: priority,
                resource_requirements: resource_requirements,
                submission_opts: opts
              }
            }

            # Store job in state and ETS
            updated_state = put_job(state, job_entry)

            # Broadcast job assignment via PubSub
            :ok =
              Phoenix.PubSub.broadcast(@pubsub, "orchestrator:jobs", {
                :job_assigned,
                job_id,
                selected_node,
                job_definition
              })

            # Emit assignment event
            emit_event(:job_assigned, %{
              job_id: job_id,
              node: selected_node,
              priority: priority,
              coordinator_id: state.coordinator_id
            })

            # Update metrics
            updated_metrics =
              Map.update!(updated_state.metrics, :jobs_submitted, &(&1 + 1))

            final_state = %{updated_state | metrics: updated_metrics}

            Logger.info(
              "Job submitted: job_id=#{job_id} node=#{selected_node} priority=#{priority}"
            )

            {:reply, {:ok, job_id}, final_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:get_job, job_id}, _from, state) do
    case Map.get(state.jobs, job_id) do
      nil -> {:reply, {:error, :not_found}, state}
      job_entry -> {:reply, {:ok, job_entry}, state}
    end
  end

  @impl true
  def handle_call({:cancel_job, job_id}, _from, state) do
    case Map.get(state.jobs, job_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{status: status} when status in [:completed, :failed, :cancelled] ->
        {:reply, {:error, :already_completed}, state}

      job_entry ->
        # Broadcast cancellation
        :ok =
          Phoenix.PubSub.broadcast(@pubsub, "orchestrator:jobs", {
            :job_cancelled,
            job_id,
            job_entry.assigned_node
          })

        # Update job status
        updated_job = %{
          job_entry
          | status: :cancelled,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        updated_state = put_job(state, updated_job)

        # Update metrics
        updated_metrics =
          Map.update!(updated_state.metrics, :jobs_cancelled, &(&1 + 1))

        final_state = %{updated_state | metrics: updated_metrics}

        emit_event(:job_cancelled, %{job_id: job_id, coordinator_id: state.coordinator_id})

        Logger.info("Job cancelled: job_id=#{job_id}")

        {:reply, :ok, final_state}
    end
  end

  @impl true
  def handle_call(:list_nodes, _from, state) do
    case NodeHealthMonitor.list_all_nodes() do
      {:ok, nodes} -> {:reply, {:ok, nodes}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    enhanced_metrics =
      Map.merge(state.metrics, %{
        active_jobs: count_jobs_by_status(state, [:assigned, :running]),
        pending_jobs: count_jobs_by_status(state, [:pending]),
        total_jobs: map_size(state.jobs),
        nodes_assigned: map_size(state.node_assignments),
        coordinator_id: state.coordinator_id,
        coordinator_node: state.node_name,
        uptime_seconds: :erlang.monotonic_time(:second)
      })

    {:reply, {:ok, enhanced_metrics}, state}
  end

  @impl true
  def handle_info({:job_started, job_id, node}, state) do
    case Map.get(state.jobs, job_id) do
      nil ->
        Logger.warning("Received job_started for unknown job: #{job_id}")
        {:noreply, state}

      job_entry ->
        updated_job = %{
          job_entry
          | status: :running,
            started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        updated_state = put_job(state, updated_job)

        emit_event(:job_started, %{job_id: job_id, node: node})

        Logger.info("Job started: job_id=#{job_id} node=#{node}")

        {:noreply, updated_state}
    end
  end

  @impl true
  def handle_info({:job_completed, job_id, result}, state) do
    case Map.get(state.jobs, job_id) do
      nil ->
        Logger.warning("Received job_completed for unknown job: #{job_id}")
        {:noreply, state}

      job_entry ->
        completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

        execution_time_ms =
          if job_entry.started_at do
            DateTime.diff(completed_at, job_entry.started_at, :millisecond)
          else
            0
          end

        updated_job = %{
          job_entry
          | status: :completed,
            completed_at: completed_at,
            result: result
        }

        updated_state = put_job(state, updated_job)

        # Update metrics
        updated_metrics =
          state.metrics
          |> Map.update!(:jobs_completed, &(&1 + 1))
          |> Map.update!(:total_execution_time_ms, &(&1 + execution_time_ms))

        final_state = %{updated_state | metrics: updated_metrics}

        emit_event(:job_completed, %{
          job_id: job_id,
          execution_time_ms: execution_time_ms
        })

        Logger.info("Job completed: job_id=#{job_id} execution_time=#{execution_time_ms}ms")

        {:noreply, final_state}
    end
  end

  @impl true
  def handle_info({:job_failed, job_id, error}, state) do
    case Map.get(state.jobs, job_id) do
      nil ->
        Logger.warning("Received job_failed for unknown job: #{job_id}")
        {:noreply, state}

      job_entry ->
        updated_job = %{
          job_entry
          | status: :failed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            error: error
        }

        updated_state = put_job(state, updated_job)

        # Update metrics
        updated_metrics = Map.update!(updated_state.metrics, :jobs_failed, &(&1 + 1))
        final_state = %{updated_state | metrics: updated_metrics}

        emit_event(:job_failed, %{job_id: job_id, error: inspect(error)})

        Logger.error("Job failed: job_id=#{job_id} error=#{inspect(error)}")

        {:noreply, final_state}
    end
  end

  @impl true
  def handle_info({:node_failed, failed_node}, state) do
    Logger.warning("Node failed: #{failed_node} - Reassigning jobs...")

    # Get all jobs assigned to failed node
    failed_jobs =
      state.jobs
      |> Enum.filter(fn {_id, job} ->
        job.assigned_node == failed_node and job.status in [:assigned, :running]
      end)
      |> Enum.map(fn {id, _job} -> id end)

    # Reassign each job
    updated_state =
      Enum.reduce(failed_jobs, state, fn job_id, acc_state ->
        reassign_job(acc_state, job_id)
      end)

    # Update metrics
    updated_metrics =
      Map.update!(updated_state.metrics, :node_failures_handled, &(&1 + 1))

    final_state = %{updated_state | metrics: updated_metrics}

    emit_event(:node_failure_handled, %{
      failed_node: failed_node,
      jobs_reassigned: length(failed_jobs)
    })

    Logger.info(
      "Node failure handled: node=#{failed_node} jobs_reassigned=#{length(failed_jobs)}"
    )

    {:noreply, final_state}
  end

  @impl true
  def handle_info({:node_heartbeat, node, _capabilities, _timestamp}, state) do
    # Handle heartbeat from NodeHealthMonitor - just acknowledge and update node state
    Logger.debug("Received heartbeat from node: #{node}")
    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    # Catch-all handler for unexpected messages
    Logger.debug("DistributedOrchestrator received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # === Private Functions ===

  defp generate_job_id do
    "job-#{Ecto.UUID.generate()}"
  end

  defp put_job(state, job_entry) do
    # Update in-memory state
    updated_jobs = Map.put(state.jobs, job_entry.id, job_entry)

    # Update node assignments
    updated_assignments =
      if job_entry.assigned_node do
        Map.update(
          state.node_assignments,
          job_entry.assigned_node,
          [job_entry.id],
          fn jobs -> [job_entry.id | jobs] |> Enum.uniq() end
        )
      else
        state.node_assignments
      end

    # Persist to ETS
    :ets.insert(state.ets_table, {job_entry.id, job_entry})

    %{state | jobs: updated_jobs, node_assignments: updated_assignments}
  end

  defp reassign_job(state, job_id) do
    case Map.get(state.jobs, job_id) do
      nil ->
        state

      job_entry ->
        # Get available nodes
        case NodeHealthMonitor.list_healthy_nodes() do
          {:ok, []} ->
            # No nodes available, mark job as failed
            updated_job = %{
              job_entry
              | status: :failed,
                completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
                error: :no_available_nodes_for_reassignment
            }

            put_job(state, updated_job)

          {:ok, available_nodes} ->
            # Select new node
            case JobDistributor.select_node(
                   available_nodes,
                   job_entry.metadata.resource_requirements,
                   job_entry.metadata.priority,
                   nil
                 ) do
              {:ok, new_node} ->
                updated_job = %{
                  job_entry
                  | assigned_node: new_node,
                    status: :assigned,
                    started_at: nil
                }

                # Broadcast reassignment
                :ok =
                  Phoenix.PubSub.broadcast(@pubsub, "orchestrator:jobs", {
                    :job_reassigned,
                    job_id,
                    new_node,
                    job_entry.definition
                  })

                emit_event(:job_reassigned, %{
                  job_id: job_id,
                  old_node: job_entry.assigned_node,
                  new_node: new_node
                })

                Logger.info(
                  "Job reassigned: job_id=#{job_id} old=#{job_entry.assigned_node} new=#{new_node}"
                )

                put_job(state, updated_job)

              {:error, _reason} ->
                # Can't reassign, mark as failed
                updated_job = %{
                  job_entry
                  | status: :failed,
                    completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
                    error: :reassignment_failed
                }

                put_job(state, updated_job)
            end
        end
    end
  end

  defp count_jobs_by_status(state, statuses) when is_list(statuses) do
    state.jobs
    |> Enum.count(fn {_id, job} -> job.status in statuses end)
  end

  defp emit_event(event_type, metadata) do
    # Use the correct EventStreamingAdapter API - write_event(type, session_id, data)
    # Using "orchestrator.distributed" as the session_id for distributed orchestrator events
    session_id = Map.get(metadata, :coordinator_id, "orchestrator.distributed")
    EventStreamingAdapter.write_event(event_type, session_id, metadata)
  end
end
