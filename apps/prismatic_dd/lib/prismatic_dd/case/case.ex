defmodule PrismaticDd.Case do
  @moduledoc """
  Case represents a due diligence investigation.

  A case is a collection of:
  - Entities (persons, companies, etc.) being investigated
  - A subset of the relationship graph relevant to the case
  - Case-specific metadata (status, risk level, notes)
  - Documents and reports

  Cases provide scoping for investigations while entities
  and relationships remain global for cross-case analysis.
  """

  @type status :: :draft | :active | :review | :closed | :archived

  @type risk_level :: :unknown | :low | :medium | :high | :critical

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          status: status(),
          risk_level: risk_level(),
          entity_ids: [String.t()],
          tags: [String.t()],
          notes: String.t(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  defstruct [
    :id,
    :name,
    :description,
    status: :draft,
    risk_level: :unknown,
    entity_ids: [],
    tags: [],
    notes: "",
    metadata: %{},
    created_at: nil,
    updated_at: nil
  ]

  @doc """
  Creates a new case with the given name.
  """
  @spec new(String.t(), map()) :: t()
  def new(name, attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      id: generate_id(name),
      name: name,
      description: Map.get(attrs, :description, ""),
      status: Map.get(attrs, :status, :draft),
      risk_level: Map.get(attrs, :risk_level, :unknown),
      entity_ids: Map.get(attrs, :entity_ids, []),
      tags: Map.get(attrs, :tags, []),
      notes: Map.get(attrs, :notes, ""),
      metadata: Map.get(attrs, :metadata, %{}),
      created_at: now,
      updated_at: now
    }
  end

  @doc """
  Adds an entity to the case.
  """
  @spec add_entity(t(), String.t()) :: t()
  def add_entity(%__MODULE__{} = case_data, entity_id) do
    if entity_id in case_data.entity_ids do
      case_data
    else
      %{case_data | entity_ids: [entity_id | case_data.entity_ids], updated_at: now()}
    end
  end

  @doc """
  Removes an entity from the case.
  """
  @spec remove_entity(t(), String.t()) :: t()
  def remove_entity(%__MODULE__{} = case_data, entity_id) do
    %{case_data | entity_ids: List.delete(case_data.entity_ids, entity_id), updated_at: now()}
  end

  @doc """
  Updates the case status.
  """
  @spec set_status(t(), status()) :: t()
  def set_status(%__MODULE__{} = case_data, status) do
    %{case_data | status: status, updated_at: now()}
  end

  @doc """
  Updates the risk level.
  """
  @spec set_risk_level(t(), risk_level()) :: t()
  def set_risk_level(%__MODULE__{} = case_data, risk_level) do
    %{case_data | risk_level: risk_level, updated_at: now()}
  end

  @doc """
  Adds tags to the case.
  """
  @spec add_tags(t(), [String.t()]) :: t()
  def add_tags(%__MODULE__{} = case_data, tags) do
    new_tags = Enum.uniq(case_data.tags ++ tags)
    %{case_data | tags: new_tags, updated_at: now()}
  end

  @doc """
  Updates case notes.
  """
  @spec set_notes(t(), String.t()) :: t()
  def set_notes(%__MODULE__{} = case_data, notes) do
    %{case_data | notes: notes, updated_at: now()}
  end

  @doc """
  Serializes case to map for JSON encoding.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = case_data) do
    %{
      id: case_data.id,
      name: case_data.name,
      description: case_data.description,
      status: to_string(case_data.status),
      risk_level: to_string(case_data.risk_level),
      entity_ids: case_data.entity_ids,
      tags: case_data.tags,
      notes: case_data.notes,
      metadata: case_data.metadata,
      created_at: DateTime.to_iso8601(case_data.created_at),
      updated_at: DateTime.to_iso8601(case_data.updated_at)
    }
  end

  @doc """
  Deserializes case from map.
  """
  @spec from_map(map()) :: t()
  def from_map(data) do
    %__MODULE__{
      id: get_key(data, :id),
      name: get_key(data, :name),
      description: get_key(data, :description) || "",
      status: parse_status(get_key(data, :status), :draft),
      risk_level: parse_status(get_key(data, :risk_level), :unknown),
      entity_ids: get_key(data, :entity_ids) || [],
      tags: get_key(data, :tags) || [],
      notes: get_key(data, :notes) || "",
      metadata: get_key(data, :metadata) || %{},
      created_at: parse_datetime(get_key(data, :created_at)),
      updated_at: parse_datetime(get_key(data, :updated_at))
    }
  end

  @doc """
  Returns human-readable status label.
  """
  @spec status_label(status() | nil) :: String.t()
  def status_label(:draft), do: "Draft"
  def status_label(:active), do: "Active"
  def status_label(:review), do: "Under Review"
  def status_label(:closed), do: "Closed"
  def status_label(:archived), do: "Archived"
  def status_label(nil), do: "Unknown"
  def status_label(_), do: "Unknown"

  @doc """
  Returns human-readable risk level label.
  """
  @spec risk_label(risk_level() | nil) :: String.t()
  def risk_label(:unknown), do: "Unknown"
  def risk_label(:low), do: "Low"
  def risk_label(:medium), do: "Medium"
  def risk_label(:high), do: "High"
  def risk_label(:critical), do: "Critical"
  def risk_label(nil), do: "Unknown"
  def risk_label(_), do: "Unknown"

  # Private helpers

  defp generate_id(name) do
    date = Date.utc_today() |> Date.to_iso8601()

    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/, "-")
      |> String.trim("-")
      |> String.slice(0, 40)

    "#{date}-#{slug}"
  end

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp parse_datetime(nil), do: nil

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  @valid_statuses ~w(draft active review closed archived)a
  @valid_risk_levels ~w(unknown low medium high critical)a

  defp parse_status(nil, default), do: default
  defp parse_status(atom, _default) when is_atom(atom), do: atom

  defp parse_status(str, default) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in @valid_statuses or atom in @valid_risk_levels, do: atom, else: default
  rescue
    ArgumentError -> default
  end

  # Support both string and atom keys
  defp get_key(map, key) when is_atom(key) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key))
  end
end
