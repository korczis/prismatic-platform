defmodule Prismatic.Orchestrator.Artifact do
  @moduledoc """
  Canonical Artifact structure for deterministic orchestration.

  Artifacts represent the output of job executions, providing immutable
  records of all computation results with deterministic properties.

  ## Required Fields (Canonical)

  - `id` - Deterministic UUID based on job and sequence
  - `job_id` - Parent job that created this artifact
  - `seq` - Monotonic sequence number within job
  - `type` - Artifact type classification
  - `data` - Artifact payload (JSON-safe)
  - `metadata` - Processing metadata and context

  ## Deterministic Properties

  - UUID generation is content-based for identical inputs
  - Sequence numbers are strictly monotonic within job
  - All data is JSON-safe for storage and replay
  - Timestamps are truncated to seconds for consistency
  - Metadata contains processing provenance

  ## Usage

      # Create new artifact
      artifact = Artifact.new(job_id, seq, :ir_result, data, metadata)

      # Validate artifact
      :ok = Artifact.validate(artifact)

  """

  @enforce_keys [:id, :job_id, :seq, :type, :data, :metadata]
  defstruct [
    # Required canonical fields
    # Deterministic UUID based on job_id + seq + type
    :id,
    # Parent job ID
    :job_id,
    # Monotonic sequence number within job
    :seq,
    # Artifact type (see @artifact_types)
    :type,
    # Artifact payload (must be JSON-safe)
    :data,
    # Processing metadata and provenance
    :metadata,

    # Lifecycle tracking
    # DateTime when artifact was created
    created_at: nil
  ]

  # Supported artifact types
  @artifact_types [
    # Output from IR.Engine execution
    :ir_result,
    # Output from PVM execution
    :pvm_result,
    # Session configuration and metadata
    :session_metadata,
    # Job configuration and metadata
    :job_metadata,
    # Error information and context
    :error_context,
    # Telemetry and metrics data
    :telemetry_data,
    # Audit trail and event log
    :audit_trail,
    # Validation and verification results
    :validation_result
  ]

  @type artifact_type :: unquote(Enum.reduce(@artifact_types, &{:|, [], [&1, &2]}))

  @type t :: %__MODULE__{
          id: String.t(),
          job_id: String.t(),
          seq: non_neg_integer(),
          type: artifact_type(),
          data: term(),
          metadata: map(),
          created_at: DateTime.t() | nil
        }

  alias Prismatic.Orchestrator.DeterministicUUID

  @doc """
  Create new artifact with deterministic properties.

  ## Parameters

  - `job_id` - Parent job ID
  - `seq` - Sequence number within job (monotonic)
  - `type` - Artifact type (see @artifact_types)
  - `data` - Artifact data (must be JSON-encodable)
  - `metadata` - Processing metadata

  ## Returns

  New artifact struct with deterministic ID and truncated timestamp.

  ## Examples

      data = %{analysis_results: [...], confidence_score: 0.87}
      metadata = %{execution_time_ms: 1234, processor: "IR.Engine"}

      artifact = Artifact.new("job-123", 1, :ir_result, data, metadata)
      # => %Artifact{id: "artifact-550e8400...", type: :ir_result, ...}

  """
  @spec new(String.t(), non_neg_integer(), artifact_type(), term(), map()) :: t()
  def new(job_id, seq, type, data, metadata)
      when is_binary(job_id) and is_integer(seq) and seq >= 0 and is_atom(type) and
             is_map(metadata) do
    # Validate artifact type
    unless type in @artifact_types do
      raise ArgumentError,
            "Invalid artifact type #{inspect(type)}. Must be one of: #{inspect(@artifact_types)}"
    end

    # Ensure data is JSON-safe by attempting encoding
    json_safe_data = ensure_json_safe(data)

    # Truncate timestamp to seconds for determinism
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Generate deterministic artifact ID
    artifact_data = %{type: type}
    artifact_id = DeterministicUUID.artifact_uuid(job_id, seq, artifact_data, now)

    %__MODULE__{
      id: artifact_id,
      job_id: job_id,
      seq: seq,
      type: type,
      data: json_safe_data,
      metadata:
        Map.merge(metadata, %{
          created_at: DateTime.to_iso8601(now),
          artifact_type: type,
          sequence: seq
        }),
      created_at: now
    }
  end

  @doc """
  Create artifact from IR.Engine result.

  Specialized constructor for IR execution artifacts with proper metadata.
  """
  @spec from_ir_result(String.t(), non_neg_integer(), term(), map()) :: t()
  def from_ir_result(job_id, seq, ir_result, execution_metadata) do
    metadata =
      Map.merge(execution_metadata, %{
        artifact_source: "IR.Engine",
        data_type: "ir_analysis_result",
        schema_version: "1.0"
      })

    new(job_id, seq, :ir_result, ir_result, metadata)
  end

  @doc """
  Create artifact from PVM execution result.

  Specialized constructor for PVM workflow artifacts with proper metadata.
  """
  @spec from_pvm_result(String.t(), non_neg_integer(), term(), map()) :: t()
  def from_pvm_result(job_id, seq, pvm_result, execution_metadata) do
    metadata =
      Map.merge(execution_metadata, %{
        artifact_source: "PVM",
        data_type: "workflow_execution_result",
        schema_version: "1.0"
      })

    new(job_id, seq, :pvm_result, pvm_result, metadata)
  end

  @doc """
  Get artifact summary for logging and debugging.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = artifact) do
    %{
      id: artifact.id,
      job_id: artifact.job_id,
      seq: artifact.seq,
      type: artifact.type,
      data_size_bytes: calculate_data_size(artifact.data),
      created_at: artifact.created_at,
      metadata_keys: Map.keys(artifact.metadata)
    }
  end

  @doc """
  Validate artifact structure and data consistency.
  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = artifact) do
    with :ok <- validate_required_fields(artifact),
         :ok <- validate_artifact_type(artifact),
         :ok <- validate_json_safety(artifact),
         :ok <- validate_metadata(artifact) do
      :ok
    end
  end

  @doc """
  Get all supported artifact types.
  """
  @spec artifact_types() :: [artifact_type()]
  def artifact_types, do: @artifact_types

  # === Private Functions ===

  defp ensure_json_safe(data) do
    try do
      # Test JSON encoding and decode back for consistency
      Jason.encode!(data) |> Jason.decode!()
    rescue
      # Catch all JSON encoding errors (Protocol.UndefinedError, Jason.EncodeError, etc.)
      _error ->
        # If data contains non-JSON-encodable types, convert to safe representation
        original_type =
          case data do
            %{__struct__: mod} -> inspect(mod)
            _other -> "map"
          end

        %{
          original_data: inspect(data, limit: 1000, pretty: true),
          data_type: "non_json_encodable",
          warning: "Original data converted to string representation for JSON safety",
          original_type: original_type
        }
    end
  end

  defp calculate_data_size(data) do
    try do
      byte_size(Jason.encode!(data))
    rescue
      _ ->
        byte_size(inspect(data))
    end
  end

  defp validate_required_fields(%{
         id: id,
         job_id: job_id,
         seq: seq,
         type: type,
         data: _data,
         metadata: meta
       })
       when is_binary(id) and is_binary(job_id) and is_integer(seq) and is_atom(type) and
              is_map(meta) do
    :ok
  end

  defp validate_required_fields(_), do: {:error, :missing_required_fields}

  defp validate_artifact_type(%{type: type}) do
    if type in @artifact_types do
      :ok
    else
      {:error, {:invalid_artifact_type, type}}
    end
  end

  defp validate_json_safety(%{data: data}) do
    try do
      Jason.encode!(data)
      :ok
    rescue
      Protocol.UndefinedError ->
        {:error, :data_not_json_safe}
    end
  end

  defp validate_metadata(%{metadata: metadata}) when is_map(metadata) do
    required_keys = [:created_at, :artifact_type, :sequence]
    missing_keys = Enum.filter(required_keys, fn key -> not Map.has_key?(metadata, key) end)

    if Enum.empty?(missing_keys) do
      :ok
    else
      {:error, {:missing_metadata_keys, missing_keys}}
    end
  end
end
