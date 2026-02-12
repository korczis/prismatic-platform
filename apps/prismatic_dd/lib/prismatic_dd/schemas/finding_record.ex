defmodule PrismaticDd.Schemas.FindingRecord do
  @moduledoc """
  Ecto schema for persisting DD investigation findings to PostgreSQL.

  Each finding is a discrete piece of OSINT intelligence discovered
  during an investigation session.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: false}
  @timestamps_opts [type: :utc_datetime]

  schema "dd_findings" do
    field :title, :string
    field :snippet, :string
    field :category, :string
    field :source_type, :string
    field :source_ref, :string
    field :source_module, :string
    field :risk_level, :string
    field :confidence, :float
    field :metadata, :map, default: %{}

    belongs_to :investigation, PrismaticDd.Schemas.InvestigationRecord, type: :binary_id

    timestamps()
  end

  @required_fields ~w(id investigation_id title category risk_level confidence)a
  @optional_fields ~w(snippet source_type source_ref source_module metadata)a

  @valid_categories ~w(identity legal financial reputation technical relationships activity)
  @valid_risk_levels ~w(low medium high critical)

  @doc """
  Changeset for creating a new finding record.
  """
  @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:category, @valid_categories)
    |> validate_inclusion(:risk_level, @valid_risk_levels)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:investigation_id)
  end

  @doc """
  Creates a finding record from an OSINT Finding struct.
  """
  @spec from_osint_finding(PrismaticOsintCore.Schemas.Finding.t(), String.t()) ::
          Ecto.Changeset.t()
  def from_osint_finding(finding, investigation_id) do
    attrs = %{
      id: finding.id || Ecto.UUID.generate(),
      investigation_id: investigation_id,
      title: finding.title,
      snippet: finding.snippet,
      category: to_string(finding.category),
      source_type: finding.source_type && to_string(finding.source_type),
      source_ref: finding.source_ref,
      source_module: source_module_name(finding.metadata),
      risk_level: to_string(finding.risk_level),
      confidence: finding.confidence,
      metadata: sanitize_metadata(finding.metadata)
    }

    changeset(%__MODULE__{}, attrs)
  end

  @spec source_module_name(map()) :: String.t() | nil
  defp source_module_name(%{source_module: mod}) when is_atom(mod), do: inspect(mod)
  defp source_module_name(_), do: nil

  @spec sanitize_metadata(map()) :: map()
  defp sanitize_metadata(metadata) when is_map(metadata) do
    metadata
    |> Enum.map(fn {k, v} -> {to_string(k), stringify_value(v)} end)
    |> Enum.into(%{})
  end

  defp sanitize_metadata(_), do: %{}

  @spec stringify_value(term()) :: term()
  defp stringify_value(v) when is_atom(v), do: to_string(v)
  defp stringify_value(v) when is_map(v), do: sanitize_metadata(v)
  defp stringify_value(v), do: v
end
