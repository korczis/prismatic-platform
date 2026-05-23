defmodule IR.Evidence do
  @moduledoc """
  Evidence structure for the Epistemický Operační Systém - foundational cognitive primitive.

  Evidence represents a single piece of information with confidence, provenance, and quality assessment.
  This is the atomic unit of cognitive reasoning in the distributed operating system.

  ## Key Features

  - **Confidence scoring** with 0.0-1.0 range and quality consistency validation
  - **Provenance tracking** with parent evidence chains and lineage
  - **Quality inference** based on source type and confidence patterns
  - **Validation status** workflow (pending → validated → disputed → rejected)
  - **Telemetry integration** with platform infrastructure
  - **Context preservation** for cognitive reasoning continuity

  ## Example

      %IR.Evidence{
        content: "Git history shows 3 websocket reconnect issues in last week",
        source_type: :observation,
        confidence: 0.91,
        quality: :high,
        source_id: "git_mcp_adapter",
        validation_status: :validated,
        context: %{"repository" => "prismatic-platform", "timeframe" => "7_days"}
      }
  """

  use Ecto.Schema
  import Ecto.Changeset
  require Logger

  # === Type Definitions ===

  @typedoc """
  Confidence level as float between 0.0 (no confidence) and 1.0 (absolute confidence).
  """
  @type confidence :: float()

  @typedoc """
  Quality assessment of the evidence based on source reliability and confidence.
  """
  @type quality :: :high | :medium | :low | :unreliable

  @typedoc """
  Source type classification for evidence origin.
  """
  @type source_type :: :observation | :reasoning | :external | :agent_output

  @typedoc """
  Validation workflow status for evidence verification.
  """
  @type validation_status :: :pending | :validated | :disputed | :rejected

  # === Schema Definition ===

  @primary_key {:id, :binary_id, autogenerate: true}
  embedded_schema do
    field :content, :string
    field :source_type, Ecto.Enum, values: [:observation, :reasoning, :external, :agent_output]
    field :confidence, :float
    field :quality, Ecto.Enum, values: [:high, :medium, :low, :unreliable]
    field :timestamp, :utc_datetime, autogenerate: {DateTime, :utc_now, []}
    field :source_id, :string
    field :context, :map, default: %{}
    field :validation_status, Ecto.Enum, values: [:pending, :validated, :disputed, :rejected], default: :pending
    field :validation_metadata, :map, default: %{}

    # Provenance and lineage
    field :parent_evidence_ids, {:array, :binary_id}, default: []
    field :derivation_method, :string
    field :supporting_data, :map, default: %{}
  end

  # === Changeset and Validation ===

  @doc """
  Creates a changeset for evidence creation and updates.

  Validates confidence bounds, quality-confidence consistency, and required fields.
  """
  @spec changeset(%IR.Evidence{}, map()) :: Ecto.Changeset.t()
  def changeset(evidence, attrs) do
    evidence
    |> cast(attrs, [
      :content, :source_type, :confidence, :quality, :source_id, :context,
      :validation_status, :validation_metadata, :parent_evidence_ids,
      :derivation_method, :supporting_data
    ])
    |> validate_required([:content, :source_type, :confidence, :source_id])
    |> validate_confidence()
    |> validate_quality_confidence_consistency()
    |> validate_content_not_empty()
    |> validate_source_id_format()
    |> put_timestamp()
  end

  @doc """
  Creates new evidence with validation.

  ## Examples

      iex> IR.Evidence.new(%{
      ...>   content: "API endpoint returned 500 error",
      ...>   source_type: :observation,
      ...>   confidence: 0.95,
      ...>   source_id: "api_monitor"
      ...> })
      {:ok, %IR.Evidence{quality: :high, validation_status: :pending}}
  """
  @spec new(map()) :: {:ok, %IR.Evidence{}} | {:error, Ecto.Changeset.t()}
  def new(attrs) do
    changeset(%__MODULE__{}, attrs)
    |> case do
      %{valid?: true} = changeset ->
        evidence = apply_changes(changeset)
        inferred_quality = infer_quality(evidence)
        updated_evidence = %{evidence | quality: inferred_quality}

        # Emit telemetry
        emit_evidence_created(updated_evidence)

        {:ok, updated_evidence}

      changeset ->
        {:error, changeset}
    end
  end

  # === Quality Inference ===

  @doc """
  Infers quality level based on confidence score and source type.

  Quality inference rules:
  - High confidence observation (>= 0.9) → :high
  - High confidence reasoning (>= 0.8) → :high
  - Medium confidence agent output (>= 0.7) → :medium
  - Low confidence (< 0.3) → :unreliable
  - Default → :medium

  ## Examples

      iex> evidence = %IR.Evidence{confidence: 0.95, source_type: :observation}
      iex> IR.Evidence.infer_quality(evidence)
      :high

      iex> evidence = %IR.Evidence{confidence: 0.2, source_type: :external}
      iex> IR.Evidence.infer_quality(evidence)
      :unreliable
  """
  @spec infer_quality(%IR.Evidence{}) :: quality()
  def infer_quality(%__MODULE__{confidence: conf, source_type: source_type}) do
    case {conf, source_type} do
      {c, :observation} when c >= 0.9 -> :high
      {c, :reasoning} when c >= 0.8 -> :high
      {c, :agent_output} when c >= 0.7 -> :medium
      {c, _} when c < 0.3 -> :unreliable
      _ -> :medium
    end
  end

  # === Validation Helpers ===

  defp validate_confidence(changeset) do
    validate_number(changeset, :confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      message: "confidence must be between 0.0 and 1.0"
    )
  end

  defp validate_quality_confidence_consistency(changeset) do
    quality = get_field(changeset, :quality)
    confidence = get_field(changeset, :confidence)

    case {quality, confidence} do
      {:high, conf} when conf < 0.8 ->
        add_error(changeset, :confidence, "High quality evidence must have confidence >= 0.8")

      {:unreliable, conf} when conf > 0.3 ->
        add_error(changeset, :confidence, "Unreliable evidence must have confidence <= 0.3")

      _ ->
        changeset
    end
  end

  defp validate_content_not_empty(changeset) do
    content = get_field(changeset, :content)

    if content && String.trim(content) == "" do
      add_error(changeset, :content, "content cannot be empty or whitespace only")
    else
      changeset
    end
  end

  defp validate_source_id_format(changeset) do
    source_id = get_field(changeset, :source_id)

    if source_id && !String.match?(source_id, ~r/^[a-zA-Z0-9_\-\.]+$/) do
      add_error(changeset, :source_id, "source_id must contain only alphanumeric, underscore, hyphen, or dot characters")
    else
      changeset
    end
  end

  defp put_timestamp(changeset) do
    put_change(changeset, :timestamp, DateTime.utc_now())
  end

  # === Telemetry Integration ===

  @doc """
  Emits telemetry for evidence creation events.

  Integrates with existing platform telemetry infrastructure for monitoring
  cognitive operations and evidence quality trends.
  """
  @spec emit_evidence_created(%IR.Evidence{}) :: :ok
  def emit_evidence_created(%__MODULE__{} = evidence) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :evidence, :created],
      %{count: 1, confidence: evidence.confidence},
      %{
        source_type: evidence.source_type,
        quality: evidence.quality,
        source_id: evidence.source_id
      }
    )

    Logger.debug("Evidence created",
      evidence_id: evidence.id,
      source_type: evidence.source_type,
      confidence: evidence.confidence,
      quality: evidence.quality
    )

    :ok
  end

  # === Lineage and Provenance ===

  @doc """
  Creates derived evidence with parent lineage tracking.

  ## Examples

      iex> parent_evidence = %IR.Evidence{id: "parent-123"}
      iex> IR.Evidence.derive_from(parent_evidence, %{
      ...>   content: "Analysis of parent evidence suggests...",
      ...>   source_type: :reasoning,
      ...>   confidence: 0.8,
      ...>   source_id: "hypothesis_engine",
      ...>   derivation_method: "bayesian_inference"
      ...> })
      {:ok, %IR.Evidence{parent_evidence_ids: ["parent-123"]}}
  """
  @spec derive_from(%IR.Evidence{}, map()) :: {:ok, %IR.Evidence{}} | {:error, Ecto.Changeset.t()}
  def derive_from(%__MODULE__{id: parent_id}, attrs) do
    attrs_with_lineage = Map.merge(attrs, %{
      parent_evidence_ids: [parent_id],
      derivation_method: attrs[:derivation_method] || "derived"
    })

    new(attrs_with_lineage)
  end

  @doc """
  Updates validation status with metadata.

  ## Examples

      iex> evidence = %IR.Evidence{validation_status: :pending}
      iex> IR.Evidence.update_validation_status(evidence, :validated, %{
      ...>   validator: "human_expert",
      ...>   validated_at: DateTime.utc_now()
      ...> })
      {:ok, %IR.Evidence{validation_status: :validated}}
  """
  @spec update_validation_status(%IR.Evidence{}, validation_status(), map()) ::
          {:ok, %IR.Evidence{}} | {:error, Ecto.Changeset.t()}
  def update_validation_status(%__MODULE__{} = evidence, status, metadata \\ %{}) do
    updated_evidence = %{evidence |
      validation_status: status,
      validation_metadata: Map.merge(evidence.validation_metadata, metadata)
    }

    # Emit validation telemetry
    :telemetry.execute(
      [:prismatic_ir_pvm, :evidence, :validated],
      %{count: 1},
      %{
        evidence_id: evidence.id,
        status: status,
        validator: metadata[:validator] || "unknown"
      }
    )

    {:ok, updated_evidence}
  end

  # === Utility Functions ===

  @doc """
  Checks if evidence meets high confidence criteria.

  High confidence is defined as confidence >= 0.8 with quality :high or :medium.
  """
  @spec high_confidence?(%IR.Evidence{}) :: boolean()
  def high_confidence?(%__MODULE__{confidence: conf, quality: quality}) do
    conf >= 0.8 and quality in [:high, :medium]
  end

  @doc """
  Checks if evidence is validated and reliable.
  """
  @spec reliable?(%IR.Evidence{}) :: boolean()
  def reliable?(%__MODULE__{validation_status: status, quality: quality}) do
    status == :validated and quality != :unreliable
  end
end