defmodule Prismatic.Agents.Validation.DatabaseIntegration do
  @moduledoc """
  Database Integration for Validation Pipeline Orchestration State.

  This module provides comprehensive database integration for storing and retrieving
  validation orchestration state, including sessions, results, workflows, and
  performance metrics with full audit trail support.

  ## Features

  - **Session Management**: Store and track validation sessions with complete lifecycle
  - **Result Persistence**: Store validation results from all agents with metadata
  - **Workflow State**: Persist workflow definitions and execution state
  - **Performance Metrics**: Store orchestration performance data for analysis
  - **Audit Trail**: Complete audit trail of all orchestration operations
  - **Query Interface**: Rich query interface for retrieving orchestration data
  - **Data Integrity**: Ensure data consistency and referential integrity

  ## Usage

      # Store validation session
      {:ok, session} = DatabaseIntegration.create_session(session_attrs)

      # Store validation result
      {:ok, result} = DatabaseIntegration.store_result(request_id, agent_result)

      # Query sessions by investigation
      {:ok, sessions} = DatabaseIntegration.get_sessions_by_investigation(investigation_id)

      # Get orchestration metrics
      {:ok, metrics} = DatabaseIntegration.get_orchestration_metrics(time_range)
  """

  require Logger

  alias PrismaticCore.Schema.{
    ValidationSession,
    ValidationRequest,
    ValidationResult,
    ValidationAuditLog,
    PrologValidation,
    Lean4Validation,
    NablaConfidenceScore
  }

  alias Ecto.Multi
  alias Prismatic.Repo

  ## Session Management

  @doc """
  Creates a new validation session.
  """
  @spec create_session(map()) :: {:ok, ValidationSession.t()} | {:error, Ecto.Changeset.t()}
  def create_session(session_attrs) do
    session_attrs
    |> ValidationSession.create_changeset()
    |> Repo.insert()
    |> case do
      {:ok, session} ->
        Logger.info("Created validation session: #{session.id}")
        {:ok, session}

      {:error, changeset} ->
        Logger.error("Failed to create validation session: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Updates a validation session.
  """
  @spec update_session(ValidationSession.t(), map()) ::
          {:ok, ValidationSession.t()} | {:error, Ecto.Changeset.t()}
  @spec update_session(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_session(session, updates) do
    session
    |> ValidationSession.changeset(updates)
    |> Repo.update()
    |> case do
      {:ok, updated_session} ->
        Logger.debug("Updated validation session: #{session.id}")
        {:ok, updated_session}

      {:error, changeset} ->
        Logger.error("Failed to update validation session: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Completes a validation session.
  """
  @spec complete_session(ValidationSession.t(), map()) ::
          {:ok, ValidationSession.t()} | {:error, Ecto.Changeset.t()}
  @spec complete_session(term(), term()) :: term()
  def complete_session(session, final_metadata \\ %{}) do
    session
    |> ValidationSession.complete_session_changeset(final_metadata)
    |> Repo.update()
    |> case do
      {:ok, completed_session} ->
        Logger.info("Completed validation session: #{session.id}")
        {:ok, completed_session}

      {:error, changeset} ->
        Logger.error("Failed to complete validation session: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  ## Request Management

  @doc """
  Creates a validation request.
  """
  @spec create_request(map()) :: {:ok, ValidationRequest.t()} | {:error, Ecto.Changeset.t()}
  def create_request(request_attrs) do
    request_attrs
    |> ValidationRequest.create_changeset()
    |> Repo.insert()
    |> case do
      {:ok, request} ->
        Logger.debug("Created validation request: #{request.id}")
        {:ok, request}

      {:error, changeset} ->
        Logger.error("Failed to create validation request: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Starts a validation request.
  """
  @spec start_request(ValidationRequest.t()) ::
          {:ok, ValidationRequest.t()} | {:error, Ecto.Changeset.t()}
  @spec start_request(term()) :: {:ok, pid()} | {:error, term()}
  def start_request(request) do
    request
    |> ValidationRequest.start_request_changeset()
    |> Repo.update()
    |> case do
      {:ok, started_request} ->
        Logger.debug("Started validation request: #{request.id}")
        {:ok, started_request}

      {:error, changeset} ->
        Logger.error("Failed to start validation request: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Completes a validation request.
  """
  @spec complete_request(ValidationRequest.t(), map()) ::
          {:ok, ValidationRequest.t()} | {:error, Ecto.Changeset.t()}
  @spec complete_request(term(), term()) :: term()
  def complete_request(request, final_metadata \\ %{}) do
    request
    |> ValidationRequest.complete_request_changeset(final_metadata)
    |> Repo.update()
    |> case do
      {:ok, completed_request} ->
        Logger.debug("Completed validation request: #{request.id}")
        {:ok, completed_request}

      {:error, changeset} ->
        Logger.error("Failed to complete validation request: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  ## Result Storage

  @doc """
  Stores a validation result from an agent.
  """
  @spec store_result(String.t(), atom(), String.t(), map(), keyword()) ::
          {:ok, ValidationResult.t()} | {:error, Ecto.Changeset.t()}
  @spec store_result(term(), term(), term(), term(), term()) :: term()
  def store_result(request_id, validator_type, agent_id, result_data, opts \\ []) do
    confidence_score = Keyword.get(opts, :confidence_score, 0.5)
    execution_time_ms = Keyword.get(opts, :execution_time_ms, 0)
    memory_usage_mb = Keyword.get(opts, :memory_usage_mb)
    cpu_time_ms = Keyword.get(opts, :cpu_time_ms)
    proof_steps = Keyword.get(opts, :proof_steps)
    metadata = Keyword.get(opts, :metadata, %{})

    result_changeset =
      ValidationResult.success_changeset(
        request_id,
        validator_type,
        agent_id,
        result_data,
        confidence_score,
        execution_time_ms,
        memory_usage_mb: memory_usage_mb,
        cpu_time_ms: cpu_time_ms,
        proof_steps: proof_steps,
        metadata: metadata
      )

    Multi.new()
    |> Multi.insert(:validation_result, result_changeset)
    |> Multi.run(:agent_specific_result, fn repo, %{validation_result: result} ->
      store_agent_specific_result(repo, result, validator_type, result_data, opts)
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{validation_result: result}} ->
        Logger.debug("Stored validation result: #{result.id}")
        {:ok, result}

      {:error, _operation, changeset, _changes} ->
        Logger.error("Failed to store validation result: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Stores a failed validation result.
  """
  @spec store_failure_result(String.t(), atom(), String.t(), map(), integer(), keyword()) ::
          {:ok, ValidationResult.t()} | {:error, Ecto.Changeset.t()}
  def store_failure_result(
        request_id,
        validator_type,
        agent_id,
        error_details,
        execution_time_ms,
        opts \\ []
      ) do
    warnings = Keyword.get(opts, :warnings)
    metadata = Keyword.get(opts, :metadata, %{})

    ValidationResult.failure_changeset(
      request_id,
      validator_type,
      agent_id,
      error_details,
      execution_time_ms,
      warnings: warnings,
      metadata: metadata
    )
    |> Repo.insert()
    |> case do
      {:ok, result} ->
        Logger.debug("Stored validation failure result: #{result.id}")
        {:ok, result}

      {:error, changeset} ->
        Logger.error("Failed to store validation failure result: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  ## Query Interface

  @doc """
  Gets validation sessions by investigation ID.
  """
  @spec get_sessions_by_investigation(String.t()) ::
          {:ok, list(ValidationSession.t())} | {:error, term()}
  @spec get_sessions_by_investigation(term()) :: {:ok, term()} | {:error, term()}
  def get_sessions_by_investigation(investigation_id) do
    import Ecto.Query

    try do
      sessions =
        ValidationSession
        |> where(
          [s],
          fragment("?->>'investigation_id' = ?", s.session_metadata, ^investigation_id)
        )
        |> order_by([s], desc: s.inserted_at)
        |> limit(1000)
        |> Repo.all()

      {:ok, sessions}
    rescue
      error ->
        Logger.error("Failed to query sessions by investigation: #{inspect(error)}")
        {:error, {:query_failed, error}}
    end
  end

  @doc """
  Gets validation session with all related data.
  """
  @spec get_session_with_data(String.t()) :: {:ok, ValidationSession.t()} | {:error, term()}
  def get_session_with_data(session_id) do
    import Ecto.Query

    try do
      session =
        ValidationSession
        |> where([s], s.id == ^session_id)
        |> preload(
          validation_requests: [
            :audit_logs,
            validation_results: [
              :prolog_validation,
              :lean4_validation,
              :nabla_confidence_score
            ]
          ],
          validation_chains: []
        )
        |> Repo.one()

      case session do
        nil -> {:error, :session_not_found}
        session -> {:ok, session}
      end
    rescue
      error ->
        Logger.error("Failed to get session with data: #{inspect(error)}")
        {:error, {:query_failed, error}}
    end
  end

  @doc """
  Gets orchestration performance metrics.
  """
  @spec get_orchestration_metrics(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_orchestration_metrics(time_range, opts \\ []) do
    try do
      since_datetime = calculate_since_datetime(time_range)
      include_agent_breakdown = Keyword.get(opts, :include_agent_breakdown, true)

      session_metrics = get_session_metrics(since_datetime)
      result_metrics = get_result_metrics(since_datetime)

      agent_metrics =
        if include_agent_breakdown do
          get_agent_metrics(since_datetime)
        else
          %{}
        end

      metrics = %{
        time_range: time_range,
        since: since_datetime,
        sessions: session_metrics,
        results: result_metrics,
        agents: agent_metrics,
        calculated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, metrics}
    rescue
      error ->
        Logger.error("Failed to get orchestration metrics: #{inspect(error)}")
        {:error, {:query_failed, error}}
    end
  end

  @doc """
  Logs a validation audit event.
  """
  @spec log_audit_event(atom(), String.t() | nil, String.t() | nil, map()) ::
          {:ok, map()} | {:error, term()}
  @spec log_audit_event(term(), term()) :: term()
  def log_audit_event(event_type, request_id \\ nil, session_id \\ nil, event_data) do
    # For now, just log the audit event - full audit integration would be in prismatic_web
    audit_info = %{
      event_type: event_type,
      request_id: request_id,
      session_id: session_id,
      event_data: event_data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      source: "validation_orchestrator"
    }

    Logger.info("Audit event: #{event_type} - #{inspect(audit_info)}")
    {:ok, audit_info}
  end

  ## Private Helper Functions

  defp store_agent_specific_result(repo, validation_result, validator_type, result_data, opts) do
    case validator_type do
      :prolog ->
        store_prolog_validation(repo, validation_result, result_data, opts)

      :lean4 ->
        store_lean4_validation(repo, validation_result, result_data, opts)

      :nabla_infinity ->
        store_nabla_confidence_score(repo, validation_result, result_data, opts)

      :orchestrator ->
        {:ok, :no_agent_specific_data}

      _ ->
        {:error, {:unsupported_validator_type, validator_type}}
    end
  end

  defp store_prolog_validation(repo, validation_result, result_data, opts) do
    facts = Map.get(result_data, "facts_loaded", %{})
    rules = Map.get(result_data, "rules_loaded", %{})
    queries = Map.get(result_data, "queries_executed", %{})
    logical_consistency = Map.get(result_data, "logical_consistency", false)

    prolog_changeset =
      PrologValidation.success_changeset(
        validation_result.id,
        facts,
        rules,
        queries,
        logical_consistency,
        contradictions: Map.get(result_data, "contradictions", %{}),
        inferred_facts: Map.get(result_data, "inferred_facts", %{}),
        inference_chain: Map.get(result_data, "inference_chain", %{}),
        prolog_session_id: Keyword.get(opts, :prolog_session_id),
        query_count: Map.get(result_data, "query_count", 0),
        inference_steps: Map.get(result_data, "inference_steps", 0)
      )

    repo.insert(prolog_changeset)
  end

  defp store_lean4_validation(repo, validation_result, result_data, opts) do
    theorems_attempted = Map.get(result_data, "theorems_attempted", %{})
    theorems_proven = Map.get(result_data, "theorems_proven", 0)
    theorems_failed = Map.get(result_data, "theorems_failed", 0)

    lean4_changeset =
      Lean4Validation.success_changeset(
        validation_result.id,
        theorems_attempted,
        theorems_proven,
        theorems_failed,
        mathlib_version: Keyword.get(opts, :mathlib_version),
        lean_version: Keyword.get(opts, :lean_version),
        formal_proofs: Map.get(result_data, "formal_proofs", %{}),
        type_check_results: Map.get(result_data, "type_check_results", %{}),
        proof_certificates: Map.get(result_data, "proof_certificates", %{}),
        verification_time_ms: Map.get(result_data, "verification_time_ms", 0)
      )

    repo.insert(lean4_changeset)
  end

  defp store_nabla_confidence_score(repo, validation_result, result_data, _opts) do
    evidence_processed = Map.get(result_data, "evidence_processed", %{})
    overall_confidence = Map.get(result_data, "overall_confidence", 0.0)

    nabla_changeset =
      NablaConfidenceScore.success_changeset(
        validation_result.id,
        evidence_processed,
        overall_confidence,
        individual_scores: Map.get(result_data, "individual_scores", []),
        uncertainty_analysis: Map.get(result_data, "uncertainty_analysis", %{}),
        meta_confidence: Map.get(result_data, "meta_confidence"),
        bayesian_updates: Map.get(result_data, "bayesian_updates", []),
        confidence_intervals: Map.get(result_data, "confidence_intervals", %{}),
        scoring_method: Map.get(result_data, "scoring_method", "bayesian"),
        computation_time_ms: Map.get(result_data, "computation_time_ms", 0)
      )

    repo.insert(nabla_changeset)
  end

  defp get_session_metrics(since_datetime) do
    import Ecto.Query

    session_stats =
      ValidationSession
      |> where([s], s.inserted_at >= ^since_datetime)
      |> select([s], %{
        total_sessions: count(s.id),
        completed_sessions: count(s.id) |> filter(s.status == :completed),
        failed_sessions: count(s.id) |> filter(s.status == :failed),
        cancelled_sessions: count(s.id) |> filter(s.status == :cancelled),
        avg_duration_minutes:
          avg(fragment("EXTRACT(EPOCH FROM (? - ?)) / 60", s.completed_at, s.started_at))
      })
      |> Repo.one()

    session_stats ||
      %{
        total_sessions: 0,
        completed_sessions: 0,
        failed_sessions: 0,
        cancelled_sessions: 0,
        avg_duration_minutes: 0.0
      }
  end

  defp get_result_metrics(since_datetime) do
    import Ecto.Query

    result_stats =
      ValidationResult
      |> where([r], r.inserted_at >= ^since_datetime)
      |> select([r], %{
        total_results: count(r.id),
        successful_results: count(r.id) |> filter(r.status == :success),
        failed_results: count(r.id) |> filter(r.status == :failure),
        partial_results: count(r.id) |> filter(r.status == :partial),
        avg_execution_time_ms: avg(r.execution_time_ms),
        avg_confidence_score: avg(r.confidence_score)
      })
      |> Repo.one()

    result_stats ||
      %{
        total_results: 0,
        successful_results: 0,
        failed_results: 0,
        partial_results: 0,
        avg_execution_time_ms: 0.0,
        avg_confidence_score: 0.0
      }
  end

  defp get_agent_metrics(since_datetime) do
    import Ecto.Query

    agent_stats =
      ValidationResult
      |> where([r], r.inserted_at >= ^since_datetime)
      |> group_by([r], r.validator_type)
      |> select([r], %{
        validator_type: r.validator_type,
        total_validations: count(r.id),
        successful_validations: count(r.id) |> filter(r.status == :success),
        avg_execution_time_ms: avg(r.execution_time_ms),
        avg_confidence_score: avg(r.confidence_score),
        avg_memory_usage_mb: avg(r.memory_usage_mb)
      })
      |> limit(1000)
      |> Repo.all()

    Enum.reduce(agent_stats, %{}, fn stat, acc ->
      Map.put(acc, stat.validator_type, Map.delete(stat, :validator_type))
    end)
  end

  defp calculate_since_datetime(time_range) do
    case time_range do
      "1h" -> DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -1, :hour)
      "24h" -> DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -24, :hour)
      "7d" -> DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -7, :day)
      "30d" -> DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -30, :day)
      "all" -> ~U[2020-01-01 00:00:00Z]
      _ -> DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -24, :hour)
    end
  end

  ## Batch Operations

  @doc """
  Creates multiple validation requests in a transaction.
  """
  @spec create_batch_requests(String.t(), list(map())) ::
          {:ok, list(ValidationRequest.t())} | {:error, term()}
  @spec create_batch_requests(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_batch_requests(session_id, request_specs) do
    multi =
      Enum.with_index(request_specs)
      |> Enum.reduce(Multi.new(), fn {request_spec, index}, multi ->
        request_attrs = Map.put(request_spec, :session_id, session_id)
        changeset = ValidationRequest.create_changeset(request_attrs)
        Multi.insert(multi, {:request, index}, changeset)
      end)

    case Repo.transaction(multi) do
      {:ok, results} ->
        requests =
          results
          |> Enum.filter(fn
            {{:request, _}, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {_, request} -> request end)
          |> Enum.sort_by(& &1.inserted_at)

        Logger.info("Created #{length(requests)} validation requests in batch")
        {:ok, requests}

      {:error, operation, changeset, _changes} ->
        Logger.error("Failed to create batch requests: #{inspect(changeset.errors)}")
        {:error, {:batch_creation_failed, operation, changeset.errors}}
    end
  end

  @doc """
  Cleans up old validation data based on retention policy.
  """
  @spec cleanup_old_data(integer(), keyword()) :: {:ok, map()} | {:error, term()}
  def cleanup_old_data(retention_days, opts \\ []) do
    cutoff_date =
      DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -retention_days, :day)

    dry_run = Keyword.get(opts, :dry_run, false)

    try do
      cleanup_stats =
        if dry_run do
          calculate_cleanup_stats(cutoff_date)
        else
          perform_cleanup(cutoff_date)
        end

      Logger.info("Cleanup completed: #{inspect(cleanup_stats)}")
      {:ok, cleanup_stats}
    rescue
      error ->
        Logger.error("Cleanup failed: #{inspect(error)}")
        {:error, {:cleanup_failed, error}}
    end
  end

  defp calculate_cleanup_stats(cutoff_date) do
    import Ecto.Query

    %{
      sessions_to_delete:
        ValidationSession |> where([s], s.inserted_at < ^cutoff_date) |> Repo.aggregate(:count),
      results_to_delete:
        ValidationResult |> where([r], r.inserted_at < ^cutoff_date) |> Repo.aggregate(:count),
      audit_logs_to_delete:
        ValidationAuditLog |> where([a], a.inserted_at < ^cutoff_date) |> Repo.aggregate(:count),
      dry_run: true
    }
  end

  defp perform_cleanup(cutoff_date) do
    import Ecto.Query

    audit_deleted =
      ValidationAuditLog |> where([a], a.inserted_at < ^cutoff_date) |> Repo.delete_all()

    results_deleted =
      ValidationResult |> where([r], r.inserted_at < ^cutoff_date) |> Repo.delete_all()

    sessions_deleted =
      ValidationSession |> where([s], s.inserted_at < ^cutoff_date) |> Repo.delete_all()

    %{
      sessions_deleted: elem(sessions_deleted, 0),
      results_deleted: elem(results_deleted, 0),
      audit_logs_deleted: elem(audit_deleted, 0),
      dry_run: false
    }
  end
end
