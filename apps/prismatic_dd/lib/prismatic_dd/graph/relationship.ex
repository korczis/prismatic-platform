defmodule PrismaticDd.Graph.Relationship do
  @moduledoc """
  Relationship represents a connection between two entities.

  Relationships are directional: from -> to
  Each relationship has a type and optional attributes.

  Common relationship types:
  - :owns / :owned_by - ownership (e.g., person owns company)
  - :director_of / :has_director - directorship
  - :shareholder_of / :has_shareholder - shareholding with percentage
  - :partner_with - business partnership (bidirectional conceptually)
  - :employee_of / :employs / :employed_at - employment
  - :related_to - generic relation
  - :invested_in / :has_investor - investment relationship
  """

  @type relationship_type ::
          :owns
          | :owned_by
          | :director_of
          | :has_director
          | :shareholder_of
          | :has_shareholder
          | :partner_with
          | :employee_of
          | :employs
          | :employed_at
          | :related_to
          | :invested_in
          | :has_investor
          | :founded
          | :founded_by
          | :family_of
          | :associated_with

  @type t :: %__MODULE__{
          id: String.t(),
          from_id: String.t(),
          to_id: String.t(),
          type: relationship_type(),
          attributes: map(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  defstruct [
    :id,
    :from_id,
    :to_id,
    :type,
    attributes: %{},
    metadata: %{},
    created_at: nil,
    updated_at: nil
  ]

  @doc """
  Creates a new relationship between two entities.
  """
  @spec new(String.t(), String.t(), relationship_type(), map()) :: t()
  def new(from_id, to_id, type, attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      id: generate_id(from_id, to_id, type),
      from_id: from_id,
      to_id: to_id,
      type: type,
      attributes: attrs,
      metadata: %{},
      created_at: now,
      updated_at: now
    }
  end

  @doc """
  Creates an ownership relationship.
  """
  @spec owns(String.t(), String.t(), map()) :: t()
  def owns(owner_id, owned_id, attrs \\ %{}) do
    new(owner_id, owned_id, :owns, attrs)
  end

  @doc """
  Creates a directorship relationship.
  """
  @spec director_of(String.t(), String.t(), map()) :: t()
  def director_of(person_id, company_id, attrs \\ %{}) do
    new(person_id, company_id, :director_of, attrs)
  end

  @doc """
  Creates a shareholding relationship with percentage.
  """
  @spec shareholder_of(String.t(), String.t(), float(), map()) :: t()
  def shareholder_of(person_id, company_id, percentage, attrs \\ %{}) do
    attrs = Map.put(attrs, :percentage, percentage)
    new(person_id, company_id, :shareholder_of, attrs)
  end

  @doc """
  Creates a partnership relationship.
  """
  @spec partner_with(String.t(), String.t(), map()) :: t()
  def partner_with(entity1_id, entity2_id, attrs \\ %{}) do
    new(entity1_id, entity2_id, :partner_with, attrs)
  end

  @doc """
  Creates an investment relationship.
  """
  @spec invested_in(String.t(), String.t(), map()) :: t()
  def invested_in(investor_id, investee_id, attrs \\ %{}) do
    new(investor_id, investee_id, :invested_in, attrs)
  end

  @doc """
  Returns the inverse relationship type.
  """
  @spec inverse_type(relationship_type()) :: relationship_type()
  def inverse_type(:owns), do: :owned_by
  def inverse_type(:owned_by), do: :owns
  def inverse_type(:director_of), do: :has_director
  def inverse_type(:has_director), do: :director_of
  def inverse_type(:shareholder_of), do: :has_shareholder
  def inverse_type(:has_shareholder), do: :shareholder_of
  def inverse_type(:employee_of), do: :employs
  def inverse_type(:employs), do: :employee_of
  def inverse_type(:invested_in), do: :has_investor
  def inverse_type(:has_investor), do: :invested_in
  def inverse_type(:founded), do: :founded_by
  def inverse_type(:founded_by), do: :founded
  def inverse_type(:partner_with), do: :partner_with
  def inverse_type(:related_to), do: :related_to
  def inverse_type(:family_of), do: :family_of
  def inverse_type(:associated_with), do: :associated_with

  @doc """
  Returns human-readable label for relationship type.
  """
  @spec label(relationship_type()) :: String.t()
  def label(:owns), do: "owns"
  def label(:owned_by), do: "owned by"
  def label(:director_of), do: "director of"
  def label(:has_director), do: "has director"
  def label(:shareholder_of), do: "shareholder of"
  def label(:has_shareholder), do: "has shareholder"
  def label(:partner_with), do: "partner with"
  def label(:employee_of), do: "employee of"
  def label(:employs), do: "employs"
  def label(:related_to), do: "related to"
  def label(:invested_in), do: "invested in"
  def label(:has_investor), do: "has investor"
  def label(:founded), do: "founded"
  def label(:founded_by), do: "founded by"
  def label(:family_of), do: "family of"
  def label(:associated_with), do: "associated with"

  @doc """
  Serializes relationship to map for JSON encoding.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = rel) do
    %{
      id: rel.id,
      from_id: rel.from_id,
      to_id: rel.to_id,
      type: to_string(rel.type),
      attributes: rel.attributes,
      metadata: rel.metadata,
      created_at: datetime_to_iso8601(rel.created_at),
      updated_at: datetime_to_iso8601(rel.updated_at)
    }
  end

  # Regression: DateTime.to_iso8601/1 has no clause for nil, and the
  # struct's own defaults (created_at/updated_at: nil) make a nil value
  # reachable here — Graph.Store.save/1 crashed the whole GenServer
  # (via persist_to_disk/0, which calls to_map/1 on every save) as soon
  # as a caller saved a relationship without a created_at, taking down
  # every other in-flight Graph.Store call with it. from_map/1's
  # parse_datetime/1 already treats nil as nil symmetrically.
  defp datetime_to_iso8601(nil), do: nil
  defp datetime_to_iso8601(%DateTime{} = dt), do: DateTime.to_iso8601(dt)

  @doc """
  Deserializes relationship from map.
  """
  @spec from_map(map()) :: t()
  def from_map(data) do
    %__MODULE__{
      id: get_key(data, :id),
      from_id: get_key(data, :from_id),
      to_id: get_key(data, :to_id),
      type: parse_atom(get_key(data, :type)),
      attributes: get_key(data, :attributes) || %{},
      metadata: get_key(data, :metadata) || %{},
      created_at: parse_datetime(get_key(data, :created_at)),
      updated_at: parse_datetime(get_key(data, :updated_at))
    }
  end

  # Private helpers

  defp generate_id(from_id, to_id, type) do
    hash = :crypto.hash(:md5, "#{from_id}-#{to_id}-#{type}") |> Base.encode16(case: :lower)
    "rel-#{String.slice(hash, 0, 12)}"
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  @valid_rel_types ~w(owns owned_by director_of has_director shareholder_of has_shareholder
                      partner_with employee_of employs employed_at related_to invested_in has_investor
                      founded founded_by family_of associated_with)a

  defp parse_atom(nil), do: nil
  defp parse_atom(atom) when is_atom(atom), do: atom

  defp parse_atom(str) when is_binary(str) do
    atom = String.to_existing_atom(str)

    if atom in @valid_rel_types do
      atom
    else
      raise ArgumentError, "Invalid relationship type: #{str}"
    end
  rescue
    ArgumentError ->
      reraise ArgumentError, "Invalid relationship type: #{str}", __STACKTRACE__
  end

  # Support both string and atom keys
  defp get_key(map, key) when is_atom(key) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key))
  end
end
