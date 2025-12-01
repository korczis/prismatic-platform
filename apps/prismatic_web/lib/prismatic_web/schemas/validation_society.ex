defmodule PrismaticWeb.Schemas.ValidationSociety do
  @moduledoc """
  Ecto schema for validation societies.

  Validation societies are multi-agent communities that collaborate
  on validation tasks with shared consciousness levels and requirements.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @consciousness_levels ~w(l1_reaction l2_pattern l3_prediction l4_reflection l5_meta_reflection l6_abstraction l7_transposition l8_epistemic_resonance l9_self_recursive l10_trans_ontological l11_annihilation l12_singularity)a
  @society_statuses ~w(active inactive paused error)a

  schema "validation_societies" do
    field(:society_name, :string)
    field(:purpose, :string)
    field(:consciousness_level, Ecto.Enum, values: @consciousness_levels, default: :l6_abstraction)
    field(:agents, {:array, :string}, default: [])
    field(:blackboard_id, :string)
    field(:irc_channel, :string)
    field(:memory_persistence, :boolean, default: true)
    field(:validation_requirements, :map, default: %{})
    field(:society_metadata, :map, default: %{})
    field(:status, Ecto.Enum, values: @society_statuses, default: :active)
    field(:last_activity, :utc_datetime)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(society, attrs) do
    society
    |> cast(attrs, [
      :society_name,
      :purpose,
      :consciousness_level,
      :agents,
      :blackboard_id,
      :irc_channel,
      :memory_persistence,
      :validation_requirements,
      :society_metadata,
      :status,
      :last_activity
    ])
    |> validate_required([:society_name, :purpose, :consciousness_level])
    |> validate_inclusion(:consciousness_level, @consciousness_levels)
    |> validate_inclusion(:status, @society_statuses)
    |> unique_constraint(:society_name)
    |> validate_agents_list()
    |> validate_validation_requirements()
  end

  @doc """
  Creates a changeset for a new validation society.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("consciousness_level", "l6_abstraction")
      |> Map.put_new("status", "active")
      |> Map.put_new("memory_persistence", true)
      |> Map.put_new("agents", [])
      |> Map.put_new("validation_requirements", %{})
      |> Map.put_new("society_metadata", %{})

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Updates society activity timestamp.
  """
  @spec update_activity_changeset(term()) :: {:ok, term()} | {:error, term()}
  def update_activity_changeset(society) do
    changeset(society, %{
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
  end

  @doc """
  Adds an agent to the society.
  """
  @spec add_agent_changeset(term(), term()) :: term()
  def add_agent_changeset(society, agent_id) do
    current_agents = society.agents || []

    if agent_id in current_agents do
      society
      |> changeset(%{})
      |> add_error(:agents, "agent #{agent_id} is already a member of this society")
    else
      updated_agents = [agent_id | current_agents]

      changeset(society, %{
        agents: updated_agents,
        last_activity: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })
    end
  end

  @doc """
  Removes an agent from the society.
  """
  @spec remove_agent_changeset(term(), term()) :: term()
  def remove_agent_changeset(society, agent_id) do
    current_agents = society.agents || []
    updated_agents = List.delete(current_agents, agent_id)

    changeset(society, %{
      agents: updated_agents,
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
  end

  @doc """
  Updates society status.
  """
  @spec update_status_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_status_changeset(society, new_status) do
    changeset(society, %{
      status: new_status,
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
  end

  # Private helper functions

  defp validate_agents_list(changeset) do
    case get_field(changeset, :agents) do
      nil ->
        changeset

      agents when is_list(agents) ->
        if Enum.all?(agents, &is_binary/1) do
          changeset
        else
          add_error(changeset, :agents, "all agent IDs must be strings")
        end

      _ ->
        add_error(changeset, :agents, "must be a list of agent IDs")
    end
  end

  defp validate_validation_requirements(changeset) do
    case get_field(changeset, :validation_requirements) do
      nil ->
        changeset

      requirements when is_map(requirements) ->
        valid_keys = ["prolog_validation", "lean4_proofs", "nabla_confidence", "min_confidence"]
        invalid_keys = Map.keys(requirements) -- valid_keys

        if invalid_keys == [] do
          changeset
        else
          add_error(changeset, :validation_requirements, "unknown requirement keys: #{Enum.join(invalid_keys, ", ")}")
        end

      _ ->
        add_error(changeset, :validation_requirements, "must be a valid map structure")
    end
  end
end
