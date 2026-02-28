defmodule PrismaticDd.Schemas.InvestigationRecord do
  @moduledoc """
  Ecto schema for persisting DD investigation sessions to PostgreSQL.

  Maps investigation session lifecycle data for historical querying,
  audit trails, and analytics.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: false}
  @timestamps_opts [type: :utc_datetime]

  schema "dd_investigations" do
    field :target_type, :string
    field :target_query, :string
    field :target_display_name, :string
    field :target_identifiers, :map, default: %{}
    field :status, :string, default: "created"
    field :entity_id, :string
    field :case_id, :string
    field :sources_queried, :integer, default: 0
    field :successful_sources, {:array, :string}, default: []
    field :failed_sources, {:array, :string}, default: []
    field :total_findings, :integer, default: 0
    field :duration_ms, :integer
    field :error, :string
    field :metadata, :map, default: %{}
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime

    has_many :findings, PrismaticDd.Schemas.FindingRecord, foreign_key: :investigation_id

    timestamps()
  end

  @required_fields ~w(id target_type target_query target_display_name status)a
  @optional_fields ~w(
    target_identifiers entity_id case_id sources_queried
    successful_sources failed_sources total_findings duration_ms
    error metadata started_at completed_at
  )a

  @valid_statuses ~w(created running completed failed)

  @doc """
  Changeset for creating a new investigation record.
  """
  @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:target_type, ~w(company person domain ip email query))
  end

  @doc """
  Creates an investigation record from a session state.
  """
  @spec from_session_state(map()) :: Ecto.Changeset.t()
  def from_session_state(session_state) do
    attrs = %{
      id: session_state.id,
      target_type: to_string(session_state.target.type),
      target_query: session_state.target.query,
      target_display_name: session_state.target.display_name,
      target_identifiers: session_state.target.identifiers,
      status: to_string(session_state.status),
      entity_id: session_state.entity_id,
      case_id: session_state.case_id,
      sources_queried: map_size(session_state.source_progress),
      successful_sources: successful_source_names(session_state.source_progress),
      failed_sources: failed_source_names(session_state.source_progress),
      total_findings: length(session_state.findings),
      started_at: session_state.started_at,
      completed_at: session_state.completed_at,
      metadata: %{}
    }

    changeset(%__MODULE__{}, attrs)
  end

  @spec successful_source_names(map()) :: [String.t()]
  defp successful_source_names(source_progress) do
    source_progress
    |> Enum.filter(fn {_mod, status} -> status == :done end)
    |> Enum.map(fn {mod, _} -> inspect(mod) end)
  end

  @spec failed_source_names(map()) :: [String.t()]
  defp failed_source_names(source_progress) do
    source_progress
    |> Enum.filter(fn {_mod, status} -> match?({:error, _}, status) end)
    |> Enum.map(fn {mod, _} -> inspect(mod) end)
  end
end
