defmodule PrismaticWeb.Schemas.SocietyAgent do
  @moduledoc """
  Schema for Society Agents - agent membership and role assignments within societies.

  Represents the relationship between agents and societies, including roles,
  capabilities, and performance tracking.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.Society

  @type agent_role :: :leader | :specialist | :worker | :advisor | :observer | :coordinator
  @type agent_status :: :active | :inactive | :busy | :unavailable | :suspended

  @type t :: %__MODULE__{
          id: String.t(),
          society_id: String.t(),
          agent_id: String.t(),
          role: String.t(),
          status: String.t(),
          capabilities: [String.t()],
          configuration: map(),
          metadata: map(),
          tasks_completed: integer(),
          tasks_failed: integer(),
          contribution_score: Decimal.t() | nil,
          joined_at: DateTime.t(),
          last_active_at: DateTime.t() | nil,
          society: Society.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :society]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "society_agents" do
    field(:agent_id, :string)
    field(:role, :string, default: "worker")
    field(:status, :string, default: "active")
    field(:capabilities, {:array, :string}, default: [])
    field(:configuration, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Performance tracking
    field(:tasks_completed, :integer, default: 0)
    field(:tasks_failed, :integer, default: 0)
    field(:contribution_score, :decimal)
    field(:joined_at, :utc_datetime_usec)
    field(:last_active_at, :utc_datetime_usec)

    # Relationships
    belongs_to(:society, Society)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a society agent.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society_agent, attrs) do
    society_agent
    |> cast(attrs, [
      :society_id,
      :agent_id,
      :role,
      :status,
      :capabilities,
      :configuration,
      :metadata,
      :tasks_completed,
      :tasks_failed,
      :contribution_score,
      :joined_at,
      :last_active_at
    ])
    |> validate_required([:society_id, :agent_id, :role, :status, :joined_at])
    |> validate_length(:agent_id, min: 1, max: 255)
    |> validate_inclusion(:role, ["leader", "specialist", "worker", "advisor", "observer", "coordinator"])
    |> validate_inclusion(:status, ["active", "inactive", "busy", "unavailable", "suspended"])
    |> validate_capabilities()
    |> validate_configuration()
    |> validate_metadata()
    |> validate_performance_metrics()
    |> foreign_key_constraint(:society_id)
    |> unique_constraint([:society_id, :agent_id])
  end

  defp validate_capabilities(changeset) do
    validate_change(changeset, :capabilities, fn :capabilities, capabilities ->
      case capabilities do
        capabilities when is_list(capabilities) ->
          invalid_caps =
            Enum.reject(capabilities, &(is_binary(&1) and String.length(&1) > 0 and String.length(&1) <= 100))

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

  defp validate_performance_metrics(changeset) do
    changeset
    |> validate_number(:tasks_completed, greater_than_or_equal_to: 0)
    |> validate_number(:tasks_failed, greater_than_or_equal_to: 0)
    |> validate_number(:contribution_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
  end

  # Database functions

  @doc """
  Creates a new society agent.
  """
  @spec create_society_agent(term()) :: {:ok, term()} | {:error, term()}
  def create_society_agent(attrs \\ %{}) do
    attrs =
      Map.put_new(attrs, :joined_at, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))

    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing society agent.
  """
  @spec update_society_agent(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_society_agent(%__MODULE__{} = society_agent, attrs) do
    society_agent
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a society agent.
  """
  @spec delete_society_agent(term()) :: :ok | {:error, term()}
  def delete_society_agent(%__MODULE__{} = society_agent) do
    Repo.delete(society_agent)
  end

  @doc """
  Gets a society agent by ID.
  """
  def get_society_agent!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Gets a society agent by society and agent ID.
  """
  def get_society_agent_by_ids!(society_id, agent_id) do
    Repo.one!(from(sa in __MODULE__, where: sa.society_id == ^society_id and sa.agent_id == ^agent_id))
  end

  @doc """
  Lists all agents for a society.
  """
  @spec list_agents_by_society(term()) :: list()
  def list_agents_by_society(society_id) do
    Repo.all(from(sa in __MODULE__, where: sa.society_id == ^society_id))
  end

  @doc """
  Lists active agents for a society.
  """
  @spec list_active_agents_by_society(term()) :: list()
  def list_active_agents_by_society(society_id) do
    Repo.all(from(sa in __MODULE__, where: sa.society_id == ^society_id and sa.status == "active"))
  end

  @doc """
  Lists agents by role.
  """
  @spec list_agents_by_role(term(), term()) :: list()
  def list_agents_by_role(society_id, role) do
    Repo.all(from(sa in __MODULE__, where: sa.society_id == ^society_id and sa.role == ^role))
  end

  @doc """
  Lists agents with specific capabilities.
  """
  @spec list_agents_with_capabilities(term(), term()) :: list()
  def list_agents_with_capabilities(society_id, capabilities) when is_list(capabilities) do
    Repo.all(
      from(sa in __MODULE__,
        where:
          sa.society_id == ^society_id and sa.status == "active" and fragment("? && ?", sa.capabilities, ^capabilities)
      )
    )
  end

  @doc """
  Updates agent performance metrics.
  """
  @spec update_performance_metrics(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_performance_metrics(%__MODULE__{} = society_agent, metrics) do
    society_agent
    |> changeset(metrics)
    |> Repo.update()
  end

  @doc """
  Updates last active timestamp.
  """
  @spec touch_last_active(term()) :: term()
  def touch_last_active(%__MODULE__{} = society_agent) do
    society_agent
    |> changeset(%{last_active_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)})
    |> Repo.update()
  end

  @doc """
  Increments task completion count.
  """
  @spec increment_tasks_completed(term()) :: term()
  def increment_tasks_completed(%__MODULE__{} = society_agent) do
    society_agent
    |> changeset(%{
      tasks_completed: society_agent.tasks_completed + 1,
      last_active_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Increments task failure count.
  """
  @spec increment_tasks_failed(term()) :: term()
  def increment_tasks_failed(%__MODULE__{} = society_agent) do
    society_agent
    |> changeset(%{
      tasks_failed: society_agent.tasks_failed + 1,
      last_active_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
    |> Repo.update()
  end

  @doc """
  Calculates and updates contribution score based on performance.
  """
  @spec calculate_contribution_score(term()) :: term()
  def calculate_contribution_score(%__MODULE__{} = society_agent) do
    total_tasks = society_agent.tasks_completed + society_agent.tasks_failed

    score =
      if total_tasks > 0 do
        base_score = society_agent.tasks_completed / total_tasks

        # Adjust score based on total task volume (more tasks = higher confidence)
        volume_factor = min(total_tasks / 10, 1.0)
        base_score * (0.5 + 0.5 * volume_factor)
      else
        # Neutral score for new agents
        0.5
      end

    society_agent
    |> changeset(%{contribution_score: Decimal.from_float(score)})
    |> Repo.update()
  end

  @doc """
  Gets agent statistics.
  """
  @spec get_agent_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_agent_stats(%__MODULE__{} = society_agent) do
    total_tasks = society_agent.tasks_completed + society_agent.tasks_failed
    success_rate = if total_tasks > 0, do: society_agent.tasks_completed / total_tasks * 100, else: 0.0

    %{
      total_tasks: total_tasks,
      completed_tasks: society_agent.tasks_completed,
      failed_tasks: society_agent.tasks_failed,
      success_rate: Float.round(success_rate, 2),
      contribution_score: society_agent.contribution_score,
      role: society_agent.role,
      status: society_agent.status,
      capabilities: society_agent.capabilities,
      joined_at: society_agent.joined_at,
      last_active_at: society_agent.last_active_at
    }
  end

  @doc """
  Checks if agent has required capabilities.
  """
  def has_capabilities?(%__MODULE__{} = society_agent, required_capabilities) when is_list(required_capabilities) do
    agent_caps = MapSet.new(society_agent.capabilities)
    required_caps = MapSet.new(required_capabilities)

    MapSet.subset?(required_caps, agent_caps)
  end

  @doc """
  Checks if agent is available for task assignment.
  """
  def available_for_task?(%__MODULE__{} = society_agent) do
    society_agent.status in ["active", "idle"]
  end
end
