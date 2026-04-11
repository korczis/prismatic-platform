defmodule Prismatic.Orchestrator.ResourceManager do
  @moduledoc """
  GenServer for resource allocation and tracking with constraint management.

  Manages CPU, memory, network bandwidth, and GPU resources for job execution
  with soft limits, hard limits, and allocation tracking.

  ## Features

  - **Resource Pooling** - Track available CPU, memory, network, GPU
  - **Allocation Management** - Reserve resources for jobs with constraints
  - **Deallocation** - Release resources when jobs complete
  - **Constraint Enforcement** - Prevent over-allocation with hard limits
  - **Resource Metrics** - Real-time utilization and availability tracking
  - **Waitlist Management** - Queue jobs waiting for resources

  ## Architecture

      ResourceManager (GenServer)
      ├── Total Resources (configured limits)
      ├── Available Resources (current availability)
      ├── Allocated Resources (job_id -> resources map)
      └── Waitlist (jobs waiting for resources)

  ## Usage

      # Start ResourceManager
      {:ok, _pid} = ResourceManager.start_link([
        cpu_cores: 8.0,
        memory_mb: 16_384,
        network_bandwidth_mbps: 1000,
        gpu_units: 2
      ])

      # Allocate resources for job
      {:ok, allocated} = ResourceManager.allocate(job_id, %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      })

      # Check available resources
      {:ok, resources} = ResourceManager.available()

      # Deallocate when job completes
      :ok = ResourceManager.deallocate(job_id)
  """

  use GenServer
  require Logger

  @default_resources %{
    cpu_cores: 8.0,
    memory_mb: 16_384,
    network_bandwidth_mbps: 1000,
    gpu_units: 2
  }

  defstruct [
    :total_resources,
    :available_resources,
    :allocated_resources,
    :waitlist
  ]

  @type resource_pool :: %{
          cpu_cores: float(),
          memory_mb: non_neg_integer(),
          network_bandwidth_mbps: non_neg_integer(),
          gpu_units: non_neg_integer()
        }

  @type t :: %__MODULE__{
          total_resources: resource_pool(),
          available_resources: resource_pool(),
          allocated_resources: %{String.t() => resource_pool()},
          waitlist: [{String.t(), resource_pool()}]
        }

  # Client API

  @doc """
  Start the ResourceManager GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:cpu_cores` - Total CPU cores (default: 8.0)
  - `:memory_mb` - Total memory in MB (default: 16_384)
  - `:network_bandwidth_mbps` - Total network bandwidth (default: 1000)
  - `:gpu_units` - Total GPU units (default: 2)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Allocate resources for a job.

  ## Parameters

  - `job_id` - Job identifier
  - `requirements` - Resource requirements map

  ## Returns

  - `{:ok, allocated_resources}` - Resources successfully allocated
  - `{:error, :insufficient_resources}` - Not enough resources available
  - `{:error, :already_allocated}` - Job already has resources allocated

  ## Examples

      iex> ResourceManager.allocate("job-123", %{
      ...>   cpu_cores: 2.0,
      ...>   memory_mb: 4096,
      ...>   network_bandwidth_mbps: 100,
      ...>   gpu_units: 0
      ...> })
      {:ok, %{cpu_cores: 2.0, memory_mb: 4096, network_bandwidth_mbps: 100, gpu_units: 0}}
  """
  @spec allocate(String.t(), resource_pool(), atom() | pid()) ::
          {:ok, resource_pool()} | {:error, :insufficient_resources | :already_allocated}
  def allocate(job_id, requirements, name \\ __MODULE__)
      when is_binary(job_id) and is_map(requirements) do
    GenServer.call(name, {:allocate, job_id, requirements}, 30_000)
  end

  @doc """
  Deallocate resources for a completed job.

  ## Parameters

  - `job_id` - Job identifier

  ## Returns

  - `:ok` - Resources deallocated successfully
  - `{:error, :not_allocated}` - No resources allocated for this job

  ## Examples

      iex> ResourceManager.deallocate("job-123")
      :ok
  """
  @spec deallocate(String.t(), atom() | pid()) :: :ok | {:error, :not_allocated}
  def deallocate(job_id, name \\ __MODULE__) when is_binary(job_id) do
    GenServer.call(name, {:deallocate, job_id}, 30_000)
  end

  @doc """
  Get currently available resources.

  ## Returns

  `{:ok, resource_pool}` with available resources.

  ## Examples

      iex> {:ok, available} = ResourceManager.available()
      iex> available.cpu_cores
      6.0
  """
  @spec available(atom() | pid()) :: {:ok, resource_pool()}
  def available(name \\ __MODULE__) do
    GenServer.call(name, :available, 30_000)
  end

  @doc """
  Get resource utilization statistics.

  ## Returns

  Map with detailed resource statistics.

  ## Examples

      iex> {:ok, stats} = ResourceManager.stats()
      iex> stats.utilization.cpu_percent
      75.0
  """
  @spec stats(atom() | pid()) :: {:ok, map()}
  def stats(name \\ __MODULE__) do
    GenServer.call(name, :stats, 30_000)
  end

  @doc """
  Check if resources can be allocated for given requirements.

  ## Parameters

  - `requirements` - Resource requirements map

  ## Returns

  `true` if resources available, `false` otherwise.

  ## Examples

      iex> ResourceManager.can_allocate?(%{cpu_cores: 2.0, memory_mb: 4096, network_bandwidth_mbps: 100, gpu_units: 0})
      true
  """
  @spec can_allocate?(resource_pool(), atom() | pid()) :: boolean()
  def can_allocate?(requirements, name \\ __MODULE__) when is_map(requirements) do
    GenServer.call(name, {:can_allocate, requirements}, 30_000)
  end

  @doc """
  Get list of jobs waiting for resources.

  ## Returns

  List of tuples `{job_id, requirements}`.

  ## Examples

      iex> {:ok, waitlist} = ResourceManager.waitlist()
      iex> length(waitlist)
      3
  """
  @spec waitlist(atom() | pid()) :: {:ok, [{String.t(), resource_pool()}]}
  def waitlist(name \\ __MODULE__) do
    GenServer.call(name, :waitlist, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    total_resources = %{
      cpu_cores: Keyword.get(opts, :cpu_cores, @default_resources.cpu_cores),
      memory_mb: Keyword.get(opts, :memory_mb, @default_resources.memory_mb),
      network_bandwidth_mbps:
        Keyword.get(
          opts,
          :network_bandwidth_mbps,
          @default_resources.network_bandwidth_mbps
        ),
      gpu_units: Keyword.get(opts, :gpu_units, @default_resources.gpu_units)
    }

    state = %__MODULE__{
      total_resources: total_resources,
      available_resources: total_resources,
      allocated_resources: %{},
      waitlist: []
    }

    Logger.info("ResourceManager initialized", total_resources: total_resources)

    {:ok, state}
  end

  @impl true
  def handle_call({:allocate, job_id, requirements}, _from, state) do
    cond do
      # Check if already allocated
      Map.has_key?(state.allocated_resources, job_id) ->
        {:reply, {:error, :already_allocated}, state}

      # Check if resources available
      can_allocate_internal?(state.available_resources, requirements) ->
        # Allocate resources
        updated_available = subtract_resources(state.available_resources, requirements)
        updated_allocated = Map.put(state.allocated_resources, job_id, requirements)

        updated_state = %{
          state
          | available_resources: updated_available,
            allocated_resources: updated_allocated
        }

        Logger.info("Resources allocated",
          job_id: job_id,
          resources: requirements,
          available: updated_available
        )

        {:reply, {:ok, requirements}, updated_state}

      # Insufficient resources - add to waitlist
      true ->
        updated_waitlist = state.waitlist ++ [{job_id, requirements}]
        updated_state = %{state | waitlist: updated_waitlist}

        Logger.debug("Job added to resource waitlist",
          job_id: job_id,
          requirements: requirements
        )

        {:reply, {:error, :insufficient_resources}, updated_state}
    end
  end

  @impl true
  def handle_call({:deallocate, job_id}, _from, state) do
    case Map.get(state.allocated_resources, job_id) do
      nil ->
        {:reply, {:error, :not_allocated}, state}

      resources ->
        # Return resources to available pool
        updated_available = add_resources(state.available_resources, resources)
        updated_allocated = Map.delete(state.allocated_resources, job_id)

        updated_state = %{
          state
          | available_resources: updated_available,
            allocated_resources: updated_allocated
        }

        Logger.info("Resources deallocated",
          job_id: job_id,
          resources: resources,
          available: updated_available
        )

        # Try to process waitlist
        final_state = process_waitlist(updated_state)

        {:reply, :ok, final_state}
    end
  end

  @impl true
  def handle_call(:available, _from, state) do
    {:reply, {:ok, state.available_resources}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = calculate_stats(state)
    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:can_allocate, requirements}, _from, state) do
    result = can_allocate_internal?(state.available_resources, requirements)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:waitlist, _from, state) do
    {:reply, {:ok, state.waitlist}, state}
  end

  # Private Helpers

  @spec can_allocate_internal?(resource_pool(), resource_pool()) :: boolean()
  defp can_allocate_internal?(available, requirements) do
    available.cpu_cores >= requirements.cpu_cores and
      available.memory_mb >= requirements.memory_mb and
      available.network_bandwidth_mbps >= requirements.network_bandwidth_mbps and
      available.gpu_units >= requirements.gpu_units
  end

  @spec subtract_resources(resource_pool(), resource_pool()) :: resource_pool()
  defp subtract_resources(available, requirements) do
    %{
      cpu_cores: available.cpu_cores - requirements.cpu_cores,
      memory_mb: available.memory_mb - requirements.memory_mb,
      network_bandwidth_mbps:
        available.network_bandwidth_mbps - requirements.network_bandwidth_mbps,
      gpu_units: available.gpu_units - requirements.gpu_units
    }
  end

  @spec add_resources(resource_pool(), resource_pool()) :: resource_pool()
  defp add_resources(available, resources) do
    %{
      cpu_cores: available.cpu_cores + resources.cpu_cores,
      memory_mb: available.memory_mb + resources.memory_mb,
      network_bandwidth_mbps: available.network_bandwidth_mbps + resources.network_bandwidth_mbps,
      gpu_units: available.gpu_units + resources.gpu_units
    }
  end

  @spec process_waitlist(t()) :: t()
  defp process_waitlist(state) do
    # Try to allocate resources for waiting jobs
    {allocated_jobs, remaining_waitlist} =
      Enum.reduce(state.waitlist, {[], []}, fn {job_id, requirements},
                                               {allocated_acc, waitlist_acc} ->
        if can_allocate_internal?(state.available_resources, requirements) do
          # Can allocate - add to allocated list
          {[{job_id, requirements} | allocated_acc], waitlist_acc}
        else
          # Cannot allocate yet - keep in waitlist
          {allocated_acc, [{job_id, requirements} | waitlist_acc]}
        end
      end)

    # Perform allocations
    final_state =
      Enum.reduce(allocated_jobs, state, fn {job_id, requirements}, acc_state ->
        updated_available = subtract_resources(acc_state.available_resources, requirements)
        updated_allocated = Map.put(acc_state.allocated_resources, job_id, requirements)

        Logger.info("Waitlist job allocated",
          job_id: job_id,
          resources: requirements
        )

        %{
          acc_state
          | available_resources: updated_available,
            allocated_resources: updated_allocated
        }
      end)

    %{final_state | waitlist: Enum.reverse(remaining_waitlist)}
  end

  @spec calculate_stats(t()) :: map()
  defp calculate_stats(state) do
    total = state.total_resources
    available = state.available_resources
    allocated_count = map_size(state.allocated_resources)
    waitlist_count = length(state.waitlist)

    utilization = %{
      cpu_percent: calculate_utilization_percent(available.cpu_cores, total.cpu_cores),
      memory_percent: calculate_utilization_percent(available.memory_mb, total.memory_mb),
      network_percent:
        calculate_utilization_percent(
          available.network_bandwidth_mbps,
          total.network_bandwidth_mbps
        ),
      gpu_percent: calculate_utilization_percent(available.gpu_units, total.gpu_units)
    }

    %{
      total_resources: total,
      available_resources: available,
      allocated_jobs_count: allocated_count,
      waitlist_count: waitlist_count,
      utilization: utilization
    }
  end

  @spec calculate_utilization_percent(number(), number()) :: float()
  defp calculate_utilization_percent(_available, 0), do: 0.0

  defp calculate_utilization_percent(available, total) do
    used = total - available
    Float.round(used / total * 100.0, 2)
  end
end
