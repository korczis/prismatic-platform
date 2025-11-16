defmodule PrismaticWeb.Schemas.AgentExecution do
  @moduledoc """
  Schema for agent execution tracking - stores execution history and performance metrics.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "agent_executions" do
    field(:execution_id, :string)
    field(:agent_id, :binary_id)
    field(:task_type, :string)
    field(:status, :string)
    field(:duration_ms, :integer)
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:error_message, :string)

    # Association to agent registry
    belongs_to(:agent, PrismaticWeb.Schemas.AgentRegistry, foreign_key: :agent_id, define_field: false)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating an agent execution entry.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(execution, attrs) do
    execution
    |> cast(attrs, [
      :execution_id,
      :agent_id,
      :task_type,
      :status,
      :duration_ms,
      :started_at,
      :completed_at,
      :error_message
    ])
    |> validate_required([:execution_id, :agent_id, :task_type, :status])
    |> validate_length(:execution_id, min: 1, max: 255)
    |> validate_length(:task_type, min: 1, max: 255)
    |> validate_number(:duration_ms, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:agent_id)
  end
end
