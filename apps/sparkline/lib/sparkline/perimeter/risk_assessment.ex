defmodule Sparkline.Perimeter.RiskAssessment do
  @moduledoc """
  Ecto schema for risk assessment persistence.

  Stores comprehensive risk assessments with factors, grades, evidence,
  and temporal trend data. Competitive with BitSight scoring model.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  @type t :: %__MODULE__{
          id: binary(),
          workspace_id: binary(),
          workspace: Workspace.t() | Ecto.Association.NotLoaded.t(),
          domain: String.t(),
          assessed_at: DateTime.t(),
          score: float(),
          level: String.t(),
          grade: String.t(),
          numeric_grade: integer(),
          factors: map(),
          evidence: list(map()),
          trend: String.t(),
          trend_data: list(map()),
          recommendations: list(String.t()),
          next_review: DateTime.t(),
          metadata: map(),
          cached_until: DateTime.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "risk_assessments" do
    field(:domain, :string)
    field(:assessed_at, :utc_datetime_usec)
    field(:score, :float)
    # minimal, low, medium, high, critical
    field(:level, :string)
    # A, B, C, D, F
    field(:grade, :string)
    # 300-900 scale
    field(:numeric_grade, :integer)
    # Detailed risk factors with scores
    field(:factors, :map)
    # Evidence chain
    field(:evidence, {:array, :map})
    # improving, stable, degrading
    field(:trend, :string)
    # Historical trend points
    field(:trend_data, {:array, :map})
    field(:recommendations, {:array, :string})
    field(:next_review, :utc_datetime_usec)
    field(:metadata, :map, default: %{})
    field(:cached_until, :utc_datetime_usec)

    belongs_to(:workspace, Workspace)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(workspace_id domain assessed_at score level grade numeric_grade)a
  @optional_fields ~w(factors evidence trend trend_data recommendations next_review metadata cached_until)a
  @valid_levels ~w(minimal low medium high critical)
  @valid_grades ~w(A B C D F)
  @valid_trends ~w(improving stable degrading)

  @doc """
  Changeset for creating or updating a risk assessment.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(assessment, attrs) do
    assessment
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:level, @valid_levels)
    |> validate_inclusion(:grade, @valid_grades)
    |> validate_inclusion(:trend, @valid_trends, allow_nil: true)
    |> validate_number(:score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:numeric_grade, greater_than_or_equal_to: 300, less_than_or_equal_to: 900)
    |> validate_domain()
    |> foreign_key_constraint(:workspace_id)
    |> unique_constraint([:workspace_id, :domain, :assessed_at],
      name: :risk_assessments_workspace_domain_timestamp_index
    )
  end

  defp validate_domain(changeset) do
    validate_change(changeset, :domain, fn :domain, domain ->
      case validate_domain_format(domain) do
        :ok -> []
        {:error, message} -> [domain: message]
      end
    end)
  end

  defp validate_domain_format(domain) when is_binary(domain) do
    cond do
      String.length(domain) < 4 -> {:error, "must be at least 4 characters"}
      String.length(domain) > 253 -> {:error, "must be at most 253 characters"}
      not String.contains?(domain, ".") -> {:error, "must contain at least one dot"}
      String.starts_with?(domain, ".") -> {:error, "cannot start with a dot"}
      String.ends_with?(domain, ".") -> {:error, "cannot end with a dot"}
      true -> :ok
    end
  end

  defp validate_domain_format(_), do: {:error, "must be a string"}

  # ============================================================================
  # Query Functions
  # ============================================================================

  @doc """
  Gets the latest assessment for a domain in a workspace.
  """
  @spec get_latest(binary(), String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_latest(workspace_id, domain) do
    query =
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id and ra.domain == ^domain,
        order_by: [desc: ra.assessed_at],
        limit: 1
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      assessment -> {:ok, assessment}
    end
  end

  @doc """
  Gets assessment history for a domain.
  """
  @spec get_history(binary(), String.t(), keyword()) :: list(t())
  def get_history(workspace_id, domain, opts \\ []) do
    limit = Keyword.get(opts, :limit, 30)
    since = Keyword.get(opts, :since)

    query =
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id and ra.domain == ^domain,
        order_by: [desc: ra.assessed_at],
        limit: ^limit
      )

    query =
      if since do
        from(ra in query, where: ra.assessed_at >= ^since)
      else
        query
      end

    Repo.all(query)
  end

  @doc """
  Gets cached assessment if still valid.
  """
  @spec get_cached(binary(), String.t()) :: {:ok, t()} | {:error, :expired | :not_found}
  def get_cached(workspace_id, domain) do
    now = DateTime.utc_now()

    query =
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id and ra.domain == ^domain,
        where: ra.cached_until > ^now,
        order_by: [desc: ra.assessed_at],
        limit: 1
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      assessment -> {:ok, assessment}
    end
  end

  @doc """
  Creates a new risk assessment.
  """
  @spec create(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing risk assessment.
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def update(%__MODULE__{} = assessment, attrs) do
    assessment
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a risk assessment.
  """
  @spec delete(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def delete(%__MODULE__{} = assessment) do
    Repo.delete(assessment)
  end

  @doc """
  Deletes old assessments beyond retention limit.
  """
  @spec prune_old(binary(), integer()) :: {integer(), nil | [term()]}
  def prune_old(workspace_id, days_to_keep \\ 90) do
    cutoff = DateTime.add(DateTime.utc_now(), -days_to_keep * 24 * 60 * 60, :second)

    Repo.delete_all(
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id,
        where: ra.assessed_at < ^cutoff
      )
    )
  end

  @doc """
  Gets aggregated statistics for a workspace.
  """
  @spec get_stats(binary()) :: map()
  def get_stats(workspace_id) do
    total_query =
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id,
        select: count(ra.id)
      )

    by_grade_query =
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id,
        group_by: ra.grade,
        select: {ra.grade, count(ra.id)},
        limit: 1000
      )

    by_level_query =
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id,
        group_by: ra.level,
        select: {ra.level, count(ra.id)},
        limit: 1000
      )

    avg_score_query =
      from(ra in __MODULE__,
        where: ra.workspace_id == ^workspace_id,
        select: avg(ra.score)
      )

    %{
      total_assessments: Repo.one(total_query) || 0,
      by_grade: Map.new(Repo.all(by_grade_query)),
      by_level: Map.new(Repo.all(by_level_query)),
      average_score: Repo.one(avg_score_query) || 0.0
    }
  end
end
