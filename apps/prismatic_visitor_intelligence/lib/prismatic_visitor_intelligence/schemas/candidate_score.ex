defmodule PrismaticVisitorIntelligence.Schemas.CandidateScore do
  @moduledoc """
  Ecto schema for candidate scoring results.

  Stores the scoring results from CandidateScorer for database persistence
  and candidate prioritization queries.

  ## Scoring Formula

      match_score =
        role_match(title, inferred_roles) × 0.5 +
        seniority_score(title, seniority) × 0.3 +
        current_role_bonus × 0.2

  ## Score Components

  - **Role Match (50%)**: Exact role 1.0, Related 0.7, Department 0.5, No match 0.0
  - **Seniority (30%)**: C-Suite 1.0, VP/Director 0.8, Manager 0.6, IC 0.3
  - **Current Role Bonus (20%)**: Currently employed 1.0, Left <6mo 0.5, Left >6mo 0.0

  ## Performance Target

  - Insert time: <5ms per record
  - Batch insert: <100ms for 50 candidates
  - Query by company: <10ms
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type match_type :: :exact | :related | :department | :none
  @type seniority_level :: :c_suite | :vp_director | :manager | :senior_ic | :ic | :unknown

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          session_id: Ecto.UUID.t(),
          company_profile_id: Ecto.UUID.t() | nil,
          visitor_id: Ecto.UUID.t() | nil,
          # Candidate identification
          candidate_id: String.t(),
          candidate_name: String.t() | nil,
          candidate_title: String.t() | nil,
          candidate_email: String.t() | nil,
          candidate_linkedin_url: String.t() | nil,
          # Company context
          company_name: String.t() | nil,
          company_domain: String.t() | nil,
          # Scoring components
          match_score: float(),
          role_match_score: float(),
          role_match_type: String.t(),
          seniority_score: float(),
          seniority_level: String.t(),
          current_role_bonus: float(),
          is_currently_employed: boolean(),
          # Inferred context
          inferred_roles: [String.t()],
          matched_role: String.t() | nil,
          matched_role_confidence: float(),
          # Prioritization
          priority_rank: non_neg_integer() | nil,
          is_shortlisted: boolean(),
          shortlist_reason: String.t() | nil,
          # Metadata
          scoring_version: String.t(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "candidate_scores" do
    field :session_id, :binary_id
    field :company_profile_id, :binary_id
    field :visitor_id, :binary_id

    # Candidate identification
    field :candidate_id, :string
    field :candidate_name, :string
    field :candidate_title, :string
    field :candidate_email, :string
    field :candidate_linkedin_url, :string

    # Company context
    field :company_name, :string
    field :company_domain, :string

    # Scoring components
    field :match_score, :float, default: 0.0
    field :role_match_score, :float, default: 0.0
    field :role_match_type, :string, default: "none"
    field :seniority_score, :float, default: 0.0
    field :seniority_level, :string, default: "unknown"
    field :current_role_bonus, :float, default: 0.0
    field :is_currently_employed, :boolean, default: false

    # Inferred context
    field :inferred_roles, {:array, :string}, default: []
    field :matched_role, :string
    field :matched_role_confidence, :float, default: 0.0

    # Prioritization
    field :priority_rank, :integer
    field :is_shortlisted, :boolean, default: false
    field :shortlist_reason, :string

    # Metadata
    field :scoring_version, :string, default: "2.3"
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @required_fields [:session_id, :candidate_id]
  @optional_fields [
    :company_profile_id, :visitor_id, :candidate_name, :candidate_title,
    :candidate_email, :candidate_linkedin_url, :company_name, :company_domain,
    :match_score, :role_match_score, :role_match_type, :seniority_score,
    :seniority_level, :current_role_bonus, :is_currently_employed,
    :inferred_roles, :matched_role, :matched_role_confidence,
    :priority_rank, :is_shortlisted, :shortlist_reason,
    :scoring_version, :metadata
  ]

  @valid_match_types ~w(exact related department none)
  @valid_seniority_levels ~w(c_suite vp_director manager senior_ic ic unknown)

  @doc """
  Creates a changeset for a candidate score record.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(score, attrs) do
    score
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:match_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:role_match_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:seniority_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:current_role_bonus, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:matched_role_confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:priority_rank, greater_than_or_equal_to: 1)
    |> validate_inclusion(:role_match_type, @valid_match_types)
    |> validate_inclusion(:seniority_level, @valid_seniority_levels)
    |> validate_email_format()
    |> validate_linkedin_url_format()
  end

  defp validate_email_format(changeset) do
    case get_field(changeset, :candidate_email) do
      nil -> changeset
      email ->
        if String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/) do
          changeset
        else
          add_error(changeset, :candidate_email, "is not a valid email format")
        end
    end
  end

  defp validate_linkedin_url_format(changeset) do
    case get_field(changeset, :candidate_linkedin_url) do
      nil -> changeset
      url ->
        if String.contains?(url, "linkedin.com") do
          changeset
        else
          add_error(changeset, :candidate_linkedin_url, "must be a LinkedIn URL")
        end
    end
  end

  @doc """
  Creates a CandidateScore from scoring results.

  ## Examples

      iex> CandidateScore.from_scoring_result(session_id, candidate, scoring_result)
      %CandidateScore{...}
  """
  @spec from_scoring_result(String.t(), map(), map()) :: t()
  def from_scoring_result(session_id, candidate, scoring_result) do
    %__MODULE__{
      session_id: session_id,
      candidate_id: Map.get(candidate, :id) || generate_candidate_id(candidate),
      candidate_name: Map.get(candidate, :name),
      candidate_title: Map.get(candidate, :title),
      candidate_email: Map.get(candidate, :email),
      candidate_linkedin_url: Map.get(candidate, :linkedin_url),
      company_name: Map.get(candidate, :company_name),
      company_domain: Map.get(candidate, :company_domain),
      company_profile_id: Map.get(candidate, :company_profile_id),
      # Scoring
      match_score: Map.get(scoring_result, :match_score, 0.0),
      role_match_score: Map.get(scoring_result, :role_match_score, 0.0),
      role_match_type: to_string(Map.get(scoring_result, :role_match_type, :none)),
      seniority_score: Map.get(scoring_result, :seniority_score, 0.0),
      seniority_level: to_string(Map.get(scoring_result, :seniority_level, :unknown)),
      current_role_bonus: Map.get(scoring_result, :current_role_bonus, 0.0),
      is_currently_employed: Map.get(scoring_result, :is_currently_employed, false),
      # Roles
      inferred_roles: Map.get(scoring_result, :inferred_roles, []),
      matched_role: Map.get(scoring_result, :matched_role),
      matched_role_confidence: Map.get(scoring_result, :matched_role_confidence, 0.0),
      # Meta
      scoring_version: "2.3",
      metadata: Map.get(scoring_result, :metadata, %{})
    }
  end

  @doc """
  Calculates the composite match score from individual components.

  Formula: role_match × 0.5 + seniority × 0.3 + current_role_bonus × 0.2
  """
  @spec calculate_match_score(t()) :: float()
  def calculate_match_score(%__MODULE__{} = score) do
    role_contribution = score.role_match_score * 0.5
    seniority_contribution = score.seniority_score * 0.3
    bonus_contribution = score.current_role_bonus * 0.2

    (role_contribution + seniority_contribution + bonus_contribution)
    |> Float.round(3)
  end

  @doc """
  Determines if a candidate should be shortlisted based on score thresholds.
  """
  @spec should_shortlist?(t(), keyword()) :: {boolean(), String.t() | nil}
  def should_shortlist?(%__MODULE__{} = score, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.7)
    min_seniority = Keyword.get(opts, :min_seniority, :manager)

    seniority_order = %{
      "c_suite" => 5,
      "vp_director" => 4,
      "manager" => 3,
      "senior_ic" => 2,
      "ic" => 1,
      "unknown" => 0
    }

    min_seniority_level = Map.get(seniority_order, to_string(min_seniority), 0)
    candidate_seniority = Map.get(seniority_order, score.seniority_level, 0)

    cond do
      score.match_score >= threshold and candidate_seniority >= min_seniority_level ->
        {true, "High match score (#{Float.round(score.match_score, 2)}) with #{score.seniority_level} seniority"}

      score.match_score >= 0.9 ->
        {true, "Exceptional match score (#{Float.round(score.match_score, 2)})"}

      score.role_match_type == "exact" and score.is_currently_employed ->
        {true, "Exact role match, currently employed"}

      true ->
        {false, nil}
    end
  end

  @doc """
  Returns shortlist-ready candidates sorted by priority.
  """
  @spec prioritize([t()]) :: [t()]
  def prioritize(candidates) when is_list(candidates) do
    candidates
    |> Enum.sort_by(& &1.match_score, :desc)
    |> Enum.with_index(1)
    |> Enum.map(fn {candidate, rank} ->
      %{candidate | priority_rank: rank}
    end)
  end

  # Generate a deterministic candidate ID from available info
  defp generate_candidate_id(candidate) do
    data = [
      Map.get(candidate, :email, ""),
      Map.get(candidate, :linkedin_url, ""),
      Map.get(candidate, :name, ""),
      Map.get(candidate, :company_domain, "")
    ] |> Enum.join("|")

    hash = :crypto.hash(:sha256, data)
    "cand_" <> Base.encode16(binary_part(hash, 0, 12), case: :lower)
  end
end
