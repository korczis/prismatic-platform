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
  Creates a finding record from an OSINT Finding struct or a raw map.

  Handles both `PrismaticOsintCore.Schemas.Finding` structs (from Orchestrator)
  and raw maps (from Session accumulation), normalizing field access.
  """
  @spec from_osint_finding(struct() | map(), String.t()) :: Ecto.Changeset.t()
  def from_osint_finding(finding, investigation_id) do
    attrs = %{
      id: fetch_field_value(finding, :id) || Ecto.UUID.generate(),
      investigation_id: investigation_id,
      title: fetch_field_value(finding, :title) || "Untitled finding",
      snippet: fetch_field_value(finding, :snippet),
      category: normalize_category(fetch_field_value(finding, :category)),
      source_type: safe_to_string(fetch_field_value(finding, :source_type)),
      source_ref: fetch_field_value(finding, :source_ref),
      source_module: extract_source_module(finding),
      risk_level: normalize_risk_level(fetch_field_value(finding, :risk_level)),
      confidence: normalize_confidence(fetch_field_value(finding, :confidence)),
      metadata: sanitize_metadata(fetch_field_value(finding, :metadata) || %{})
    }

    changeset(%__MODULE__{}, attrs)
  end

  @spec fetch_field_value(struct() | map(), atom()) :: term()
  defp fetch_field_value(%{__struct__: _} = struct, key), do: Map.get(struct, key)
  defp fetch_field_value(map, key) when is_map(map) do
    Map.get(map, key) || Map.get(map, to_string(key))
  end

  @spec normalize_category(term()) :: String.t()
  defp normalize_category(nil), do: "activity"
  defp normalize_category(cat) when cat in @valid_categories, do: cat
  defp normalize_category(cat) when is_atom(cat) do
    str = to_string(cat)
    if str in @valid_categories, do: str, else: "activity"
  end
  defp normalize_category(cat) when is_binary(cat) do
    if cat in @valid_categories, do: cat, else: "activity"
  end
  defp normalize_category(_), do: "activity"

  @spec normalize_risk_level(term()) :: String.t()
  defp normalize_risk_level(nil), do: "low"
  defp normalize_risk_level(level) when level in @valid_risk_levels, do: level
  defp normalize_risk_level(level) when is_atom(level) do
    str = to_string(level)
    if str in @valid_risk_levels, do: str, else: "low"
  end
  defp normalize_risk_level(level) when is_binary(level) do
    if level in @valid_risk_levels, do: level, else: "low"
  end
  defp normalize_risk_level(_), do: "low"

  @spec normalize_confidence(term()) :: float()
  defp normalize_confidence(nil), do: 0.5
  defp normalize_confidence(c) when is_float(c) and c >= 0.0 and c <= 1.0, do: c
  defp normalize_confidence(c) when is_integer(c), do: min(max(c / 100.0, 0.0), 1.0)
  defp normalize_confidence(_), do: 0.5

  @spec safe_to_string(term()) :: String.t() | nil
  defp safe_to_string(nil), do: nil
  defp safe_to_string(v) when is_atom(v), do: to_string(v)
  defp safe_to_string(v) when is_binary(v), do: v
  defp safe_to_string(v), do: inspect(v)

  @spec extract_source_module(struct() | map()) :: String.t() | nil
  defp extract_source_module(finding) do
    metadata = fetch_field_value(finding, :metadata) || %{}
    source_module_name(metadata)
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
