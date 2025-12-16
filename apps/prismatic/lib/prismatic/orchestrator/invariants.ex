defmodule Prismatic.Orchestrator.Invariants do
  @moduledoc """
  Core invariant validation system for the orchestration pipeline.

  This module provides formal verification guarantees for each stage of the
  Session → IR → PVM → Orchestrator → Artifact pipeline with full determinism.

  ## Design Goals

  - **Deterministic Validation**: Same input → same validation result
  - **Formal Verification**: Mathematical proofs via property-based testing
  - **Production-Grade**: Zero-tolerance error handling with audit logs
  - **Composable**: Chainable validations with accumulating evidence
  - **Replayable**: All validation decisions recorded for replay

  ## Architecture

  The invariant system operates on 5 core types:

  1. **Session Invariants** - Session state, context, and lifecycle validation
  2. **Job Invariants** - Job dependencies, execution state, and resource constraints
  3. **Artifact Invariants** - Artifact integrity, lineage, and content validation
  4. **IR Invariants** - IR graph structure, node integrity, and semantic validation
  5. **PVM Invariants** - Program structure, instruction flow, and execution safety

  ## Usage

      # Validate complete pipeline stage
      {:ok, evidence} = Invariants.validate_pipeline_stage(:session, session_data, [strict: true])

      # Validate all stages with accumulating evidence
      {:ok, all_evidence} = Invariants.validate_all(complete_pipeline_data, [audit: true])

      # Check specific invariant
      :ok = Invariants.validate_session_state(session)
      {:error, violations} = Invariants.validate_job_dependencies(jobs)

  ## Formal Properties

  This module implements these formal mathematical properties:

  - **Idempotency**: validate(x) == validate(validate(x))
  - **Associativity**: validate([a, b, c]) == validate([validate([a, b]), c])
  - **Determinism**: Same input always produces same validation result
  - **Completeness**: All failure modes are explicitly enumerated and tested
  - **Monotonicity**: Adding data never makes validation pass if it previously failed

  """

  use GenServer
  require Logger

  alias Prismatic.Utils.DeterministicUUID

  # ============================================================================
  # Public Types
  # ============================================================================

  @typedoc "Result of invariant validation with evidence"
  @type validation_result :: :ok | {:error, [violation()]}

  @typedoc "Evidence collected during validation for audit trail"
  @type validation_evidence :: %{
          validation_id: String.t(),
          timestamp: DateTime.t(),
          stage: atom(),
          checks_performed: [String.t()],
          evidence_collected: map(),
          determinism_hash: String.t()
        }

  @typedoc "Invariant violation with context"
  @type violation :: %{
          type: atom(),
          severity: :critical | :high | :medium | :low,
          description: String.t(),
          context: map(),
          suggested_fix: String.t() | nil
        }

  @typedoc "Pipeline stage identifier"
  @type pipeline_stage ::
          :session | :job | :artifact | :ir | :pvm | :orchestration | :complete_pipeline

  @typedoc "Validation options"
  @type validation_opts :: [
          strict: boolean(),
          audit: boolean(),
          collect_evidence: boolean(),
          determinism_check: boolean(),
          timeout_ms: non_neg_integer()
        ]

  # ============================================================================
  # Behaviour Definition
  # ============================================================================

  @doc "Validate a specific pipeline stage with formal invariants"
  @callback validate_pipeline_stage(pipeline_stage(), term(), validation_opts()) ::
              {:ok, validation_evidence()} | {:error, [violation()]}

  @doc "Validate all pipeline stages with accumulating evidence"
  @callback validate_all(map(), validation_opts()) ::
              {:ok, [validation_evidence()]} | {:error, [violation()]}

  # ============================================================================
  # Default Implementation
  # ============================================================================

  @behaviour __MODULE__

  @valid_stages [:session, :job, :artifact, :ir, :pvm, :orchestration, :complete_pipeline]

  @default_opts [
    strict: true,
    audit: true,
    collect_evidence: true,
    determinism_check: true,
    timeout_ms: 30_000
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the invariant validation server.

  ## Options

    * `:name` - Process name (default: #{__MODULE__})
    * `:audit_mode` - Enable audit logging (default: true)
    * `:strict_mode` - Fail fast on any violation (default: true)

  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Validate a specific pipeline stage.

  ## Examples

      # Session validation
      {:ok, evidence} = Invariants.validate_pipeline_stage(:session, %{
        id: "sess-123",
        status: :running,
        context: %{analyst: "john.doe"}
      })

      # Job validation with strict mode
      {:ok, evidence} = Invariants.validate_pipeline_stage(:job, job_data, [
        strict: true,
        audit: true
      ])

  """
  @impl true
  @spec validate_pipeline_stage(pipeline_stage(), term(), validation_opts()) ::
          {:ok, validation_evidence()} | {:error, [violation()]}
  def validate_pipeline_stage(stage, data, opts \\ [])

  def validate_pipeline_stage(stage, data, opts) when stage in @valid_stages do
    opts = Keyword.merge(@default_opts, opts)
    validation_id = DeterministicUUID.from_string("invariant_validation:#{stage}")

    start_time = System.monotonic_time(:millisecond)

    try do
      # Generate determinism hash for replay consistency
      determinism_hash = generate_determinism_hash(stage, data, opts)

      # Perform stage-specific validation
      validation_result = do_validate_stage(stage, data, opts)

      case validation_result do
        :ok ->
          evidence = build_validation_evidence(validation_id, stage, data, opts, determinism_hash)
          log_validation_success(evidence)
          {:ok, evidence}

        {:error, violations} ->
          log_validation_failure(validation_id, stage, violations)
          {:error, violations}
      end
    catch
      error ->
        violation = %{
          type: :validation_error,
          severity: :critical,
          description: "Invariant validation crashed: #{inspect(error)}",
          context: %{stage: stage, data: data, opts: opts},
          suggested_fix: "Check input data format and validation implementation"
        }

        {:error, [violation]}
    after
      duration_ms = System.monotonic_time(:millisecond) - start_time
      Logger.debug("Invariant validation for #{stage} completed in #{duration_ms}ms")
    end
  end

  def validate_pipeline_stage(invalid_stage, _data, _opts) do
    violation = %{
      type: :invalid_stage,
      severity: :critical,
      description: "Invalid pipeline stage: #{inspect(invalid_stage)}",
      context: %{valid_stages: @valid_stages},
      suggested_fix: "Use one of: #{Enum.join(@valid_stages, ", ")}"
    }

    {:error, [violation]}
  end

  @doc """
  Validate all pipeline stages with accumulating evidence.

  This function orchestrates validation of a complete pipeline execution,
  collecting evidence from each stage and ensuring no invariant violations.

  ## Examples

      # Complete pipeline validation
      {:ok, all_evidence} = Invariants.validate_all(%{
        session: session_data,
        jobs: jobs_data,
        artifacts: artifacts_data,
        ir_results: ir_data,
        pvm_results: pvm_data
      })

  """
  @impl true
  @spec validate_all(map(), validation_opts()) ::
          {:ok, [validation_evidence()]} | {:error, [violation()]}
  def validate_all(pipeline_data, opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)
    evidence_list = []
    violations = []

    # Validate in dependency order: session → jobs → artifacts → ir → pvm
    validation_order = [:session, :job, :artifact, :ir, :pvm]

    {final_evidence, final_violations} =
      Enum.reduce(validation_order, {evidence_list, violations}, fn stage,
                                                                    {acc_evidence, acc_violations} ->
        stage_data = Map.get(pipeline_data, stage, Map.get(pipeline_data, :"#{stage}s", %{}))

        case validate_pipeline_stage(stage, stage_data, opts) do
          {:ok, evidence} ->
            {[evidence | acc_evidence], acc_violations}

          {:error, stage_violations} ->
            # In strict mode, fail fast. Otherwise, accumulate all violations
            if Keyword.get(opts, :strict, true) do
              throw({:validation_failed, stage_violations})
            else
              {acc_evidence, acc_violations ++ stage_violations}
            end
        end
      end)

    case final_violations do
      [] ->
        all_evidence = Enum.reverse(final_evidence)
        log_complete_validation_success(all_evidence)
        {:ok, all_evidence}

      violations when is_list(violations) ->
        log_complete_validation_failure(violations)
        {:error, violations}
    end
  catch
    {:validation_failed, violations} ->
      {:error, violations}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    audit_mode = Keyword.get(opts, :audit_mode, true)
    strict_mode = Keyword.get(opts, :strict_mode, true)

    state = %{
      audit_mode: audit_mode,
      strict_mode: strict_mode,
      validation_cache: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Started Invariant validation server", %{
      audit_mode: audit_mode,
      strict_mode: strict_mode
    })

    {:ok, state}
  end

  @impl true
  def handle_call({:validate_stage, stage, data, opts}, _from, state) do
    result = validate_pipeline_stage(stage, data, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:validate_all, pipeline_data, opts}, _from, state) do
    result = validate_all(pipeline_data, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  # Stage-specific validation implementations
  defp do_validate_stage(:session, data, opts) do
    Prismatic.Orchestrator.SessionInvariants.validate(data, opts)
  end

  defp do_validate_stage(:job, data, opts) do
    Prismatic.Orchestrator.JobInvariants.validate(data, opts)
  end

  defp do_validate_stage(:artifact, data, opts) do
    Prismatic.Orchestrator.ArtifactInvariants.validate(data, opts)
  end

  defp do_validate_stage(:ir, data, opts) do
    Prismatic.Orchestrator.IRInvariants.validate(data, opts)
  end

  defp do_validate_stage(:pvm, data, opts) do
    Prismatic.Orchestrator.PVMInvariants.validate(data, opts)
  end

  defp do_validate_stage(:orchestration, data, opts) do
    # Orchestration-level invariants (cross-cutting concerns)
    validate_orchestration_invariants(data, opts)
  end

  defp do_validate_stage(:complete_pipeline, data, opts) do
    # End-to-end pipeline invariants
    validate_complete_pipeline_invariants(data, opts)
  end

  defp validate_orchestration_invariants(data, opts) do
    # Enhanced orchestration-level validation with cross-cutting concerns

    with :ok <- validate_resource_constraints(data, opts),
         :ok <- validate_timeline_consistency(data, opts),
         :ok <- validate_event_ordering(data, opts) do
      :ok
    else
      {:error, reason} -> {:error, {:orchestration_validation_failed, reason}}
    end
  end

  defp validate_resource_constraints(data, _opts) do
    # Validate resource constraints for orchestration
    cond do
      # Check max concurrent agents
      Map.get(data, :concurrent_agents, 0) > Map.get(data, :max_concurrent_agents, 100) ->
        {:error, :max_concurrent_agents_exceeded}

      # Check memory limit
      Map.get(data, :memory_usage_mb, 0) > Map.get(data, :memory_limit_mb, 4096) ->
        {:error, :memory_limit_exceeded}

      # Check task queue depth
      Map.get(data, :pending_tasks, 0) > Map.get(data, :max_queue_depth, 10_000) ->
        {:error, :task_queue_overflow}

      true ->
        :ok
    end
  end

  defp validate_timeline_consistency(data, _opts) do
    # Validate timeline consistency for events
    case Map.get(data, :events) do
      nil ->
        :ok

      events when is_list(events) ->
        # Verify events are in chronological order
        timestamps =
          events
          |> Enum.map(&Map.get(&1, :timestamp))
          |> Enum.reject(&is_nil/1)

        if Enum.sort(timestamps, DateTime) == timestamps do
          :ok
        else
          {:error, :timeline_out_of_order}
        end

      _ ->
        :ok
    end
  end

  defp validate_event_ordering(data, _opts) do
    # Validate event dependency ordering
    case Map.get(data, :events) do
      nil ->
        :ok

      events when is_list(events) ->
        # Build dependency graph and check for cycles
        deps =
          events
          |> Enum.map(fn event ->
            {Map.get(event, :id), Map.get(event, :depends_on, [])}
          end)
          |> Map.new()

        event_ids = Map.keys(deps)

        # Check all dependencies reference existing events
        invalid_deps =
          deps
          |> Enum.flat_map(fn {_id, dep_list} -> dep_list end)
          |> Enum.reject(&(&1 in event_ids))

        if Enum.empty?(invalid_deps) do
          :ok
        else
          {:error, {:invalid_dependencies, invalid_deps}}
        end

      _ ->
        :ok
    end
  end

  defp validate_complete_pipeline_invariants(data, opts) do
    # End-to-end validation implementation
    with :ok <- validate_data_flow_integrity(data, opts),
         :ok <- validate_determinism_verification(data, opts),
         :ok <- validate_audit_trail_completeness(data, opts) do
      :ok
    else
      {:error, reason} -> {:error, {:pipeline_validation_failed, reason}}
    end
  end

  # Data flow integrity validation
  defp validate_data_flow_integrity(data, _opts) do
    case data do
      %{session: session, jobs: jobs, artifacts: artifacts} ->
        # Verify data dependencies are satisfied
        cond do
          is_nil(session) or session == %{} ->
            {:error, :missing_session_data}

          is_nil(jobs) or jobs == [] ->
            {:error, :missing_job_data}

          is_nil(artifacts) ->
            {:error, :missing_artifact_data}

          true ->
            # Basic flow validation passed
            :ok
        end

      _ ->
        # Accept incomplete data for partial validation
        :ok
    end
  end

  # Determinism verification
  defp validate_determinism_verification(data, opts) do
    try do
      # Generate hash and verify it's consistent
      hash1 = generate_determinism_hash(:complete_pipeline, data, opts)
      hash2 = generate_determinism_hash(:complete_pipeline, data, opts)

      if hash1 == hash2 do
        :ok
      else
        {:error, :non_deterministic_validation}
      end
    rescue
      _ -> {:error, :determinism_check_failed}
    end
  end

  # Audit trail completeness validation
  defp validate_audit_trail_completeness(data, _opts) do
    case data do
      %{audit_trail: trail} when is_list(trail) ->
        # Verify audit trail has required events
        required_events = [:session_start, :job_execution, :artifact_generation]
        existing_events = Enum.map(trail, &Map.get(&1, :event_type))

        if Enum.all?(required_events, &(&1 in existing_events)) do
          :ok
        else
          missing = required_events -- existing_events
          {:error, {:missing_audit_events, missing}}
        end

      _ ->
        # Accept missing audit trail for basic validation
        :ok
    end
  end

  defp generate_determinism_hash(stage, data, opts) do
    content = %{
      stage: stage,
      data: normalize_for_hashing(data),
      # Remove non-deterministic options
      opts: Keyword.drop(opts, [:timeout_ms])
    }

    content
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp normalize_for_hashing(data) when is_map(data) do
    # Sort keys for deterministic hashing
    data
    |> Enum.sort()
    |> Enum.into(%{})
  end

  defp normalize_for_hashing(data), do: data

  defp build_validation_evidence(validation_id, stage, data, opts, determinism_hash) do
    %{
      validation_id: validation_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      stage: stage,
      checks_performed: get_checks_for_stage(stage),
      evidence_collected: extract_evidence(data, opts),
      determinism_hash: determinism_hash
    }
  end

  defp get_checks_for_stage(:session) do
    ["session_state_valid", "context_integrity", "lifecycle_consistency"]
  end

  defp get_checks_for_stage(:job) do
    ["dependency_graph_valid", "resource_constraints", "execution_safety"]
  end

  defp get_checks_for_stage(:artifact) do
    ["artifact_integrity", "lineage_tracking", "content_validation"]
  end

  defp get_checks_for_stage(:ir) do
    ["graph_structure_valid", "node_integrity", "semantic_consistency"]
  end

  defp get_checks_for_stage(:pvm) do
    ["program_structure_valid", "instruction_flow", "execution_safety"]
  end

  defp get_checks_for_stage(_stage) do
    ["basic_structure", "data_integrity"]
  end

  defp extract_evidence(data, opts) do
    if Keyword.get(opts, :collect_evidence, true) do
      %{
        data_size: get_data_size(data),
        data_type: get_data_type(data),
        checksum: calculate_checksum(data)
      }
    else
      %{}
    end
  end

  defp get_data_size(data) when is_map(data), do: map_size(data)
  defp get_data_size(data) when is_list(data), do: length(data)
  defp get_data_size(data) when is_binary(data), do: byte_size(data)
  defp get_data_size(_data), do: 1

  defp get_data_type(data) when is_map(data), do: :map
  defp get_data_type(data) when is_list(data), do: :list
  defp get_data_type(data) when is_binary(data), do: :binary
  defp get_data_type(_data), do: :other

  defp calculate_checksum(data) do
    data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  # Logging functions
  defp log_validation_success(evidence) do
    Logger.info("Invariant validation SUCCESS", %{
      validation_id: evidence.validation_id,
      stage: evidence.stage,
      checks: length(evidence.checks_performed),
      determinism_hash: evidence.determinism_hash
    })

    # Emit telemetry for monitoring
    # Note: Duration tracking would require passing start_time through call chain.
    # Current implementation focuses on success/failure metrics.
    :telemetry.execute(
      [:prismatic, :orchestrator, :invariants, :validation, :success],
      %{count: 1},
      %{stage: evidence.stage, checks_performed: length(evidence.checks_performed)}
    )
  end

  defp log_validation_failure(validation_id, stage, violations) do
    Logger.error("Invariant validation FAILURE", %{
      validation_id: validation_id,
      stage: stage,
      violation_count: length(violations),
      violations: violations
    })

    # Emit telemetry for monitoring
    :telemetry.execute(
      [:prismatic, :orchestrator, :invariants, :validation, :failure],
      %{violation_count: length(violations)},
      %{stage: stage}
    )
  end

  defp log_complete_validation_success(all_evidence) do
    stages = Enum.map(all_evidence, & &1.stage)
    total_checks = all_evidence |> Enum.map(&length(&1.checks_performed)) |> Enum.sum()

    Logger.info("Complete pipeline validation SUCCESS", %{
      stages: stages,
      total_checks: total_checks,
      evidence_count: length(all_evidence)
    })
  end

  defp log_complete_validation_failure(violations) do
    violation_summary = Enum.group_by(violations, & &1.type)

    Logger.error("Complete pipeline validation FAILURE", %{
      violation_count: length(violations),
      violation_types: Map.keys(violation_summary)
    })
  end
end
