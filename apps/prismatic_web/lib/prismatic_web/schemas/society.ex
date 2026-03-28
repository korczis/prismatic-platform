defmodule PrismaticWeb.Schemas.Society do
  @moduledoc """
  Schema for Societies - core society definitions with metadata, configuration, and status.

  Societies represent coordinated groups of agents that work together on complex tasks,
  extending the basic LLM societies with advanced coordination capabilities.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.LlmSocieties
  alias PrismaticWeb.Schemas.SocietyAgent
  alias PrismaticWeb.Schemas.SocietyCollaboration
  alias PrismaticWeb.Schemas.SocietyExecution
  alias PrismaticWeb.Schemas.SocietyTask
  alias PrismaticWeb.Schemas.SocietyWorkflow

  @type society_type :: :osint | :threat | :compliance | :analysis | :research | :custom
  @type society_status :: :created | :active | :idle | :paused | :archived | :error

  @type t :: %__MODULE__{
          id: String.t(),
          llm_society_id: String.t() | nil,
          name: String.t(),
          type: String.t(),
          status: String.t(),
          description: String.t() | nil,
          goals: [String.t()],
          capabilities: [String.t()],
          configuration: map(),
          metadata: map(),
          total_tasks: integer(),
          completed_tasks: integer(),
          failed_tasks: integer(),
          avg_completion_time_ms: integer() | nil,
          last_active_at: DateTime.t() | nil,
          llm_society: LlmSocieties.t() | nil,
          agents: [SocietyAgent.t()],
          workflows: [SocietyWorkflow.t()],
          tasks: [SocietyTask.t()],
          executions: [SocietyExecution.t()],
          collaborations: [SocietyCollaboration.t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :llm_society, :agents, :workflows, :tasks, :executions, :collaborations]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "societies" do
    field(:name, :string)
    field(:type, :string, default: "custom")
    field(:status, :string, default: "created")
    field(:description, :string)
    field(:goals, {:array, :string}, default: [])
    field(:capabilities, {:array, :string}, default: [])
    field(:configuration, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Performance metrics
    field(:total_tasks, :integer, default: 0)
    field(:completed_tasks, :integer, default: 0)
    field(:failed_tasks, :integer, default: 0)
    field(:avg_completion_time_ms, :integer)
    field(:last_active_at, :utc_datetime_usec)

    # Relationships
    belongs_to(:llm_society, LlmSocieties)
    has_many(:agents, SocietyAgent, foreign_key: :society_id)
    has_many(:workflows, SocietyWorkflow, foreign_key: :society_id)
    has_many(:tasks, SocietyTask, foreign_key: :society_id)
    has_many(:executions, SocietyExecution, foreign_key: :society_id)
    has_many(:collaborations, SocietyCollaboration, foreign_key: :society_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a society.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society, attrs) do
    society
    |> cast(attrs, [
      :llm_society_id,
      :name,
      :type,
      :status,
      :description,
      :goals,
      :capabilities,
      :configuration,
      :metadata,
      :total_tasks,
      :completed_tasks,
      :failed_tasks,
      :avg_completion_time_ms,
      :last_active_at
    ])
    |> validate_required([:name, :type, :status])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 2000)
    |> validate_inclusion(:type, ["osint", "threat", "compliance", "analysis", "research", "custom"])
    |> validate_inclusion(:status, ["created", "active", "idle", "paused", "archived", "error"])
    |> validate_goals()
    |> validate_capabilities()
    |> validate_configuration()
    |> validate_metadata()
    |> validate_metrics()
    |> foreign_key_constraint(:llm_society_id)
    |> unique_constraint(:name)
  end

  defp validate_goals(changeset) do
    validate_change(changeset, :goals, fn :goals, goals ->
      case goals do
        goals when is_list(goals) ->
          invalid_goals = Enum.reject(goals, &(is_binary(&1) and &1 != "" and String.length(&1) <= 200))
          if Enum.empty?(invalid_goals), do: [], else: [goals: "contains invalid goals"]

        _ ->
          [goals: "must be a list"]
      end
    end)
  end

  defp validate_capabilities(changeset) do
    validate_change(changeset, :capabilities, fn :capabilities, capabilities ->
      case capabilities do
        capabilities when is_list(capabilities) ->
          invalid_caps =
            Enum.reject(capabilities, &(is_binary(&1) and &1 != "" and String.length(&1) <= 100))

          if Enum.empty?(invalid_caps), do: [], else: [capabilities: "contains invalid capabilities"]

        _ ->
          [capabilities: "must be a list"]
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

  defp validate_metrics(changeset) do
    changeset
    |> validate_number(:total_tasks, greater_than_or_equal_to: 0)
    |> validate_number(:completed_tasks, greater_than_or_equal_to: 0)
    |> validate_number(:failed_tasks, greater_than_or_equal_to: 0)
    |> validate_number(:avg_completion_time_ms, greater_than_or_equal_to: 0)
    |> validate_task_consistency()
  end

  defp validate_task_consistency(changeset) do
    total = get_field(changeset, :total_tasks) || 0
    completed = get_field(changeset, :completed_tasks) || 0
    failed = get_field(changeset, :failed_tasks) || 0

    if completed + failed > total do
      add_error(changeset, :total_tasks, "must be greater than or equal to completed + failed tasks")
    else
      changeset
    end
  end

  # Database functions

  @doc """
  Creates a new society.
  """
  @spec create_society(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create_society(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing society.
  """
  @spec update_society(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_society(%__MODULE__{} = society, attrs) do
    society
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a society.
  """
  @spec delete_society(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def delete_society(%__MODULE__{} = society) do
    Repo.delete(society)
  end

  @doc """
  Gets a society by ID.
  """
  @spec get_society!(String.t()) :: t()
  def get_society!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Gets a society by ID with preloaded associations.
  """
  @spec get_society_with_associations!(String.t()) :: t()
  def get_society_with_associations!(id) do
    __MODULE__
    |> Repo.get!(id)
    |> Repo.preload([:llm_society, :agents, :workflows, :tasks, :executions, :collaborations])
  end

  @doc """
  Lists all societies.
  """
  @spec list_societies() :: [t()]
  def list_societies do
    Repo.all(from(s in __MODULE__, limit: 1_000))
  end

  @doc """
  Lists societies by status.
  """
  @spec list_societies_by_status(String.t()) :: [t()]
  def list_societies_by_status(status) do
    Repo.all(from(s in __MODULE__, where: s.status == ^status, limit: 1_000))
  end

  @doc """
  Lists societies by type.
  """
  @spec list_societies_by_type(String.t()) :: [t()]
  def list_societies_by_type(type) do
    Repo.all(from(s in __MODULE__, where: s.type == ^type, limit: 1_000))
  end

  @doc """
  Lists active societies (not archived or error status).
  """
  @spec list_active_societies() :: [t()]
  def list_active_societies do
    Repo.all(from(s in __MODULE__, where: s.status in ["created", "active", "idle", "paused"], limit: 1_000))
  end

  @doc """
  Updates society metrics.
  """
  @spec update_metrics(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update_metrics(%__MODULE__{} = society, metrics) do
    society
    |> changeset(metrics)
    |> Repo.update()
  end

  @doc """
  Updates last active timestamp.
  """
  @spec touch_last_active(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def touch_last_active(%__MODULE__{} = society) do
    society
    |> changeset(%{last_active_at: DateTime.truncate(DateTime.utc_now(), :second)})
    |> Repo.update()
  end

  @doc """
  Searches societies by name or description.
  """
  @spec search_societies(String.t()) :: [t()]
  def search_societies(query) when is_binary(query) do
    search_term = "%#{query}%"

    Repo.all(
      from(s in __MODULE__, where: ilike(s.name, ^search_term) or ilike(s.description, ^search_term), limit: 1_000)
    )
  end

  @doc """
  Gets society statistics.
  """
  @spec get_society_stats(t()) :: map()
  def get_society_stats(%__MODULE__{} = society) do
    %{
      total_tasks: society.total_tasks,
      completed_tasks: society.completed_tasks,
      failed_tasks: society.failed_tasks,
      success_rate: calculate_success_rate(society),
      avg_completion_time_ms: society.avg_completion_time_ms,
      agent_count: count_active_agents(society.id),
      workflow_count: count_workflows(society.id),
      active_executions: count_active_executions(society.id)
    }
  end

  defp calculate_success_rate(%{total_tasks: 0}), do: 0.0

  defp calculate_success_rate(%{total_tasks: total, completed_tasks: completed}) do
    Float.round(completed / total * 100, 2)
  end

  defp count_active_agents(society_id) do
    Repo.aggregate(from(a in SocietyAgent, where: a.society_id == ^society_id and a.status == "active"), :count)
  end

  defp count_workflows(society_id) do
    Repo.aggregate(from(w in SocietyWorkflow, where: w.society_id == ^society_id and w.status == "active"), :count)
  end

  defp count_active_executions(society_id) do
    Repo.aggregate(
      from(e in SocietyExecution,
        where: e.society_id == ^society_id and e.status in ["pending", "initializing", "running", "paused"]
      ),
      :count
    )
  end
end
