defmodule Prismatic.Orchestration.Canonical.Storage do
  @moduledoc """
  Storage abstraction for canonical orchestration.

  Provides unified persistence interface with intelligent routing:
  - **ETS** for ephemeral hot path data
  - **PostgreSQL** for persistent audit trail
  - **PrismaticStorage.Core** for specialized needs

  ## Storage Strategies

  - **Ephemeral** - ETS only (session state, temp artifacts)
  - **Persistent** - PostgreSQL only (audit trail, compliance)
  - **Hybrid** - Both ETS (hot) + PostgreSQL (cold)

  ## Features

  - Intelligent routing based on artifact type/size
  - Referential integrity across storage systems
  - Replay capability from persistent storage
  - Automatic cleanup of ephemeral data

  """

  require Logger

  alias Prismatic.Orchestration.Canonical.Artifact, as: CanonicalArtifact
  alias Prismatic.Orchestration.Canonical.{IRCase, PVMPlan}
  alias Prismatic.Orchestration.{Artifact, Session}

  @doc """
  Persist artifacts with intelligent routing.

  Routes artifacts to appropriate storage backends based on:
  - Artifact type (ephemeral vs persistent)
  - Artifact size (small vs large)
  - Access patterns (hot vs cold)

  ## Parameters

  - `session` - Parent session
  - `artifacts` - List of artifacts to persist

  ## Returns

  - `:ok` - Success
  - `{:error, reason}` - Storage error

  """
  @spec persist_artifacts(Session.t(), [CanonicalArtifact.t()]) :: :ok | {:error, term()}
  def persist_artifacts(%Session{} = session, artifacts) when is_list(artifacts) do
    Logger.info("Persisting artifacts", session_id: session.id, count: length(artifacts))

    # Route each artifact to appropriate storage
    results =
      Enum.map(artifacts, fn artifact ->
        CanonicalArtifact.route_to_storage(artifact)
      end)

    # Check for failures
    case Enum.find(results, &match?({:error, _reason}, &1)) do
      nil ->
        Logger.info("All artifacts persisted", session_id: session.id)
        :ok

      {:error, reason} ->
        Logger.error("Artifact persistence failed", session_id: session.id, reason: reason)
        {:error, reason}
    end
  end

  @doc """
  Load IR Case from storage.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, ir_case}` - Success
  - `{:error, :not_found}` - IR Case not found

  """
  @spec load_ir_case(String.t()) :: {:ok, IRCase.t()} | {:error, :not_found}
  def load_ir_case(session_id) when is_binary(session_id) do
    # For MVP, this is a placeholder
    # In production, this would query from storage

    Logger.debug("Loading IR Case", session_id: session_id)
    {:error, :not_found}
  end

  @doc """
  Load PVM Plan from storage.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, plan}` - Success
  - `{:error, :not_found}` - Plan not found

  """
  @spec load_plan(String.t()) :: {:ok, PVMPlan.t()} | {:error, :not_found}
  def load_plan(session_id) when is_binary(session_id) do
    # For MVP, this is a placeholder
    # In production, this would query from storage

    Logger.debug("Loading PVM Plan", session_id: session_id)
    {:error, :not_found}
  end

  @doc """
  Load artifacts from storage.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, artifacts}` - Success
  - `{:error, :not_found}` - No artifacts found

  """
  @spec load_artifacts(String.t()) :: {:ok, [CanonicalArtifact.t()]} | {:error, :not_found}
  def load_artifacts(session_id) when is_binary(session_id) do
    Logger.debug("Loading artifacts", session_id: session_id)

    # Load from ETS (hot path)
    case Artifact.list_for_session(session_id) do
      [] ->
        # No artifacts in ETS, try PostgreSQL
        load_artifacts_from_postgresql(session_id)

      ets_artifacts ->
        # Convert ETS artifacts to canonical format
        canonical_artifacts = Enum.map(ets_artifacts, &convert_to_canonical/1)
        {:ok, canonical_artifacts}
    end
  end

  @doc """
  Save IR Case to storage.

  ## Parameters

  - `ir_case` - IR Case to save

  ## Returns

  - `:ok` - Success
  - `{:error, reason}` - Storage error

  """
  @spec save_ir_case(IRCase.t()) :: :ok | {:error, term()}
  def save_ir_case(%IRCase{} = ir_case) do
    # For MVP, this is a placeholder
    # In production, this would persist to storage

    Logger.debug("Saving IR Case", case_id: ir_case.case_id)
    :ok
  end

  @doc """
  Save PVM Plan to storage.

  ## Parameters

  - `plan` - PVM Plan to save

  ## Returns

  - `:ok` - Success
  - `{:error, reason}` - Storage error

  """
  @spec save_plan(PVMPlan.t()) :: :ok | {:error, term()}
  def save_plan(%PVMPlan{} = plan) do
    # For MVP, this is a placeholder
    # In production, this would persist to storage

    Logger.debug("Saving PVM Plan", plan_id: plan.plan_id)
    :ok
  end

  @doc """
  Clean up ephemeral data for session.

  Removes ETS data while preserving PostgreSQL audit trail.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `non_neg_integer()` - Number of artifacts cleaned

  """
  @spec cleanup_ephemeral_data(String.t()) :: non_neg_integer()
  def cleanup_ephemeral_data(session_id) when is_binary(session_id) do
    Logger.info("Cleaning ephemeral data", session_id: session_id)

    # Clear ETS artifacts
    artifacts_cleared = Artifact.clear_session_artifacts(session_id)

    Logger.info("Ephemeral data cleaned",
      session_id: session_id,
      artifacts_cleared: artifacts_cleared
    )

    artifacts_cleared
  end

  # === Private Implementation ===

  @spec load_artifacts_from_postgresql(String.t()) ::
          {:ok, [CanonicalArtifact.t()]} | {:error, :not_found}
  defp load_artifacts_from_postgresql(session_id) do
    # For MVP, this is a placeholder
    # In production, this would query Investigations.IRResult

    Logger.debug("Loading artifacts from PostgreSQL", session_id: session_id)
    {:error, :not_found}
  end

  @spec convert_to_canonical(Artifact.t()) :: CanonicalArtifact.t()
  defp convert_to_canonical(ets_artifact) do
    %CanonicalArtifact{
      artifact_id: ets_artifact.id,
      session_id: ets_artifact.session_id,
      case_id: nil,
      plan_id: nil,
      job_id: ets_artifact.job_id,
      type: ets_artifact.kind,
      payload: ets_artifact.payload,
      lineage: %{
        session: ets_artifact.session_id,
        case: nil,
        plan: nil,
        job: ets_artifact.job_id
      },
      created_at: ets_artifact.timestamp,
      updated_at: nil
    }
  end
end
