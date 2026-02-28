defmodule PrismaticWeb.Schemas.AgentRegistry do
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
          type: String.t(),
          status: String.t(),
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
    field(:agent_key, :string)
    field(:name, :string)
    field(:type, :string)
    field(:status, :string, default: "active")
    field(:version, :string)
    field(:capabilities, :map)
    field(:configuration, :map)
    field(:metadata, :map)
    field(:parent_agent_id, :binary_id)
    field(:hierarchy_level, :integer, default: 0)
    field(:specialization_domain, :string)
    field(:total_executions, :integer, default: 0)
    field(:successful_executions, :integer, default: 0)
    field(:failed_executions, :integer, default: 0)
    field(:avg_execution_time_ms, :float)
    field(:last_health_check_at, :utc_datetime_usec)
    field(:last_execution_at, :utc_datetime_usec)
    field(:health_score, :float, default: 1.0)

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
  Query to get top performing agents by success rate.
  """
  @spec top_performers(integer()) :: Ecto.Query.t()
  def top_performers(limit \\ 10) do
    from(a in __MODULE__,
      where: a.total_executions > 0,
      order_by: [
        desc: fragment("CAST(? AS FLOAT) / NULLIF(?, 0)", a.successful_executions, a.total_executions)
      ],
      limit: ^limit
    )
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
