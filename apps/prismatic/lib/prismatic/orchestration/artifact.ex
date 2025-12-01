defmodule Prismatic.Orchestration.Artifact do
  @moduledoc """
  Orchestration artifact management with ETS-based storage and tagging.

  Artifacts are outputs generated during orchestration execution, such as agent
  results, intermediate data, logs, or coordination messages. They provide an
  audit trail and enable data flow between orchestration components.

  ## Artifact Types

  Common artifact kinds:
  - `:agent_result` - Output from agent execution
  - `:coordination_message` - Inter-agent communication
  - `:log_entry` - Execution log or debug information
  - `:intermediate_data` - Processing results between stages
  - `:error_report` - Error details and diagnostics
  - `:metric_snapshot` - Performance or health metrics

  ## Storage Strategy

  Artifacts use ETS for fast access with session and job indexes for efficient
  querying. Payload data is stored as maps with JSON-compatible structures.

  ## Example Usage

      # Emit agent result artifact
      {:ok, artifact} = Artifact.emit("sess-123", "job-456", :agent_result, %{
        agent_id: "osint-specialist",
        findings: [...],
        confidence: 0.87
      }, ["osint", "high-confidence"])

      # List artifacts for session
      artifacts = Artifact.list_for_session("sess-123")

      # List artifacts for specific job
      job_artifacts = Artifact.list_for_job("job-456")

  """

  require Logger

  # Required for invariant validation
  alias Prismatic.Orchestration.{Session, Job}

  @enforce_keys [:id, :session_id, :kind, :payload, :timestamp]
  defstruct [
    :id,
    :session_id,
    :job_id,
    :kind,
    :payload,
    :timestamp,
    :tags
  ]

  @type kind :: atom()

  @type t :: %__MODULE__{
          id: String.t(),
          session_id: String.t(),
          job_id: String.t() | nil,
          kind: kind(),
          payload: map(),
          timestamp: DateTime.t(),
          tags: [String.t()]
        }

  @ets_table :orchestration_artifacts
  @ets_session_index :orchestration_artifacts_by_session
  @ets_job_index :orchestration_artifacts_by_job

  @doc """
  Initialize ETS tables for artifact storage.

  Called during application startup.
  """
  @spec init_storage() :: :ok
  def init_storage do
    :ets.new(@ets_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@ets_session_index, [
      :bag,
      :named_table,
      :public,
      read_concurrency: true
    ])

    :ets.new(@ets_job_index, [
      :bag,
      :named_table,
      :public,
      read_concurrency: true
    ])

    Logger.info("Initialized orchestration artifact storage")
    :ok
  rescue
    ArgumentError ->
      # Tables already exist
      :ok
  end

  @doc """
  Emit a new artifact.

  Creates artifact with timestamp and stores in ETS with appropriate indexes.

  ## Invariants Enforced

  - Session MUST exist (validated via Session.load/1)
  - Job MUST exist if job_id is provided (validated via Job.get/1)
  - Payload MUST be a map
  - Tags MUST be a list of strings

  ## Examples

      {:ok, artifact} = Artifact.emit("sess-123", "job-456", :agent_result, %{data: "..."}, ["important"])

  ## Raises

  - `ArgumentError` if session_id is invalid
  - `ArgumentError` if job_id is invalid

  """
  @spec emit(String.t(), String.t() | nil, kind(), map(), [String.t()]) :: {:ok, t()}
  def emit(session_id, job_id, kind, payload, tags \\ [])
      when is_binary(session_id) and (is_binary(job_id) or is_nil(job_id)) and
             is_atom(kind) and is_map(payload) and is_list(tags) do
    # INVARIANT: Session MUST exist
    case validate_session_exists(session_id) do
      :ok ->
        :ok

      {:error, :session_not_found} ->
        raise ArgumentError, "Cannot create artifact: session_id '#{session_id}' does not exist"
    end

    # INVARIANT: Job MUST exist if job_id provided
    if job_id do
      case validate_job_exists(job_id) do
        :ok ->
          :ok

        {:error, :job_not_found} ->
          raise ArgumentError, "Cannot create artifact: job_id '#{job_id}' does not exist"
      end
    end

    artifact_id = generate_artifact_id()
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    artifact = %__MODULE__{
      id: artifact_id,
      session_id: session_id,
      job_id: job_id,
      kind: kind,
      payload: payload,
      timestamp: now,
      tags: tags
    }

    store_artifact(artifact)

    Logger.debug("Emitted artifact #{artifact_id} for session #{session_id}",
      kind: kind,
      job_id: job_id,
      tags: tags
    )

    {:ok, artifact}
  end

  @doc """
  Get artifact by ID.
  """
  @spec get(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get(artifact_id) when is_binary(artifact_id) do
    case :ets.lookup(@ets_table, artifact_id) do
      [{^artifact_id, artifact}] -> {:ok, artifact}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all artifacts for a session.

  Returns artifacts sorted by timestamp (newest first).
  """
  @spec list_for_session(String.t()) :: [t()]
  def list_for_session(session_id) when is_binary(session_id) do
    @ets_session_index
    |> :ets.lookup(session_id)
    |> Enum.map(fn {_session_id, artifact_id} ->
      [{^artifact_id, artifact}] = :ets.lookup(@ets_table, artifact_id)
      artifact
    end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
  end

  @doc """
  List artifacts for a specific job.

  Returns artifacts sorted by timestamp (newest first).
  """
  @spec list_for_job(String.t()) :: [t()]
  def list_for_job(job_id) when is_binary(job_id) do
    @ets_job_index
    |> :ets.lookup(job_id)
    |> Enum.map(fn {_job_id, artifact_id} ->
      [{^artifact_id, artifact}] = :ets.lookup(@ets_table, artifact_id)
      artifact
    end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
  end

  @doc """
  List artifacts with filters.

  ## Filters

  - `:kind` - Filter by artifact kind
  - `:tags` - Filter by tags (any match)
  - `:since` - Filter by timestamp (artifacts since datetime)
  - `:until` - Filter by timestamp (artifacts until datetime)
  - `:limit` - Limit number of results

  ## Examples

      # Recent agent results
      Artifact.list(session_id, kind: :agent_result, since: ~U[2025-01-01 00:00:00Z])

      # High-priority artifacts
      Artifact.list(session_id, tags: ["high-priority"], limit: 10)

  """
  @spec list(String.t(), keyword()) :: [t()]
  def list(session_id, filters \\ []) when is_binary(session_id) and is_list(filters) do
    session_id
    |> list_for_session()
    |> apply_filters(filters)
  end

  @doc """
  Count artifacts for a session.
  """
  @spec count_for_session(String.t()) :: non_neg_integer()
  def count_for_session(session_id) when is_binary(session_id) do
    @ets_session_index
    |> :ets.lookup(session_id)
    |> length()
  end

  @doc """
  Count artifacts for a job.
  """
  @spec count_for_job(String.t()) :: non_neg_integer()
  def count_for_job(job_id) when is_binary(job_id) do
    @ets_job_index
    |> :ets.lookup(job_id)
    |> length()
  end

  @doc """
  Delete artifact by ID.

  Removes from all indexes.
  """
  @spec delete(String.t()) :: :ok | {:error, :not_found}
  def delete(artifact_id) when is_binary(artifact_id) do
    case :ets.lookup(@ets_table, artifact_id) do
      [{^artifact_id, artifact}] ->
        # Remove from primary table
        :ets.delete(@ets_table, artifact_id)

        # Remove from session index
        :ets.delete_object(@ets_session_index, {artifact.session_id, artifact_id})

        # Remove from job index if job_id exists
        if artifact.job_id do
          :ets.delete_object(@ets_job_index, {artifact.job_id, artifact_id})
        end

        Logger.debug("Deleted artifact #{artifact_id}")
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Clear all artifacts for a session.

  Useful for cleanup after session completion.
  """
  @spec clear_session_artifacts(String.t()) :: non_neg_integer()
  def clear_session_artifacts(session_id) when is_binary(session_id) do
    artifacts = list_for_session(session_id)

    Enum.each(artifacts, fn artifact ->
      delete(artifact.id)
    end)

    length(artifacts)
  end

  # Private Functions

  @spec generate_artifact_id() :: String.t()
  defp generate_artifact_id do
    "artifact-" <> Ecto.UUID.generate()
  end

  @spec store_artifact(t()) :: :ok
  defp store_artifact(%__MODULE__{} = artifact) do
    # Store in primary table
    :ets.insert(@ets_table, {artifact.id, artifact})

    # Insert into session index
    :ets.insert(@ets_session_index, {artifact.session_id, artifact.id})

    # Insert into job index if job_id exists
    if artifact.job_id do
      :ets.insert(@ets_job_index, {artifact.job_id, artifact.id})
    end

    :ok
  end

  @spec apply_filters([t()], keyword()) :: [t()]
  defp apply_filters(artifacts, []), do: artifacts

  defp apply_filters(artifacts, [{:kind, kind} | rest]) do
    artifacts
    |> Enum.filter(&(&1.kind == kind))
    |> apply_filters(rest)
  end

  defp apply_filters(artifacts, [{:tags, filter_tags} | rest]) when is_list(filter_tags) do
    artifacts
    |> Enum.filter(fn artifact ->
      Enum.any?(filter_tags, &(&1 in artifact.tags))
    end)
    |> apply_filters(rest)
  end

  defp apply_filters(artifacts, [{:since, since_datetime} | rest]) do
    artifacts
    |> Enum.filter(fn artifact ->
      DateTime.compare(artifact.timestamp, since_datetime) != :lt
    end)
    |> apply_filters(rest)
  end

  defp apply_filters(artifacts, [{:until, until_datetime} | rest]) do
    artifacts
    |> Enum.filter(fn artifact ->
      DateTime.compare(artifact.timestamp, until_datetime) != :gt
    end)
    |> apply_filters(rest)
  end

  defp apply_filters(artifacts, [{:limit, limit} | rest]) when is_integer(limit) and limit > 0 do
    artifacts
    |> Enum.take(limit)
    |> apply_filters(rest)
  end

  defp apply_filters(artifacts, [_unknown_filter | rest]) do
    # Ignore unknown filters
    apply_filters(artifacts, rest)
  end

  # INVARIANT VALIDATION FUNCTIONS

  @spec validate_session_exists(String.t()) :: :ok | {:error, :session_not_found}
  defp validate_session_exists(session_id) do
    case Session.load(session_id) do
      {:ok, _session} -> :ok
      {:error, :not_found} -> {:error, :session_not_found}
    end
  end

  @spec validate_job_exists(String.t()) :: :ok | {:error, :job_not_found}
  defp validate_job_exists(job_id) do
    case Job.get(job_id) do
      {:ok, _job} -> :ok
      {:error, :not_found} -> {:error, :job_not_found}
    end
  end
end
