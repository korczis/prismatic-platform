defmodule Prismatic.Agents.Schema.AgentRelationship do
  @moduledoc """
  Schema for agent relationships - tracks complex relationships between agents.

  Supports hierarchies, dependencies, coordination patterns, and other agent interactions.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          source_agent_id: binary(),
          target_agent_id: binary(),
          relationship_type: String.t(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "agent_relationships" do
    belongs_to :source_agent, Prismatic.Agents.Schema.AgentRegistry, foreign_key: :source_agent_id
    belongs_to :target_agent, Prismatic.Agents.Schema.AgentRegistry, foreign_key: :target_agent_id
    field :relationship_type, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @relationship_types ~w(
    coordinates
    supervises
    depends_on
    delegates_to
    collaborates_with
    reports_to
    manages
    assists
  )

  @doc """
  Changeset for creating or updating a relationship.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(relationship, attrs) do
    relationship
    |> cast(attrs, [:source_agent_id, :target_agent_id, :relationship_type, :metadata])
    |> validate_required([:source_agent_id, :target_agent_id, :relationship_type])
    |> validate_inclusion(:relationship_type, @relationship_types)
    |> validate_not_self_referential()
    |> unique_constraint([:source_agent_id, :target_agent_id, :relationship_type],
      name: :agent_relationships_unique_idx
    )
    |> foreign_key_constraint(:source_agent_id)
    |> foreign_key_constraint(:target_agent_id)
  end

  # Query helpers

  @doc """
  Query relationships for a source agent.
  """
  @spec from_agent(binary()) :: Ecto.Query.t()
  def from_agent(agent_id) do
    from r in __MODULE__,
      where: r.source_agent_id == ^agent_id
  end

  @doc """
  Query relationships to a target agent.
  """
  @spec to_agent(binary()) :: Ecto.Query.t()
  def to_agent(agent_id) do
    from r in __MODULE__,
      where: r.target_agent_id == ^agent_id
  end

  @doc """
  Query relationships of specific type.
  """
  @spec by_type(String.t()) :: Ecto.Query.t()
  def by_type(relationship_type) do
    from r in __MODULE__,
      where: r.relationship_type == ^relationship_type
  end

  @doc """
  Query bidirectional relationships (both directions).
  """
  @spec bidirectional(binary()) :: Ecto.Query.t()
  def bidirectional(agent_id) do
    from r in __MODULE__,
      where: r.source_agent_id == ^agent_id or r.target_agent_id == ^agent_id
  end

  # Private functions

  defp validate_not_self_referential(changeset) do
    source_id = get_field(changeset, :source_agent_id)
    target_id = get_field(changeset, :target_agent_id)

    if source_id && target_id && source_id == target_id do
      add_error(changeset, :target_agent_id, "cannot create relationship with self")
    else
      changeset
    end
  end
end
