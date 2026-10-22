defmodule PrismaticCer.Schema.VettingResult do
  @moduledoc """
  Ecto schema for persisting CER vetting results.

  Stores supplier vetting results in PostgreSQL for:
  - Audit trail and compliance reporting
  - Historical analysis
  - Persistent storage across deployments
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias PrismaticCer.Schema.VettingResult

  @primary_key {:id, :string, autogenerate: false}
  @timestamps_opts [type: :utc_datetime]

  schema "cer_vetting_results" do
    field(:ico, :string)
    field(:company_name, :string)
    field(:risk_score, :float)
    field(:risk_level, Ecto.Enum, values: [:minimal, :low, :medium, :high, :critical])
    field(:compliant, :boolean, default: true)

    # TACTICAL: Simplified to comprehensive-only but keeping existing values for backward compatibility
    field(:depth, Ecto.Enum, values: [:basic, :standard, :comprehensive], default: :comprehensive)
    field(:beneficial_owners_count, :integer, default: 0)
    field(:legal_issues_count, :integer, default: 0)
    field(:findings, {:array, :map}, default: [])
    field(:sources_checked, {:array, :string}, default: [])
    field(:metadata, :map, default: %{})
    field(:vetted_at, :utc_datetime)

    timestamps()
  end

  @type t :: %__MODULE__{
          id: String.t() | nil,
          ico: String.t() | nil,
          company_name: String.t() | nil,
          risk_score: float() | nil,
          risk_level: :minimal | :low | :medium | :high | :critical | nil,
          compliant: boolean(),
          depth: :basic | :standard | :comprehensive,
          beneficial_owners_count: integer(),
          legal_issues_count: integer(),
          findings: [map()],
          sources_checked: [String.t()],
          metadata: map(),
          vetted_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @required_fields ~w(id ico risk_score risk_level compliant vetted_at)a
  @optional_fields ~w(company_name depth beneficial_owners_count legal_issues_count findings sources_checked metadata)a

  @doc """
  Creates a changeset for a vetting result.
  """
  def changeset(vetting_result \\ %VettingResult{}, attrs) do
    vetting_result
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_format(:ico, ~r/^\d{8}$/, message: "must be 8 digits")
    |> validate_number(:risk_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Saves a vetting result to the database.
  """
  def save(attrs) do
    %VettingResult{}
    |> changeset(attrs)
    |> Prismatic.Repo.insert(on_conflict: :replace_all, conflict_target: :id)
  end

  @doc """
  Lists recent vetting results.

  ## Options
  - `:limit` - Maximum number of results (default: 20)
  - `:ico` - Filter by ICO
  """
  def list_recent(opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    ico = Keyword.get(opts, :ico)

    query =
      from(v in VettingResult,
        order_by: [desc: v.vetted_at],
        limit: ^limit
      )

    query =
      if ico do
        from(v in query, where: v.ico == ^ico)
      else
        query
      end

    Prismatic.Repo.all(query)
  end

  @doc """
  Gets a vetting result by ID.
  """
  def get(id) do
    Prismatic.Repo.get(VettingResult, id)
  end

  @doc """
  Gets the latest vetting for a specific ICO.
  """
  def get_latest_by_ico(ico) do
    from(v in VettingResult,
      where: v.ico == ^ico,
      order_by: [desc: v.vetted_at],
      limit: 1
    )
    |> Prismatic.Repo.one()
  end

  @doc """
  Converts a vetting result map (from Vetting module) to schema attrs.
  """
  def from_result(result) do
    # Extract beneficial owners and legal issues to preserve in metadata
    beneficial_owners = Map.get(result, :beneficial_owners, [])
    legal_issues = Map.get(result, :legal_issues, [])
    base_metadata = Map.get(result, :metadata, %{})

    # Preserve the data by storing it in metadata for later retrieval
    enhanced_metadata =
      Map.merge(base_metadata, %{
        "beneficial_owners" => beneficial_owners,
        "legal_issues" => legal_issues
      })

    %{
      id: result.id,
      ico: result.ico,
      company_name: Map.get(result, :company_name),
      risk_score: result.risk_score,
      risk_level: result.risk_level,
      compliant: result.compliant,
      # TACTICAL: Always use comprehensive depth regardless of source depth
      # This ensures all vetting results are marked as comprehensive per simplification
      depth: :comprehensive,
      beneficial_owners_count: length(beneficial_owners),
      legal_issues_count: length(legal_issues),
      findings: Map.get(result, :findings, []),
      sources_checked: Enum.map(Map.get(result, :sources_checked, []), &to_string/1),
      metadata: enhanced_metadata,
      vetted_at: result.vetted_at
    }
  end

  @doc """
  Converts schema to result map format.
  """
  def to_result(%VettingResult{} = v) do
    # Extract beneficial owners and legal issues from metadata or use empty lists
    beneficial_owners = extract_beneficial_owners_from_metadata(v.metadata)
    legal_issues = extract_legal_issues_from_metadata(v.metadata)

    %{
      id: v.id,
      ico: v.ico,
      company_name: v.company_name,
      risk_score: v.risk_score,
      risk_level: v.risk_level,
      compliant: v.compliant,
      depth: v.depth,
      beneficial_owners: beneficial_owners,
      beneficial_owners_count: v.beneficial_owners_count,
      legal_issues: legal_issues,
      legal_issues_count: v.legal_issues_count,
      findings: v.findings,
      sources_checked: Enum.map(v.sources_checked, &safe_to_atom/1),
      metadata: v.metadata,
      vetted_at: v.vetted_at
    }
  end

  # Extract beneficial owners from metadata where they may be stored
  # Supports multiple potential storage locations based on vetting logic
  defp extract_beneficial_owners_from_metadata(metadata) when is_map(metadata) do
    cond do
      # Check if stored directly as beneficial_owners (current format)
      Map.has_key?(metadata, "beneficial_owners") ->
        Map.get(metadata, "beneficial_owners", [])

      # Check if stored in analysis sub-map (test format)
      get_in(metadata, ["analysis", "beneficial_owners"]) ->
        case get_in(metadata, ["analysis", "beneficial_owners"]) do
          # Handle atom keys (from BeneficialOwnership.verify/2)
          %{owners: owners} when is_list(owners) -> owners
          %{beneficial_owners: owners} when is_list(owners) -> owners
          # Handle string keys (from JSON serialization)
          %{"owners" => owners} when is_list(owners) -> owners
          %{"beneficial_owners" => owners} when is_list(owners) -> owners
          # Handle direct list (legacy format)
          list when is_list(list) -> list
          _ -> []
        end

      # Check if stored at root level with different key
      Map.has_key?(metadata, "owners") ->
        Map.get(metadata, "owners", [])

      # No beneficial owners data found
      true ->
        []
    end
  end

  defp extract_beneficial_owners_from_metadata(_), do: []

  # Extract legal issues from metadata where they may be stored
  defp extract_legal_issues_from_metadata(metadata) when is_map(metadata) do
    cond do
      # Check if stored directly as legal_issues
      Map.has_key?(metadata, "legal_issues") ->
        Map.get(metadata, "legal_issues", [])

      # Check if stored in analysis sub-map
      get_in(metadata, ["analysis", "legal_issues"]) ->
        get_in(metadata, ["analysis", "legal_issues"])

      # Check if stored in risk_assessment (based on vetting logic)
      get_in(metadata, ["risk_assessment", "legal_issues"]) ->
        get_in(metadata, ["risk_assessment", "legal_issues"])

      # No legal issues data found
      true ->
        []
    end
  end

  defp extract_legal_issues_from_metadata(_), do: []

  # Safe atom conversion - converts string to atom if it exists, otherwise returns the string as-is
  # Note: We keep the string rather than creating new atoms to prevent atom table exhaustion
  # Known source names are defined as a compile-time map for efficient lookup
  @known_source_map %{
    "ares" => :ares,
    "isir" => :isir,
    "justice" => :justice,
    "court_cases" => :court_cases,
    "executors" => :executors,
    "commercial_register" => :commercial_register
  }

  defp safe_to_atom(string) when is_binary(string) do
    case String.to_existing_atom(string) do
      atom -> atom
    end
  rescue
    ArgumentError ->
      # Check if it's a known source that should be an atom
      # Otherwise keep as string to prevent memory leak from dynamic atom creation
      Map.get(@known_source_map, string, string)
  end

  defp safe_to_atom(value), do: value
end
