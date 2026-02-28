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

  ## Usage Examples

      iex> data = %{results: ["finding1", "finding2"], score: 0.95}
      iex> metadata = %{execution_time: 1200, processor: "test"}
      iex> artifact = Artifact.new("job-abc", 1, :ir_result, data, metadata)
      iex> artifact.seq
      1
      iex> artifact.type
      :ir_result

      iex> Artifact.validate(artifact)
      :ok

      iex> Artifact.summary(artifact) |> Map.keys() |> Enum.sort()
      [:created_at, :data_size_bytes, :id, :job_id, :metadata_keys, :seq, :type]

      iex> artifact_types = Artifact.artifact_types()
      iex> Enum.member?(artifact_types, :ir_result)
      true
      iex> Enum.member?(artifact_types, :audit_trail)
      true

  ## Error Handling

      iex> try do
      iex>   Artifact.new("job-1", 0, :invalid_type, %{}, %{})
      iex> rescue
      iex>   ArgumentError -> :error_caught
      iex> end
      :error_caught

  ## JSON Safety Examples

      iex> # JSON-safe data works fine
      iex> artifact = Artifact.new("job-1", 1, :ir_result, %{list: [1, 2, 3]}, %{})
      iex> artifact.data.list
      [1, 2, 3]

      iex> # Non-JSON data gets converted safely
      iex> pid_data = %{process: self()}
      iex> artifact = Artifact.new("job-2", 1, :error_context, pid_data, %{})
      iex> artifact.data.data_type
      "non_json_encodable"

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
    created_at: nil,

    # CHARLIE SQUAD: Advanced features (Phase 1)
    # Semantic version (e.g., "1.0.0", "1.0.1")
    version: "1.0.0",
    # Parent artifact ID for versioning
    parent_id: nil,
    # Relationship edges to other artifacts
    relationships: [],
    # Tag list for categorization and search
    tags: [],
    # Supported export formats
    export_formats: [:json, :markdown],
    # Search indexing status
    search_indexed: false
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

  @type relationship_type :: :derived_from | :related_to | :part_of | :supersedes | :references

  @type relationship :: %{
          type: relationship_type(),
          target_id: String.t(),
          metadata: map()
        }

  @type export_format :: :json | :markdown | :html | :csv | :xml | :pdf

  @type t :: %__MODULE__{
          id: String.t(),
          job_id: String.t(),
          seq: non_neg_integer(),
          type: artifact_type(),
          data: term(),
          metadata: map(),
          created_at: DateTime.t() | nil,
          # CHARLIE SQUAD: Advanced fields
          version: String.t(),
          parent_id: String.t() | nil,
          relationships: [relationship()],
          tags: [String.t()],
          export_formats: [export_format()],
          search_indexed: boolean()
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

      iex> data = %{analysis_results: ["finding1", "finding2"], confidence_score: 0.87}
      iex> metadata = %{execution_time_ms: 1234, processor: "IR.Engine"}
      iex> artifact = Artifact.new("job-123", 1, :ir_result, data, metadata)
      iex> artifact.job_id
      "job-123"
      iex> artifact.seq
      1
      iex> artifact.type
      :ir_result
      iex> artifact.data.confidence_score
      0.87

      iex> Artifact.new("job-456", 2, :pvm_result, %{status: "completed"}, %{stage: "final"})
      iex> |> Map.get(:type)
      :pvm_result

      iex> Artifact.new("job-789", 0, :session_metadata, %{user_id: "user-1"}, %{session_type: "analysis"})
      iex> |> Map.get(:seq)
      0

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

  ## Examples

      iex> ir_result = %{analysis: "threat detected", confidence: 0.95}
      iex> exec_meta = %{execution_time_ms: 2500, memory_mb: 45}
      iex> artifact = Artifact.from_ir_result("job-ir-123", 1, ir_result, exec_meta)
      iex> artifact.type
      :ir_result
      iex> artifact.metadata.artifact_source
      "IR.Engine"
      iex> artifact.metadata.data_type
      "ir_analysis_result"

      iex> Artifact.from_ir_result("job-456", 3, %{findings: []}, %{duration: 100})
      iex> |> Map.get(:seq)
      3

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

  ## Examples

      iex> pvm_result = %{workflow_status: "completed", steps_executed: 5}
      iex> exec_meta = %{total_time_ms: 1800, memory_peak_mb: 32}
      iex> artifact = Artifact.from_pvm_result("job-pvm-456", 2, pvm_result, exec_meta)
      iex> artifact.type
      :pvm_result
      iex> artifact.metadata.artifact_source
      "PVM"
      iex> artifact.metadata.data_type
      "workflow_execution_result"

      iex> Artifact.from_pvm_result("job-789", 4, %{success: true}, %{duration: 500})
      iex> |> Map.get(:seq)
      4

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

  Returns a concise overview of artifact properties for monitoring and debugging.

  ## Examples

      iex> artifact = Artifact.new("job-123", 1, :ir_result, %{data: "test"}, %{source: "test"})
      iex> summary = Artifact.summary(artifact)
      iex> summary.job_id
      "job-123"
      iex> summary.seq
      1
      iex> summary.type
      :ir_result
      iex> is_integer(summary.data_size_bytes)
      true

      iex> artifact = Artifact.new("job-456", 5, :audit_trail, %{events: []}, %{})
      iex> Artifact.summary(artifact) |> Map.get(:type)
      :audit_trail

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

  Performs comprehensive validation including required fields, type validation,
  JSON safety, and metadata completeness.

  ## Examples

      iex> artifact = Artifact.new("job-123", 1, :ir_result, %{valid: "data"}, %{processor: "test"})
      iex> Artifact.validate(artifact)
      :ok

      iex> bad_artifact = %Artifact{id: "test", job_id: "job-1", seq: 0, type: :invalid_type, data: %{}, metadata: %{}}
      iex> Artifact.validate(bad_artifact)
      {:error, {:invalid_artifact_type, :invalid_type}}

      iex> incomplete_artifact = %Artifact{id: nil, job_id: "job-1", seq: 0, type: :ir_result, data: %{}, metadata: %{}}
      iex> Artifact.validate(incomplete_artifact)
      {:error, :missing_required_fields}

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

  Returns the complete list of valid artifact types that can be used
  with the orchestrator.

  ## Examples

      iex> types = Artifact.artifact_types()
      iex> :ir_result in types
      true
      iex> :pvm_result in types
      true
      iex> :session_metadata in types
      true

      iex> Artifact.artifact_types() |> Enum.count() >= 8
      true

  """
  @spec artifact_types() :: [artifact_type()]
  def artifact_types, do: @artifact_types

  # === Private Functions ===

  @doc false
  @spec ensure_json_safe(term()) :: term()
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

  @doc false
  @spec calculate_data_size(term()) :: non_neg_integer()
  defp calculate_data_size(data) do
    try do
      byte_size(Jason.encode!(data))
    rescue
      _ ->
        byte_size(inspect(data))
    end
  end

  @doc false
  @spec validate_required_fields(map()) :: :ok | {:error, :missing_required_fields}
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

  @doc false
  @spec validate_artifact_type(map()) :: :ok | {:error, {:invalid_artifact_type, atom()}}
  defp validate_artifact_type(%{type: type}) do
    if type in @artifact_types do
      :ok
    else
      {:error, {:invalid_artifact_type, type}}
    end
  end

  @doc false
  @spec validate_json_safety(map()) :: :ok | {:error, :data_not_json_safe}
  defp validate_json_safety(%{data: data}) do
    try do
      Jason.encode!(data)
      :ok
    rescue
      Protocol.UndefinedError ->
        {:error, :data_not_json_safe}
    end
  end

  @doc false
  @spec validate_metadata(map()) :: :ok | {:error, {:missing_metadata_keys, [atom()]}}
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
