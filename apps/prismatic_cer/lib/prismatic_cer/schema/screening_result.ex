defmodule PrismaticCer.Schema.ScreeningResult do
  @moduledoc """
  Ecto schema for persisting CER screening results.

  Stores employee screening results in PostgreSQL for:
  - Audit trail and compliance reporting
  - Historical analysis
  - Persistent storage across deployments
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias PrismaticCer.Schema.ScreeningResult

  @primary_key {:id, :string, autogenerate: false}
  @timestamps_opts [type: :utc_datetime]

  schema "cer_screening_results" do
    field(:name, :string)
    field(:birth_date, :date)
    field(:position, :string)
    field(:risk_score, :float)
    field(:risk_level, Ecto.Enum, values: [:minimal, :low, :medium, :high, :critical])
    field(:compliant, :boolean, default: true)
    field(:findings_count, :integer, default: 0)
    field(:findings, {:array, :map}, default: [])
    field(:sources_checked, {:array, :string}, default: [])
    field(:epistemic_score, :integer)
    field(:confidence_level, :float)
    field(:metadata, :map, default: %{})
    field(:screened_at, :utc_datetime)

    timestamps()
  end

  @type t :: %__MODULE__{
          id: String.t() | nil,
          name: String.t() | nil,
          birth_date: Date.t() | nil,
          position: String.t() | nil,
          risk_score: float() | nil,
          risk_level: :minimal | :low | :medium | :high | :critical | nil,
          compliant: boolean(),
          findings_count: integer(),
          findings: [map()],
          sources_checked: [String.t()],
          epistemic_score: integer() | nil,
          confidence_level: float() | nil,
          metadata: map(),
          screened_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @required_fields ~w(id name risk_score risk_level compliant screened_at)a
  @optional_fields ~w(birth_date position findings_count findings sources_checked epistemic_score confidence_level metadata)a

  @doc """
  Creates a changeset for a screening result.
  """
  def changeset(screening_result \\ %ScreeningResult{}, attrs) do
    screening_result
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:name, min: 2, max: 255)
    |> validate_number(:risk_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Saves a screening result to the database.
  """
  def save(attrs) do
    %ScreeningResult{}
    |> changeset(attrs)
    |> Prismatic.Repo.insert(on_conflict: :replace_all, conflict_target: :id)
  end

  @doc """
  Lists recent screening results.

  ## Options
  - `:limit` - Maximum number of results (default: 20)
  - `:name` - Filter by name (partial match)
  """
  def list_recent(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    name = Keyword.get(opts, :name)

    query =
      from(s in ScreeningResult,
        order_by: [desc: s.screened_at],
        limit: ^limit
      )

    query =
      if name do
        from(s in query, where: ilike(s.name, ^"%#{name}%"))
      else
        query
      end

    Prismatic.Repo.all(query)
  end

  @doc """
  Gets a screening result by ID.
  """
  def get(id) do
    Prismatic.Repo.get(ScreeningResult, id)
  end

  @doc """
  Gets the latest screening for a specific name.
  """
  def get_latest_by_name(name) do
    from(s in ScreeningResult,
      where: s.name == ^name,
      order_by: [desc: s.screened_at],
      limit: 1
    )
    |> Prismatic.Repo.one()
  end

  @doc """
  Converts a screening result map (from Screening module) to schema attrs.
  """
  def from_result(result) do
    %{
      id: result.id,
      name: result.name,
      birth_date: get_in(result, [:metadata, :birth_date]),
      position: get_in(result, [:metadata, :position]),
      risk_score: result.risk_score,
      risk_level: result.risk_level,
      compliant: result.compliant,
      findings_count: length(Map.get(result, :findings, [])),
      findings: Map.get(result, :findings, []),
      sources_checked: Enum.map(Map.get(result, :sources_checked, []), &to_string/1),
      epistemic_score: Map.get(result, :epistemic_score),
      confidence_level: Map.get(result, :confidence_level),
      metadata: Map.get(result, :metadata, %{}),
      screened_at: result.screened_at
    }
  end

  # Memory Safety: Known CER screening sources (whitelist)
  @known_sources %{
    "ares" => :ares,
    "isir" => :isir,
    "or" => :or,
    "infosoud" => :infosoud,
    "exekuce" => :exekuce,
    "commercial_register" => :commercial_register,
    "court_cases" => :court_cases,
    "executors" => :executors,
    "sanctions" => :sanctions,
    "pep" => :pep,
    "adverse_media" => :adverse_media,
    "watchlist" => :watchlist,
    "osint" => :osint,
    "manual" => :manual,
    "unknown" => :unknown
  }

  @doc """
  Converts schema to result map format.
  """
  def to_result(%ScreeningResult{} = s) do
    %{
      id: s.id,
      name: s.name,
      risk_score: s.risk_score,
      risk_level: s.risk_level,
      compliant: s.compliant,
      findings: s.findings,
      findings_count: s.findings_count,
      sources_checked: Enum.map(s.sources_checked, &safe_source_atom/1),
      epistemic_score: s.epistemic_score,
      confidence_level: s.confidence_level,
      metadata:
        Map.merge(s.metadata || %{}, %{
          position: s.position,
          birth_date: s.birth_date
        }),
      screened_at: s.screened_at
    }
  end

  # Memory Safety: Convert source string to atom using whitelist
  defp safe_source_atom(src) when is_binary(src) do
    normalized = String.downcase(src)
    Map.get(@known_sources, normalized, :unknown)
  end

  defp safe_source_atom(src) when is_atom(src), do: src
  defp safe_source_atom(_), do: :unknown
end
