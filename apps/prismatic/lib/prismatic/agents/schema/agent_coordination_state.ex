defmodule Prismatic.Agents.Schema.AgentCoordinationState do
  @moduledoc """
  Schema for agent coordination state - tracks multi-agent coordinated operations.

  Manages the lifecycle of complex operations requiring multiple agents working together,
  including task assignment, progress tracking, and result aggregation.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          coordination_id: binary(),
          coordinator_agent_id: binary(),
          objective: String.t(),
          strategy: String.t() | nil,
          status: String.t(),
          agent_assignments: list(map()),
          total_steps: integer() | nil,
          completed_steps: integer(),
          failed_steps: integer(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          results: map() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "agent_coordination_state" do
    field :coordination_id, :binary_id

    belongs_to :coordinator_agent, Prismatic.Agents.Schema.AgentRegistry,
      foreign_key: :coordinator_agent_id

    # Coordination details
    field :objective, :string
    # "parallel", "sequential", "adaptive"
    field :strategy, :string
    # "planning", "executing", "completed", "failed"
    field :status, :string, default: "planning"

    # Participating agents
    # [{agent_id, role, status, result}]
    field :agent_assignments, {:array, :map}, default: []

    # Progress tracking
    field :total_steps, :integer
    field :completed_steps, :integer, default: 0
    field :failed_steps, :integer, default: 0

    # Timing
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec

    # Results and context
    field :results, :map
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @valid_statuses ~w(planning executing completed failed)
  @valid_strategies ~w(parallel sequential adaptive)

  @doc """
  Changeset for creating a coordination.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(coordination, attrs) do
    coordination
    |> cast(attrs, [
      :coordination_id,
      :coordinator_agent_id,
      :objective,
      :strategy,
      :status,
      :agent_assignments,
      :total_steps,
      :completed_steps,
      :failed_steps,
      :started_at,
      :completed_at,
      :results,
      :metadata
    ])
    |> validate_required([:coordinator_agent_id, :objective])
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:strategy, @valid_strategies)
    |> validate_number(:total_steps, greater_than_or_equal_to: 1)
    |> validate_number(:completed_steps, greater_than_or_equal_to: 0)
    |> validate_number(:failed_steps, greater_than_or_equal_to: 0)
    |> put_coordination_id()
    |> foreign_key_constraint(:coordinator_agent_id)
  end

  @doc """
  Changeset for starting execution.
  """
  @spec start_execution_changeset(t()) :: Ecto.Changeset.t()
  def start_execution_changeset(coordination) do
    coordination
    |> change(
      status: "executing",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    )
  end

  @doc """
  Changeset for completing coordination successfully.
  """
  @spec complete_changeset(t(), map()) :: Ecto.Changeset.t()
  def complete_changeset(coordination, results) do
    coordination
    |> change(
      status: "completed",
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      results: results
    )
  end

  @doc """
  Changeset for marking coordination as failed.
  """
  @spec fail_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def fail_changeset(coordination, error_message) do
    coordination
    |> change(
      status: "failed",
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      results: %{error: error_message}
    )
  end

  @doc """
  Changeset for updating progress.
  """
  @spec progress_changeset(t(), integer(), integer()) :: Ecto.Changeset.t()
  def progress_changeset(coordination, completed_steps, failed_steps) do
    coordination
    |> change(
      completed_steps: completed_steps,
      failed_steps: failed_steps
    )
  end

  @doc """
  Changeset for updating agent assignment status.
  """
  @spec update_assignment_changeset(t(), binary(), String.t(), map()) :: Ecto.Changeset.t()
  def update_assignment_changeset(coordination, agent_id, status, result \\ %{}) do
    assignments = get_field(coordination, :agent_assignments) || []

    updated_assignments =
      Enum.map(assignments, fn assignment ->
        if assignment["agent_id"] == agent_id do
          Map.merge(assignment, %{
            "status" => status,
            "result" => result,
            "updated_at" => DateTime.utc_now() |> DateTime.truncate(:second)
          })
        else
          assignment
        end
      end)

    coordination
    |> change(agent_assignments: updated_assignments)
  end

  # Query helpers

  @doc """
  Query coordinations by coordinator agent.
  """
  @spec by_coordinator(binary()) :: Ecto.Query.t()
  def by_coordinator(agent_id) do
    from c in __MODULE__,
      where: c.coordinator_agent_id == ^agent_id,
      order_by: [desc: c.started_at]
  end

  @doc """
  Query coordinations by status.
  """
  @spec by_status(String.t()) :: Ecto.Query.t()
  def by_status(status) do
    from c in __MODULE__,
      where: c.status == ^status,
      order_by: [desc: c.started_at]
  end

  @doc """
  Query active coordinations (planning or executing).
  """
  @spec active_coordinations :: Ecto.Query.t()
  @spec active_coordinations() :: term()
  def active_coordinations do
    from c in __MODULE__,
      where: c.status in ["planning", "executing"],
      order_by: [asc: c.started_at]
  end

  @doc """
  Query coordinations by coordination_id.
  """
  @spec by_coordination_id(binary()) :: Ecto.Query.t()
  def by_coordination_id(coordination_id) do
    from c in __MODULE__,
      where: c.coordination_id == ^coordination_id,
      order_by: [desc: c.inserted_at]
  end

  @doc """
  Query recent coordinations.
  """
  @spec recent(integer()) :: Ecto.Query.t()
  def recent(limit \\ 50) do
    from c in __MODULE__,
      order_by: [desc: c.started_at],
      limit: ^limit
  end

  @doc """
  Query coordinations with specific agent participating.
  """
  @spec with_agent_participating(binary()) :: Ecto.Query.t()
  def with_agent_participating(agent_id) do
    from c in __MODULE__,
      where: fragment("EXISTS (
        SELECT 1 FROM jsonb_array_elements(?) AS assignment
        WHERE assignment->>'agent_id' = ?
      )", c.agent_assignments, ^agent_id),
      order_by: [desc: c.started_at]
  end

  # Private functions

  defp put_coordination_id(changeset) do
    case get_field(changeset, :coordination_id) do
      nil -> put_change(changeset, :coordination_id, Ecto.UUID.generate())
      _ -> changeset
    end
  end
end
