defmodule Prismatic.Investigations.IRResult do
  @moduledoc """
  IRResult schema for individual agent results in epistemic runs.

  An IRResult represents a single piece of output from an agent during an
  epistemic run. It captures OSINT data, analysis results, confidence scores,
  and evidence for the final report synthesis.

  ## Artifact Types

  - `:osint_data` - Raw OSINT collection (emails, profiles, records)
  - `:analysis` - Processed analysis (risk assessment, patterns)
  - `:score` - Quantitative scoring (confidence, risk, quality)
  - `:evidence` - Evidence items for epistemic reasoning
  - `:metadata` - Supporting metadata and context

  ## Confidence Scoring

  The `confidence` field (0.0-1.0) represents:
  - 0.0-0.3: Low confidence (unverified, sparse data)
  - 0.3-0.7: Medium confidence (partial verification)
  - 0.7-0.9: High confidence (multiple sources)
  - 0.9-1.0: Very high confidence (verified, authoritative)

  ## Data Structure

  The `data` field contains agent-specific JSON with:
  - Source information
  - Extracted facts
  - Links and references
  - Timestamps and metadata

  ## Examples

      # OSINT artifact
      %IRResult{}
      |> IRResult.changeset(%{
        run_id: run_id,
        agent_id: "email-intelligence-specialist",
        artifact_type: :osint_data,
        confidence: 0.85,
        data: %{
          email: "john@example.com",
          sources: ["haveibeenpwned", "hunter.io"],
          breaches: 3,
          verified: true
        }
      })
      |> Repo.insert()

      # Analysis result
      %IRResult{}
      |> IRResult.changeset(%{
        run_id: run_id,
        agent_id: "risk-intelligence-commander",
        artifact_type: :analysis,
        confidence: 0.75,
        data: %{
          risk_level: "medium",
          factors: ["data_breaches", "public_exposure"],
          recommendation: "Monitor for suspicious activity"
        }
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Investigations.EpistemicRun

  @type artifact_type :: :osint_data | :analysis | :score | :evidence | :metadata
  @type confidence :: float()

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          run_id: Ecto.UUID.t(),
          agent_id: String.t(),
          artifact_type: artifact_type(),
          confidence: confidence(),
          data: map(),
          source: String.t() | nil,
          timestamp: DateTime.t(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ir_results" do
    belongs_to :epistemic_run, EpistemicRun, foreign_key: :run_id

    field :agent_id, :string

    field :artifact_type, Ecto.Enum,
      values: [:osint_data, :analysis, :score, :evidence, :metadata]

    field :confidence, :float
    field :data, :map
    field :source, :string
    field :timestamp, :utc_datetime
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for an IRResult.

  ## Validations

  - `run_id` - required, must reference existing run
  - `agent_id` - required, 1-255 characters
  - `artifact_type` - required
  - `confidence` - required, 0.0-1.0
  - `data` - required, must be a map
  - `source` - optional, max 500 characters
  - `timestamp` - optional, defaults to now

  ## Examples

      iex> IRResult.changeset(%IRResult{}, %{
      ...>   run_id: run_id,
      ...>   agent_id: "osint-1",
      ...>   artifact_type: :osint_data,
      ...>   confidence: 0.9,
      ...>   data: %{result: "value"}
      ...> })
      %Ecto.Changeset{valid?: true}

      iex> IRResult.changeset(%IRResult{}, %{confidence: 1.5})
      %Ecto.Changeset{valid?: false}
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(result, attrs) do
    result
    |> cast(attrs, [
      :run_id,
      :agent_id,
      :artifact_type,
      :confidence,
      :data,
      :source,
      :timestamp,
      :metadata
    ])
    |> validate_required([:run_id, :agent_id, :artifact_type, :confidence, :data])
    |> validate_length(:agent_id, min: 1, max: 255)
    |> validate_length(:source, max: 500)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_data_is_map()
    |> put_timestamp()
    |> foreign_key_constraint(:run_id)
  end

  @doc """
  Create OSINT data artifact.

  ## Examples

      iex> IRResult.create_osint_data(run_id, "agent-1", 0.8, %{source: "web"})
      %Ecto.Changeset{valid?: true}
  """
  @spec create_osint_data(Ecto.UUID.t(), String.t(), float(), map(), keyword()) ::
          Ecto.Changeset.t()
  @spec create_osint_data(term(), term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_osint_data(run_id, agent_id, confidence, data, opts \\ []) do
    %__MODULE__{}
    |> changeset(%{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: :osint_data,
      confidence: confidence,
      data: data,
      source: Keyword.get(opts, :source),
      metadata: Keyword.get(opts, :metadata, %{})
    })
  end

  @doc """
  Create analysis artifact.

  ## Examples

      iex> IRResult.create_analysis(run_id, "analyzer-1", 0.75, %{risk: "medium"})
      %Ecto.Changeset{valid?: true}
  """
  @spec create_analysis(Ecto.UUID.t(), String.t(), float(), map(), keyword()) ::
          Ecto.Changeset.t()
  @spec create_analysis(term(), term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_analysis(run_id, agent_id, confidence, data, opts \\ []) do
    %__MODULE__{}
    |> changeset(%{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: :analysis,
      confidence: confidence,
      data: data,
      source: Keyword.get(opts, :source),
      metadata: Keyword.get(opts, :metadata, %{})
    })
  end

  @doc """
  Create evidence artifact for epistemic reasoning.

  ## Examples

      iex> IRResult.create_evidence(run_id, "agent-1", 0.9, %{fact: "verified"})
      %Ecto.Changeset{valid?: true}
  """
  @spec create_evidence(Ecto.UUID.t(), String.t(), float(), map(), keyword()) ::
          Ecto.Changeset.t()
  @spec create_evidence(term(), term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_evidence(run_id, agent_id, confidence, data, opts \\ []) do
    %__MODULE__{}
    |> changeset(%{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: :evidence,
      confidence: confidence,
      data: data,
      source: Keyword.get(opts, :source),
      metadata: Keyword.get(opts, :metadata, %{})
    })
  end

  # Private Functions

  @spec validate_data_is_map(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_data_is_map(changeset) do
    case get_field(changeset, :data) do
      data when is_map(data) -> changeset
      _ -> add_error(changeset, :data, "must be a map")
    end
  end

  @spec put_timestamp(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp put_timestamp(changeset) do
    case get_field(changeset, :timestamp) do
      nil -> put_change(changeset, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
      _ -> changeset
    end
  end
end
