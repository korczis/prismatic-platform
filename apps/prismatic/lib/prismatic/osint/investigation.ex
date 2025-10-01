defmodule Prismatic.OSINT.Investigation do
  @moduledoc """
  Ecto schema for OSINT investigations.

  Represents a single OSINT investigation operation with target profile,
  status tracking, and timestamps.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "osint_investigations" do
    field :investigation_id, :string
    field :target_name, :string
    field :target_location, :string
    field :investigation_type, :string
    field :status, :string, default: "pending"
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :error_message, :string
    field :metadata, :map, default: %{}

    # Associations
    has_many :commercial_register_results, Prismatic.OSINT.CzechLegal.CommercialRegisterResult
    has_many :isir_proceedings, Prismatic.OSINT.CzechLegal.ISIRProceeding
    has_many :court_cases, Prismatic.OSINT.CzechLegal.CourtCase
    has_many :enforcement_proceedings, Prismatic.OSINT.CzechLegal.EnforcementProceeding

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating a new investigation.
  """
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :investigation_id,
      :target_name,
      :target_location,
      :investigation_type,
      :status,
      :started_at,
      :metadata
    ])
    |> validate_required([:investigation_id, :target_name, :investigation_type])
    |> validate_inclusion(:investigation_type, [
      "czech_legal",
      "corporate",
      "financial",
      "comprehensive"
    ])
    |> validate_inclusion(:status, ["pending", "running", "completed", "failed", "cancelled"])
    |> unique_constraint(:investigation_id)
  end

  @doc """
  Changeset for updating investigation status.
  """
  def status_changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [:status, :completed_at, :error_message])
    |> validate_inclusion(:status, ["pending", "running", "completed", "failed", "cancelled"])
  end

  @doc """
  Mark investigation as running.
  """
  def mark_running(investigation) do
    status_changeset(investigation, %{
      status: "running",
      completed_at: nil
    })
  end

  @doc """
  Mark investigation as completed.
  """
  def mark_completed(investigation) do
    status_changeset(investigation, %{
      status: "completed",
      completed_at: DateTime.utc_now()
    })
  end

  @doc """
  Mark investigation as failed with error message.
  """
  def mark_failed(investigation, error_message) do
    status_changeset(investigation, %{
      status: "failed",
      completed_at: DateTime.utc_now(),
      error_message: error_message
    })
  end
end
