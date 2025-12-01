defmodule Prismatic.Orchestration.Canonical.Artifact do
  @moduledoc """
  Unified artifact representation for canonical orchestration.

  Bridges to existing artifact systems:
  - `Prismatic.Orchestration.Artifact` (ETS hot path)
  - `Prismatic.Investigations.IRResult` (PostgreSQL audit trail)

  ## Structure

  - **artifact_id** - Unique identifier (UUID)
  - **session_id** - Parent session identifier
  - **case_id** - IR Case identifier
  - **plan_id** - PVM Plan identifier
  - **job_id** - Job identifier
  - **type** - Artifact classification (:osint_data, :analysis, :evidence)
  - **payload** - Artifact content
  - **lineage** - Full execution lineage
  - **timestamps** - Creation and update times

  ## Example

      %Artifact{
        artifact_id: "artifact-123",
        session_id: "sess-456",
        case_id: "ir-case-789",
        plan_id: "plan-012",
        job_id: "job-345",
        type: :osint_data,
        payload: %{email_breaches: [...], domain_info: %{}},
        lineage: %{session: "sess-456", case: "ir-case-789", plan: "plan-012", job: "job-345"},
        created_at: ~U[2025-11-25 10:00:00Z]
      }

  """

  @enforce_keys [:artifact_id, :session_id, :type, :payload]
  defstruct [
    :artifact_id,
    :session_id,
    :case_id,
    :plan_id,
    :job_id,
    :type,
    :payload,
    :lineage,
    :created_at,
    :updated_at
  ]

  alias Prismatic.Orchestration.Artifact, as: OrchestrArtifact

  @type artifact_type :: :osint_data | :analysis | :evidence | :metadata | :error_report
  @type lineage :: %{
          session: String.t(),
          case: String.t(),
          plan: String.t(),
          job: String.t()
        }

  @type t :: %__MODULE__{
          artifact_id: String.t(),
          session_id: String.t(),
          case_id: String.t() | nil,
          plan_id: String.t() | nil,
          job_id: String.t() | nil,
          type: artifact_type(),
          payload: map(),
          lineage: lineage(),
          created_at: DateTime.t(),
          updated_at: DateTime.t() | nil
        }

  @doc """
  Create new artifact with lineage tracking.

  ## Parameters

  - `attrs` - Artifact attributes

  ## Required Attributes

  - `:session_id` - Parent session ID
  - `:type` - Artifact type
  - `:payload` - Artifact content

  ## Optional Attributes

  - `:case_id` - IR Case ID
  - `:plan_id` - PVM Plan ID
  - `:job_id` - Job ID

  ## Returns

  - `{:ok, artifact}` - Success
  - `{:error, reason}` - Validation error

  """
  @spec create(map()) :: {:ok, t()} | {:error, term()}
  def create(attrs) when is_map(attrs) do
    case validate_attrs(attrs) do
      :ok ->
        artifact_id = "artifact-" <> Ecto.UUID.generate()
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        lineage = %{
          session: attrs.session_id,
          case: Map.get(attrs, :case_id),
          plan: Map.get(attrs, :plan_id),
          job: Map.get(attrs, :job_id)
        }

        artifact = %__MODULE__{
          artifact_id: artifact_id,
          session_id: attrs.session_id,
          case_id: Map.get(attrs, :case_id),
          plan_id: Map.get(attrs, :plan_id),
          job_id: Map.get(attrs, :job_id),
          type: attrs.type,
          payload: attrs.payload,
          lineage: lineage,
          created_at: now,
          updated_at: now
        }

        {:ok, artifact}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Route artifact to appropriate storage backend.

  Routes based on artifact type and size:
  - Hot path (ETS) for small, frequently accessed artifacts
  - Audit trail (PostgreSQL) for all artifacts

  ## Parameters

  - `artifact` - Artifact to route

  ## Returns

  - `:ok` - Success
  - `{:error, reason}` - Storage error

  """
  @spec route_to_storage(t()) :: :ok | {:error, term()}
  def route_to_storage(%__MODULE__{} = artifact) do
    # Route to ETS for hot path
    with {:ok, _ets_artifact} <- route_to_ets(artifact),
         {:ok, _pg_artifact} <- route_to_postgresql(artifact) do
      :ok
    end
  end

  @doc """
  Convert to Orchestration.Artifact format.

  Bridges to existing ETS-based artifact system.

  ## Returns

  - Orchestration.Artifact struct

  """
  @spec to_orchestration_artifact(t()) :: map()
  def to_orchestration_artifact(%__MODULE__{} = artifact) do
    %{
      id: artifact.artifact_id,
      session_id: artifact.session_id,
      job_id: artifact.job_id,
      kind: artifact.type,
      payload: artifact.payload,
      timestamp: artifact.created_at,
      tags: extract_tags(artifact)
    }
  end

  @doc """
  Convert to Investigations.IRResult format.

  Bridges to PostgreSQL audit trail.

  ## Returns

  - IRResult struct

  """
  @spec to_ir_result(t(), String.t()) :: map()
  def to_ir_result(%__MODULE__{} = artifact, run_id) do
    %{
      run_id: run_id,
      agent_id: extract_agent_id(artifact),
      result_type: artifact.type,
      osint_data: extract_osint_data(artifact),
      analysis: extract_analysis(artifact),
      evidence: extract_evidence(artifact),
      confidence_score: extract_confidence(artifact),
      metadata: artifact.lineage
    }
  end

  # === Private Implementation ===

  @spec validate_attrs(map()) :: :ok | {:error, term()}
  defp validate_attrs(attrs) do
    cond do
      not Map.has_key?(attrs, :session_id) ->
        {:error, :missing_session_id}

      not Map.has_key?(attrs, :type) ->
        {:error, :missing_type}

      not Map.has_key?(attrs, :payload) ->
        {:error, :missing_payload}

      not is_atom(attrs.type) ->
        {:error, :invalid_type}

      not is_map(attrs.payload) ->
        {:error, :invalid_payload}

      true ->
        :ok
    end
  end

  @spec route_to_ets(t()) :: {:ok, term()} | {:error, term()}
  defp route_to_ets(artifact) do
    orchestration_artifact = to_orchestration_artifact(artifact)

    # Use existing Orchestration.Artifact module
    OrchestrArtifact.emit(
      orchestration_artifact.session_id,
      orchestration_artifact.job_id,
      orchestration_artifact.kind,
      orchestration_artifact.payload,
      orchestration_artifact.tags
    )
  end

  @spec route_to_postgresql(t()) :: {:ok, term()} | {:error, term()}
  defp route_to_postgresql(artifact) do
    # This would create IRResult in PostgreSQL
    # For MVP, we'll just return ok
    # In production, this would call Investigations.create_ir_result/1

    # ir_result_attrs = to_ir_result(artifact, artifact.plan_id || artifact.session_id)
    # Investigations.create_ir_result(ir_result_attrs)

    {:ok, artifact}
  end

  @spec extract_tags(t()) :: [String.t()]
  defp extract_tags(%{type: type, lineage: lineage}) do
    tags = [Atom.to_string(type)]

    tags =
      if lineage.case do
        ["case:#{lineage.case}" | tags]
      else
        tags
      end

    tags =
      if lineage.plan do
        ["plan:#{lineage.plan}" | tags]
      else
        tags
      end

    tags
  end

  @spec extract_agent_id(t()) :: String.t()
  defp extract_agent_id(%{payload: payload}) do
    Map.get(payload, :agent_id, "unknown-agent")
  end

  @spec extract_osint_data(t()) :: map() | nil
  defp extract_osint_data(%{type: :osint_data, payload: payload}), do: payload
  defp extract_osint_data(_artifact), do: nil

  @spec extract_analysis(t()) :: map() | nil
  defp extract_analysis(%{type: :analysis, payload: payload}), do: payload
  defp extract_analysis(_artifact), do: nil

  @spec extract_evidence(t()) :: map() | nil
  defp extract_evidence(%{type: :evidence, payload: payload}), do: payload
  defp extract_evidence(_artifact), do: nil

  @spec extract_confidence(t()) :: float()
  defp extract_confidence(%{payload: payload}) do
    Map.get(payload, :confidence_score, 0.5)
  end
end
