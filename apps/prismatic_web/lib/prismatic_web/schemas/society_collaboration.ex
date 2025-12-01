defmodule PrismaticWeb.Schemas.SocietyCollaboration do
  @moduledoc """
  Schema for Society Collaborations - agent collaboration tracking and shared memory management.

  Represents collaborative activities between agents within a society, including
  shared context, communication logs, and decision-making processes.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.Society
  alias PrismaticWeb.Schemas.SocietyExecution
  alias PrismaticWeb.Schemas.SocietyTask

  @type collaboration_type ::
          :task_sharing | :knowledge_sharing | :decision_making | :consensus_building | :peer_review | :mentoring
  @type collaboration_status :: :active | :paused | :completed | :failed | :cancelled

  @type t :: %__MODULE__{
          id: String.t(),
          society_id: String.t(),
          execution_id: String.t() | nil,
          task_id: String.t() | nil,
          collaboration_type: String.t(),
          status: String.t(),
          participants: [String.t()],
          coordinator_agent: String.t() | nil,
          shared_context: map(),
          shared_memory: map(),
          communication_log: [map()],
          decisions: [map()],
          configuration: map(),
          metadata: map(),
          interaction_count: integer(),
          decision_count: integer(),
          consensus_score: Decimal.t() | nil,
          efficiency_score: Decimal.t() | nil,
          started_at: DateTime.t(),
          ended_at: DateTime.t() | nil,
          last_interaction_at: DateTime.t() | nil,
          society: Society.t() | nil,
          execution: SocietyExecution.t() | nil,
          task: SocietyTask.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :society, :execution, :task]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "society_collaborations" do
    field(:collaboration_type, :string, default: "task_sharing")
    field(:status, :string, default: "active")
    field(:participants, {:array, :string})
    field(:coordinator_agent, :string)

    # Collaboration data and shared memory
    field(:shared_context, :map, default: %{})
    field(:shared_memory, :map, default: %{})
    field(:communication_log, {:array, :map}, default: [])
    field(:decisions, {:array, :map}, default: [])
    field(:configuration, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Performance metrics
    field(:interaction_count, :integer, default: 0)
    field(:decision_count, :integer, default: 0)
    field(:consensus_score, :decimal)
    field(:efficiency_score, :decimal)

    # Timing
    field(:started_at, :utc_datetime_usec)
    field(:ended_at, :utc_datetime_usec)
    field(:last_interaction_at, :utc_datetime_usec)

    # Relationships
    belongs_to(:society, Society)
    belongs_to(:execution, SocietyExecution)
    belongs_to(:task, SocietyTask)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a society collaboration.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society_collaboration, attrs) do
    society_collaboration
    |> cast(attrs, [
      :society_id,
      :execution_id,
      :task_id,
      :collaboration_type,
      :status,
      :participants,
      :coordinator_agent,
      :shared_context,
      :shared_memory,
      :communication_log,
      :decisions,
      :configuration,
      :metadata,
      :interaction_count,
      :decision_count,
      :consensus_score,
      :efficiency_score,
      :started_at,
      :ended_at,
      :last_interaction_at
    ])
    |> validate_required([:society_id, :collaboration_type, :status, :participants, :started_at])
    |> validate_inclusion(:collaboration_type, [
      "task_sharing",
      "knowledge_sharing",
      "decision_making",
      "consensus_building",
      "peer_review",
      "mentoring"
    ])
    |> validate_inclusion(:status, ["active", "paused", "completed", "failed", "cancelled"])
    |> validate_participants()
    |> validate_coordinator_agent()
    |> validate_shared_context()
    |> validate_shared_memory()
    |> validate_communication_log()
    |> validate_decisions()
    |> validate_configuration()
    |> validate_metadata()
    |> validate_performance_metrics()
    |> validate_timing()
    |> foreign_key_constraint(:society_id)
    |> foreign_key_constraint(:execution_id)
    |> foreign_key_constraint(:task_id)
    |> check_constraint(:participants, name: :participants_not_empty)
  end

  defp validate_participants(changeset) do
    validate_change(changeset, :participants, fn :participants, participants ->
      case participants do
        participants when is_list(participants) and length(participants) > 0 ->
          invalid_participants = Enum.reject(participants, &(is_binary(&1) and String.length(&1) > 0))
          if Enum.empty?(invalid_participants), do: [], else: [participants: "contains invalid participant IDs"]

        [] ->
          [participants: "must not be empty"]

        _ ->
          [participants: "must be a non-empty list"]
      end
    end)
  end

  defp validate_coordinator_agent(changeset) do
    validate_change(changeset, :coordinator_agent, fn :coordinator_agent, coordinator ->
      case coordinator do
        nil ->
          []

        coordinator when is_binary(coordinator) and byte_size(coordinator) > 0 ->
          participants = get_field(changeset, :participants) || []

          if coordinator in participants do
            []
          else
            [coordinator_agent: "must be one of the participants"]
          end

        _ ->
          [coordinator_agent: "must be a string"]
      end
    end)
  end

  defp validate_shared_context(changeset) do
    validate_change(changeset, :shared_context, fn :shared_context, context ->
      case context do
        %{} = _map -> []
        _ -> [shared_context: "must be a map"]
      end
    end)
  end

  defp validate_shared_memory(changeset) do
    validate_change(changeset, :shared_memory, fn :shared_memory, memory ->
      case memory do
        %{} = _map -> []
        _ -> [shared_memory: "must be a map"]
      end
    end)
  end

  defp validate_communication_log(changeset) do
    validate_change(changeset, :communication_log, fn :communication_log, log ->
      case log do
        log when is_list(log) ->
          invalid_entries = Enum.reject(log, &is_map(&1))
          if Enum.empty?(invalid_entries), do: [], else: [communication_log: "must be a list of maps"]

        _ ->
          [communication_log: "must be a list"]
      end
    end)
  end

  defp validate_decisions(changeset) do
    validate_change(changeset, :decisions, fn :decisions, decisions ->
      case decisions do
        decisions when is_list(decisions) ->
          invalid_decisions = Enum.reject(decisions, &is_map(&1))
          if Enum.empty?(invalid_decisions), do: [], else: [decisions: "must be a list of maps"]

        _ ->
          [decisions: "must be a list"]
      end
    end)
  end

  defp validate_configuration(changeset) do
    validate_change(changeset, :configuration, fn :configuration, config ->
      case config do
        %{} = _map -> []
        _ -> [configuration: "must be a map"]
      end
    end)
  end

  defp validate_metadata(changeset) do
    validate_change(changeset, :metadata, fn :metadata, metadata ->
      case metadata do
        %{} = _map -> []
        _ -> [metadata: "must be a map"]
      end
    end)
  end

  defp validate_performance_metrics(changeset) do
    changeset
    |> validate_number(:interaction_count, greater_than_or_equal_to: 0)
    |> validate_number(:decision_count, greater_than_or_equal_to: 0)
    |> validate_number(:consensus_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:efficiency_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
  end

  defp validate_timing(changeset) do
    started_at = get_field(changeset, :started_at)
    ended_at = get_field(changeset, :ended_at)
    last_interaction_at = get_field(changeset, :last_interaction_at)

    changeset
    |> validate_start_before_end(started_at, ended_at)
    |> validate_interaction_timing(started_at, last_interaction_at)
  end

  defp validate_start_before_end(changeset, nil, _), do: changeset
  defp validate_start_before_end(changeset, _, nil), do: changeset

  defp validate_start_before_end(changeset, started_at, ended_at) do
    if DateTime.after?(started_at, ended_at) do
      add_error(changeset, :ended_at, "must be after started_at")
    else
      changeset
    end
  end

  defp validate_interaction_timing(changeset, nil, _), do: changeset
  defp validate_interaction_timing(changeset, _, nil), do: changeset

  defp validate_interaction_timing(changeset, started_at, last_interaction_at) do
    if DateTime.after?(started_at, last_interaction_at) do
      add_error(changeset, :last_interaction_at, "must be after started_at")
    else
      changeset
    end
  end

  # Database functions

  @doc """
  Creates a new society collaboration.
  """
  @spec create_society_collaboration(term()) :: {:ok, term()} | {:error, term()}
  def create_society_collaboration(attrs \\ %{}) do
    attrs =
      Map.put_new(attrs, :started_at, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))

    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing society collaboration.
  """
  @spec update_society_collaboration(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_society_collaboration(%__MODULE__{} = society_collaboration, attrs) do
    society_collaboration
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a society collaboration.
  """
  @spec delete_society_collaboration(term()) :: :ok | {:error, term()}
  def delete_society_collaboration(%__MODULE__{} = society_collaboration) do
    Repo.delete(society_collaboration)
  end

  @doc """
  Gets a society collaboration by ID.
  """
  def get_society_collaboration!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Gets a society collaboration by ID with preloaded associations.
  """
  def get_society_collaboration_with_associations!(id) do
    __MODULE__
    |> Repo.get!(id)
    |> Repo.preload([:society, :execution, :task])
  end

  @doc """
  Lists all collaborations for a society.
  """
  @spec list_collaborations_by_society(term()) :: list()
  def list_collaborations_by_society(society_id) do
    from(c in __MODULE__, where: c.society_id == ^society_id)
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Lists active collaborations for a society.
  """
  @spec list_active_collaborations_by_society(term()) :: list()
  def list_active_collaborations_by_society(society_id) do
    from(c in __MODULE__, where: c.society_id == ^society_id and c.status == "active")
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Lists collaborations by type.
  """
  @spec list_collaborations_by_type(term(), term()) :: list()
  def list_collaborations_by_type(society_id, collaboration_type) do
    from(c in __MODULE__, where: c.society_id == ^society_id and c.collaboration_type == ^collaboration_type)
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Lists collaborations involving a specific agent.
  """
  @spec list_collaborations_by_participant(term(), term()) :: list()
  def list_collaborations_by_participant(society_id, agent_id) do
    from(c in __MODULE__,
      where: c.society_id == ^society_id and ^agent_id in c.participants
    )
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Lists collaborations for an execution.
  """
  @spec list_collaborations_by_execution(term()) :: list()
  def list_collaborations_by_execution(execution_id) do
    from(c in __MODULE__, where: c.execution_id == ^execution_id)
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Lists collaborations for a task.
  """
  @spec list_collaborations_by_task(term()) :: list()
  def list_collaborations_by_task(task_id) do
    from(c in __MODULE__, where: c.task_id == ^task_id)
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Adds a communication entry to the log.
  """
  @spec add_communication(term(), term()) :: term()
  def add_communication(%__MODULE__{} = collaboration, entry) do
    updated_log = collaboration.communication_log ++ [entry]

    collaboration
    |> changeset(%{
      communication_log: updated_log,
      interaction_count: collaboration.interaction_count + 1,
      last_interaction_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Adds a decision to the collaboration.
  """
  @spec add_decision(term(), term()) :: term()
  def add_decision(%__MODULE__{} = collaboration, decision) do
    updated_decisions = collaboration.decisions ++ [decision]

    collaboration
    |> changeset(%{
      decisions: updated_decisions,
      decision_count: collaboration.decision_count + 1,
      last_interaction_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Updates shared context.
  """
  @spec update_shared_context(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_shared_context(%__MODULE__{} = collaboration, context_updates) do
    updated_context = Map.merge(collaboration.shared_context, context_updates)

    collaboration
    |> changeset(%{
      shared_context: updated_context,
      last_interaction_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Updates shared memory.
  """
  @spec update_shared_memory(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_shared_memory(%__MODULE__{} = collaboration, memory_updates) do
    updated_memory = Map.merge(collaboration.shared_memory, memory_updates)

    collaboration
    |> changeset(%{
      shared_memory: updated_memory,
      last_interaction_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Ends a collaboration.
  """
  @spec end_collaboration(term(), term()) :: term()
  def end_collaboration(%__MODULE__{} = collaboration, final_status \\ "completed") do
    collaboration
    |> changeset(%{
      status: final_status,
      ended_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Calculates and updates consensus score based on decisions.
  """
  @spec calculate_consensus_score(term()) :: term()
  def calculate_consensus_score(%__MODULE__{} = collaboration) do
    score =
      if length(collaboration.decisions) > 0 do
        # Simple consensus calculation - could be enhanced with more sophisticated algorithms
        unanimous_decisions =
          Enum.count(collaboration.decisions, fn decision ->
            Map.get(decision, "unanimous", false)
          end)

        unanimous_decisions / length(collaboration.decisions)
      else
        # Neutral score for new collaborations
        0.5
      end

    collaboration
    |> changeset(%{consensus_score: Decimal.from_float(score)})
    |> Repo.update()
  end

  @doc """
  Calculates and updates efficiency score based on interactions and outcomes.
  """
  @spec calculate_efficiency_score(term()) :: term()
  def calculate_efficiency_score(%__MODULE__{} = collaboration) do
    score =
      if collaboration.interaction_count > 0 and collaboration.decision_count > 0 do
        # Simple efficiency calculation: decisions per interaction
        decision_rate = collaboration.decision_count / collaboration.interaction_count
        # Cap at 1.0
        min(decision_rate, 1.0)
      else
        # Neutral score
        0.5
      end

    collaboration
    |> changeset(%{efficiency_score: Decimal.from_float(score)})
    |> Repo.update()
  end

  @doc """
  Gets collaboration statistics.
  """
  @spec get_collaboration_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_collaboration_stats(%__MODULE__{} = collaboration) do
    duration =
      if collaboration.started_at and collaboration.ended_at do
        DateTime.diff(collaboration.ended_at, collaboration.started_at, :millisecond)
      end

    %{
      collaboration_type: collaboration.collaboration_type,
      status: collaboration.status,
      participants_count: length(collaboration.participants),
      interaction_count: collaboration.interaction_count,
      decision_count: collaboration.decision_count,
      consensus_score: collaboration.consensus_score,
      efficiency_score: collaboration.efficiency_score,
      duration_ms: duration,
      started_at: collaboration.started_at,
      ended_at: collaboration.ended_at,
      last_interaction_at: collaboration.last_interaction_at
    }
  end

  @doc """
  Checks if collaboration is active.
  """
  def active?(%__MODULE__{} = collaboration) do
    collaboration.status in ["active", "paused"]
  end

  @doc """
  Gets recent communications from the log.
  """
  @spec get_recent_communications(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_recent_communications(%__MODULE__{} = collaboration, limit \\ 10) do
    collaboration.communication_log
    |> Enum.reverse()
    |> Enum.take(limit)
  end

  @doc """
  Gets recent decisions.
  """
  @spec get_recent_decisions(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_recent_decisions(%__MODULE__{} = collaboration, limit \\ 5) do
    collaboration.decisions
    |> Enum.reverse()
    |> Enum.take(limit)
  end
end
