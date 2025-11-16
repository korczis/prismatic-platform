defmodule Prismatic.Agents.Schema.AgentRegistry do
  @moduledoc """
  Schema for agent registry - stores metadata about all agents in the system.

  Tracks agent identity, capabilities, configuration, hierarchy, and performance metrics.
  Supports efficient lookup by agent_key, type, domain, and hierarchical relationships.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          agent_key: String.t(),
          name: String.t(),
          type: atom(),
          status: atom(),
          version: String.t(),
          capabilities: map(),
          configuration: map(),
          metadata: map(),
          parent_agent_id: binary() | nil,
          hierarchy_level: integer(),
          specialization_domain: String.t() | nil,
          total_executions: integer(),
          successful_executions: integer(),
          failed_executions: integer(),
          avg_execution_time_ms: float() | nil,
          last_health_check_at: DateTime.t() | nil,
          last_execution_at: DateTime.t() | nil,
          health_score: float() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "agent_registry" do
    field :agent_key, :string
    field :name, :string

    field :type, Ecto.Enum,
      values: [
        :supreme_coordinator,
        :strategic_command,
        :tactical_command,
        :domain_specialist,
        :elite_commando,
        :tactical_squad,
        :intelligence_unit
      ]

    field :status, Ecto.Enum,
      values: [:active, :idle, :busy, :failed, :maintenance, :deprecated],
      default: :idle

    field :version, :string, default: "1.0.0"

    # Capabilities and configuration
    field :capabilities, :map, default: %{}
    field :configuration, :map, default: %{}
    field :metadata, :map, default: %{}

    # Hierarchy and relationships
    belongs_to :parent_agent, __MODULE__, foreign_key: :parent_agent_id
    has_many :child_agents, __MODULE__, foreign_key: :parent_agent_id
    field :hierarchy_level, :integer, default: 0
    field :specialization_domain, :string

    # Performance tracking
    field :total_executions, :integer, default: 0
    field :successful_executions, :integer, default: 0
    field :failed_executions, :integer, default: 0
    field :avg_execution_time_ms, :float

    # Health and monitoring
    field :last_health_check_at, :utc_datetime_usec
    field :last_execution_at, :utc_datetime_usec
    field :health_score, :float

    # Associations
    has_many :executions, Prismatic.Agents.Schema.AgentExecution, foreign_key: :agent_id

    has_many :source_relationships, Prismatic.Agents.Schema.AgentRelationship,
      foreign_key: :source_agent_id

    has_many :target_relationships, Prismatic.Agents.Schema.AgentRelationship,
      foreign_key: :target_agent_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating an agent registry entry.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(agent, attrs) do
    agent
    |> cast(attrs, [
      :agent_key,
      :name,
      :type,
      :status,
      :version,
      :capabilities,
      :configuration,
      :metadata,
      :parent_agent_id,
      :hierarchy_level,
      :specialization_domain,
      :total_executions,
      :successful_executions,
      :failed_executions,
      :avg_execution_time_ms,
      :last_health_check_at,
      :last_execution_at,
      :health_score
    ])
    |> validate_required([:agent_key, :name, :type])
    |> validate_length(:agent_key, min: 3, max: 255)
    |> validate_length(:name, min: 3, max: 255)
    |> validate_number(:hierarchy_level, greater_than_or_equal_to: 0, less_than_or_equal_to: 10)
    |> validate_number(:health_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_capabilities()
    |> unique_constraint(:agent_key)
    |> foreign_key_constraint(:parent_agent_id)
  end

  @doc """
  Changeset for updating agent status.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  def status_changeset(agent, status) do
    agent
    |> change(status: status)
    |> validate_required([:status])
  end

  @doc """
  Changeset for updating performance metrics.
  """
  @spec metrics_changeset(t(), map()) :: Ecto.Changeset.t()
  def metrics_changeset(agent, attrs) do
    agent
    |> cast(attrs, [
      :total_executions,
      :successful_executions,
      :failed_executions,
      :avg_execution_time_ms,
      :last_execution_at
    ])
    |> validate_number(:total_executions, greater_than_or_equal_to: 0)
    |> validate_number(:successful_executions, greater_than_or_equal_to: 0)
    |> validate_number(:failed_executions, greater_than_or_equal_to: 0)
  end

  @doc """
  Changeset for updating health metrics.
  """
  @spec health_changeset(t(), map()) :: Ecto.Changeset.t()
  def health_changeset(agent, attrs) do
    agent
    |> cast(attrs, [:health_score, :last_health_check_at])
    |> validate_number(:health_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  # Query helpers

  @doc """
  Query to get all active agents.
  """
  @spec active_agents :: Ecto.Query.t()
  @spec active_agents() :: term()
  def active_agents do
    from a in __MODULE__,
      where: a.status == :active
  end

  @doc """
  Query to get agents by type.
  """
  @spec by_type(atom()) :: Ecto.Query.t()
  def by_type(type) do
    from a in __MODULE__,
      where: a.type == ^type
  end

  @doc """
  Query to get agents by domain.
  """
  @spec by_domain(String.t()) :: Ecto.Query.t()
  def by_domain(domain) do
    from a in __MODULE__,
      where: a.specialization_domain == ^domain
  end

  @doc """
  Query to get agents by hierarchy level.
  """
  @spec by_hierarchy_level(integer()) :: Ecto.Query.t()
  def by_hierarchy_level(level) do
    from a in __MODULE__,
      where: a.hierarchy_level == ^level
  end

  @doc """
  Query to get child agents of a parent.
  """
  @spec children_of(binary()) :: Ecto.Query.t()
  def children_of(parent_id) do
    from a in __MODULE__,
      where: a.parent_agent_id == ^parent_id
  end

  @doc """
  Query to get agents with health score below threshold.
  """
  @spec unhealthy_agents(float()) :: Ecto.Query.t()
  def unhealthy_agents(threshold \\ 0.7) do
    from a in __MODULE__,
      where: a.health_score < ^threshold or is_nil(a.health_score),
      where: a.status != :deprecated
  end

  @doc """
  Query to search agents by name or key (fuzzy search).
  """
  @spec search(String.t()) :: Ecto.Query.t()
  def search(term) do
    search_pattern = "%#{term}%"

    from a in __MODULE__,
      where: ilike(a.name, ^search_pattern) or ilike(a.agent_key, ^search_pattern)
  end

  @doc """
  Query to get top performing agents by success rate.
  """
  @spec top_performers(integer()) :: Ecto.Query.t()
  def top_performers(limit \\ 10) do
    from a in __MODULE__,
      where: a.total_executions > 0,
      order_by: [
        desc:
          fragment("CAST(? AS FLOAT) / NULLIF(?, 0)", a.successful_executions, a.total_executions)
      ],
      limit: ^limit
  end

  # Private functions

  defp validate_capabilities(changeset) do
    case get_field(changeset, :capabilities) do
      nil ->
        changeset

      capabilities when is_map(capabilities) ->
        changeset

      _ ->
        add_error(changeset, :capabilities, "must be a map")
    end
  end
end
