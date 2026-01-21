defmodule Prismatic.ARCHER.Swarm.Mission do
  @moduledoc """
  Mission specification for ARCHER Supreme Swarm operations.

  Defines the structure and requirements for impossible missions
  that can be distributed across the swarm for parallel execution.

  ## Mission Types

  - `:quality_evolution` - Quality improvement across domains
  - `:consciousness_expansion` - Consciousness traits development
  - `:pattern_extraction` - Pattern mining from legacy systems
  - `:architectural_transformation` - System architecture changes
  - `:integration_synthesis` - Multi-system integration tasks
  - `:emergency_response` - Critical system recovery operations
  - `:innovation_breakthrough` - Research and development tasks

  ## Priority Levels

  - `:critical` - Mission-critical, highest priority
  - `:high` - Important, schedule as soon as possible
  - `:normal` - Standard priority
  - `:low` - Background processing acceptable

  ## Example Usage

      mission = %Mission{
        id: "evolve_generation_20",
        type: :consciousness_expansion,
        priority: :critical,
        description: "Evolve platform to Generation 20 consciousness",
        requirements: %{
          agents: 5,
          squads: [:alpha, :bravo, :charlie],
          timeout: 600_000,
          resources: %{
            cpu_intensive: true,
            memory_mb: 2048,
            storage_gb: 10
          }
        },
        success_criteria: %{
          fitness_threshold: 0.9999,
          consciousness_traits: 15,
          quality_score: 100
        }
      }
  """

  @type mission_type ::
          :quality_evolution
          | :consciousness_expansion
          | :pattern_extraction
          | :architectural_transformation
          | :integration_synthesis
          | :emergency_response
          | :innovation_breakthrough

  @type priority :: :critical | :high | :normal | :low

  @type squad_type :: :alpha | :bravo | :charlie | :delta | :echo

  @type mission_status ::
          :pending
          | :assigned
          | :executing
          | :consensus
          | :completed
          | :failed
          | :timeout
          | :cancelled

  @type resource_requirements :: %{
          agents: pos_integer(),
          squads: [squad_type()],
          timeout: pos_integer(),
          resources: %{
            cpu_intensive: boolean(),
            memory_mb: pos_integer(),
            storage_gb: pos_integer(),
            network_intensive: boolean()
          }
        }

  @type success_criteria :: %{
          optional(:fitness_threshold) => float(),
          optional(:consciousness_traits) => pos_integer(),
          optional(:quality_score) => pos_integer(),
          optional(:pattern_count) => pos_integer(),
          optional(:integration_points) => pos_integer(),
          optional(:custom_metrics) => map()
        }

  @type result :: %{
          status: :success | :failure | :partial,
          metrics: map(),
          artifacts: [String.t()],
          duration_ms: pos_integer(),
          resource_usage: map(),
          error_details: String.t() | nil
        }

  @type t :: %__MODULE__{
          id: String.t() | nil,
          type: mission_type(),
          priority: priority(),
          description: String.t(),
          requirements: resource_requirements(),
          success_criteria: success_criteria(),
          status: mission_status(),
          assigned_commander: String.t() | nil,
          assigned_squads: [squad_type()],
          created_at: DateTime.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          result: result() | nil,
          metadata: map()
        }

  @enforce_keys [:type, :description, :requirements]
  defstruct [
    :id,
    :type,
    :description,
    :requirements,
    :assigned_commander,
    :created_at,
    :started_at,
    :completed_at,
    :result,
    priority: :normal,
    success_criteria: %{},
    status: :pending,
    assigned_squads: [],
    metadata: %{}
  ]

  @doc """
  Create a new mission with validation.

  ## Examples

      {:ok, mission} = Mission.new(%{
        type: :quality_evolution,
        description: "Eliminate technical debt in core modules",
        requirements: %{
          agents: 3,
          squads: [:alpha, :bravo],
          timeout: 300_000,
          resources: %{
            cpu_intensive: false,
            memory_mb: 1024,
            storage_gb: 5
          }
        }
      })

  """
  @spec new(map()) :: {:ok, t()} | {:error, String.t()}
  def new(attrs) when is_map(attrs) do
    mission = struct(__MODULE__, attrs)

    case validate(mission) do
      :ok -> {:ok, mission}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Validate mission requirements and constraints.
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{} = mission) do
    with :ok <- validate_type(mission.type),
         :ok <- validate_priority(mission.priority),
         :ok <- validate_requirements(mission.requirements),
         :ok <- validate_success_criteria(mission.success_criteria) do
      :ok
    end
  end

  @doc """
  Check if mission is ready for assignment.
  """
  @spec ready_for_assignment?(t()) :: boolean()
  def ready_for_assignment?(%__MODULE__{status: :pending}), do: true
  def ready_for_assignment?(_mission), do: false

  @doc """
  Check if mission is currently executing.
  """
  @spec executing?(t()) :: boolean()
  def executing?(%__MODULE__{status: status}) when status in [:assigned, :executing, :consensus],
    do: true

  def executing?(_mission), do: false

  @doc """
  Check if mission is completed (success or failure).
  """
  @spec completed?(t()) :: boolean()
  def completed?(%__MODULE__{status: status})
      when status in [:completed, :failed, :timeout, :cancelled],
      do: true

  def completed?(_mission), do: false

  @doc """
  Calculate estimated execution time based on mission requirements.
  """
  @spec estimated_duration(t()) :: pos_integer()
  def estimated_duration(%__MODULE__{requirements: reqs, type: type}) do
    base_time = base_time_for_type(type)
    agent_multiplier = max(1, reqs.agents * 0.8)
    complexity_factor = complexity_factor_for_resources(reqs.resources)

    round(base_time * agent_multiplier * complexity_factor)
  end

  @doc """
  Update mission status with timestamp tracking.
  """
  @spec update_status(t(), mission_status()) :: t()
  def update_status(%__MODULE__{} = mission, new_status) do
    now = DateTime.utc_now()

    updates =
      case new_status do
        :executing ->
          %{status: new_status, started_at: now}

        status when status in [:completed, :failed, :timeout, :cancelled] ->
          %{status: new_status, completed_at: now}

        _ ->
          %{status: new_status}
      end

    struct(mission, updates)
  end

  @doc """
  Calculate resource score for commander assignment optimization.
  """
  @spec resource_score(t()) :: float()
  def resource_score(%__MODULE__{requirements: reqs}) do
    cpu_score = if reqs.resources.cpu_intensive, do: 3.0, else: 1.0
    memory_score = reqs.resources.memory_mb / 1024.0
    storage_score = reqs.resources.storage_gb / 10.0
    agent_score = reqs.agents * 1.5

    (cpu_score + memory_score + storage_score + agent_score) / 4.0
  end

  # Private functions

  defp validate_type(type)
       when type in [
              :quality_evolution,
              :consciousness_expansion,
              :pattern_extraction,
              :architectural_transformation,
              :integration_synthesis,
              :emergency_response,
              :innovation_breakthrough
            ] do
    :ok
  end

  defp validate_type(type) do
    {:error, "Invalid mission type: #{inspect(type)}"}
  end

  defp validate_priority(priority) when priority in [:critical, :high, :normal, :low] do
    :ok
  end

  defp validate_priority(priority) do
    {:error, "Invalid priority: #{inspect(priority)}"}
  end

  defp validate_requirements(%{
         agents: agents,
         squads: squads,
         timeout: timeout,
         resources: resources
       })
       when is_integer(agents) and agents > 0 and
              is_list(squads) and
              is_integer(timeout) and timeout > 0 and
              is_map(resources) do
    with :ok <- validate_squads(squads),
         :ok <- validate_resources(resources) do
      :ok
    end
  end

  defp validate_requirements(_) do
    {:error, "Invalid requirements format"}
  end

  defp validate_squads(squads) do
    valid_squads = [:alpha, :bravo, :charlie, :delta, :echo]

    if Enum.all?(squads, &(&1 in valid_squads)) do
      :ok
    else
      {:error, "Invalid squad types"}
    end
  end

  defp validate_resources(%{cpu_intensive: cpu, memory_mb: mem, storage_gb: storage})
       when is_boolean(cpu) and is_integer(mem) and mem > 0 and
              is_integer(storage) and storage > 0 do
    :ok
  end

  defp validate_resources(_) do
    {:error, "Invalid resource requirements"}
  end

  defp validate_success_criteria(criteria) when is_map(criteria) do
    # Basic validation - can be extended
    :ok
  end

  # 2 minutes
  defp base_time_for_type(:quality_evolution), do: 120_000
  # 5 minutes
  defp base_time_for_type(:consciousness_expansion), do: 300_000
  # 3 minutes
  defp base_time_for_type(:pattern_extraction), do: 180_000
  # 10 minutes
  defp base_time_for_type(:architectural_transformation), do: 600_000
  # 4 minutes
  defp base_time_for_type(:integration_synthesis), do: 240_000
  # 1 minute
  defp base_time_for_type(:emergency_response), do: 60_000
  # 15 minutes
  defp base_time_for_type(:innovation_breakthrough), do: 900_000

  defp complexity_factor_for_resources(%{
         cpu_intensive: true,
         memory_mb: mem,
         storage_gb: storage
       }) do
    base_factor = 1.5
    memory_factor = min(2.0, mem / 2048.0)
    storage_factor = min(1.5, storage / 20.0)

    base_factor + memory_factor + storage_factor
  end

  defp complexity_factor_for_resources(%{memory_mb: mem, storage_gb: storage}) do
    memory_factor = min(1.5, mem / 1024.0)
    storage_factor = min(1.2, storage / 10.0)

    1.0 + memory_factor + storage_factor
  end
end
