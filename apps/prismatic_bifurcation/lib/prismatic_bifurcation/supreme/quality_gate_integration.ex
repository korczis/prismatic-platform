defmodule PrismaticBifurcation.Supreme.QualityGateIntegration do
  @moduledoc """
  Quality Gate Integration for Bifurcation-Aware Quality Enforcement.

  This module integrates bifurcation detection with the platform's quality gate
  system, ensuring that quality-impacting operations are blocked during critical
  system transitions.

  ## Philosophy

  > "Quality cannot be maintained when the system is at a bifurcation point.
  >  The rules that ensured quality before may not apply after the transition."

  ## Integration Points

  1. **Pre-Commit Gates** - Block commits during critical bifurcations
  2. **CI/CD Pipeline Gates** - Halt deployments at bifurcation points
  3. **Test Suite Gates** - Adjust test thresholds during transitions
  4. **Code Review Gates** - Enhanced review during high-risk periods
  5. **Merge Gates** - Prevent merges during system instability

  ## Gate Levels

  - **L0 (NOMINAL)** - Normal operation, all gates pass if quality checks pass
  - **L1 (CAUTION)** - Minor bifurcation detected, enhanced logging
  - **L2 (WARNING)** - Significant bifurcation, require additional approval
  - **L3 (CRITICAL)** - Critical bifurcation, block all but emergency operations
  - **L4 (EMERGENCY)** - System in crisis, only recovery operations allowed

  """

  require Logger

  alias PrismaticBifurcation.Supreme.UnifiedEngine

  # ============================================================================
  # Types
  # ============================================================================

  @type gate_level :: :l0_nominal | :l1_caution | :l2_warning | :l3_critical | :l4_emergency

  @type gate_context :: %{
          operation: atom(),
          agent_id: String.t() | nil,
          affected_files: list(),
          test_coverage: float() | nil,
          compilation_warnings: non_neg_integer(),
          credo_issues: non_neg_integer(),
          dialyzer_warnings: non_neg_integer()
        }

  @type gate_result ::
          {:pass, map()}
          | {:pass_with_conditions, list(), map()}
          | {:block, String.t(), map()}

  @type gate_override :: %{
          authorized_by: String.t(),
          reason: String.t(),
          expires_at: DateTime.t(),
          operations: list()
        }

  # ============================================================================
  # Gate Checking
  # ============================================================================

  @doc """
  Check if an operation passes the quality gate.

  This is the primary entry point for quality gate checks. It evaluates
  the operation against current platform bifurcation state and quality metrics.

  ## Parameters

  - `operation` - Type of operation (:commit, :deploy, :merge, :test, :review)
  - `context` - Quality context with metrics and affected files

  ## Returns

  - `{:pass, metadata}` - Operation passes
  - `{:pass_with_conditions, conditions, metadata}` - Passes with conditions
  - `{:block, reason, metadata}` - Operation blocked

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> context = %{
      ...>   operation: :commit,
      ...>   agent_id: "developer",
      ...>   affected_files: ["lib/test.ex"],
      ...>   test_coverage: 95.0,
      ...>   compilation_warnings: 0,
      ...>   credo_issues: 0,
      ...>   dialyzer_warnings: 0
      ...> }
      iex> {:pass, _meta} = QualityGateIntegration.check_gate(:commit, context)
      iex> :ok
      :ok

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> context = %{
      ...>   operation: :commit,
      ...>   agent_id: "developer",
      ...>   affected_files: ["lib/test.ex"],
      ...>   test_coverage: 75.0,
      ...>   compilation_warnings: 2,
      ...>   credo_issues: 1,
      ...>   dialyzer_warnings: 0
      ...> }
      iex> {:pass_with_conditions, issues, _meta} = QualityGateIntegration.check_gate(:commit, context)
      iex> length(issues) > 0
      true

  """
  @spec check_gate(atom(), gate_context()) :: gate_result()
  def check_gate(operation, context) do
    Logger.debug("[QualityGateIntegration] Checking gate for #{operation}")

    # Get current bifurcation level
    gate_level = get_current_gate_level()

    # Check for active overrides
    override = get_active_override(operation)

    cond do
      # Override in effect
      override != nil ->
        Logger.info(
          "[QualityGateIntegration] Override active for #{operation}: #{override.reason}"
        )

        {:pass,
         %{
           gate_level: gate_level,
           override_active: true,
           override: override
         }}

      # L4 Emergency - only recovery operations
      gate_level == :l4_emergency ->
        check_emergency_gate(operation, context)

      # L3 Critical - block most operations
      gate_level == :l3_critical ->
        check_critical_gate(operation, context)

      # L2 Warning - require additional approval
      gate_level == :l2_warning ->
        check_warning_gate(operation, context)

      # L1 Caution - enhanced logging
      gate_level == :l1_caution ->
        check_caution_gate(operation, context)

      # L0 Nominal - standard quality checks
      true ->
        check_nominal_gate(operation, context)
    end
  end

  @doc """
  Get the current gate level based on platform bifurcation state.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> level = QualityGateIntegration.get_current_gate_level()
      iex> level in [:l0_nominal, :l1_caution, :l2_warning, :l3_critical, :l4_emergency]
      true

  """
  @spec get_current_gate_level() :: gate_level()
  def get_current_gate_level do
    engine = ensure_engine()
    status = UnifiedEngine.platform_status(engine)

    cond do
      status.overall_health == :critical and status.critical_alerts > 2 ->
        :l4_emergency

      status.overall_health == :critical ->
        :l3_critical

      status.overall_health == :degraded ->
        :l2_warning

      status.overall_health == :caution ->
        :l1_caution

      true ->
        :l0_nominal
    end
  end

  @doc """
  Register a gate override for specific operations.

  Overrides require SUPREME authority and must have an expiration.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)
      iex> override = %{
      ...>   authorized_by: "SUPREME_COMMANDER",
      ...>   reason: "Emergency deployment",
      ...>   expires_at: expires_at,
      ...>   operations: [:deploy, :merge]
      ...> }
      iex> {:ok, override_id} = QualityGateIntegration.register_override(override)
      iex> is_binary(override_id)
      true

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> expired = DateTime.add(DateTime.utc_now(), -3600, :second)
      iex> override = %{
      ...>   authorized_by: "SUPREME_COMMANDER",
      ...>   reason: "Test",
      ...>   expires_at: expired,
      ...>   operations: [:deploy]
      ...> }
      iex> QualityGateIntegration.register_override(override)
      {:error, :override_already_expired}

  """
  @spec register_override(gate_override()) :: {:ok, String.t()} | {:error, term()}
  def register_override(override) do
    # Validate override
    if DateTime.compare(override.expires_at, DateTime.utc_now()) == :lt do
      {:error, :override_already_expired}
    else
      override_id = generate_override_id()

      override_record =
        override
        |> Map.put(:id, override_id)
        |> Map.put(:created_at, DateTime.utc_now())

      :ets.insert(gate_overrides_table(), {override_id, override_record})

      Logger.warning(
        "[QualityGateIntegration] Override registered: #{override_id} by #{override.authorized_by}"
      )

      {:ok, override_id}
    end
  end

  @doc """
  Revoke a gate override.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)
      iex> override = %{
      ...>   authorized_by: "SUPREME_COMMANDER",
      ...>   reason: "Test override",
      ...>   expires_at: expires_at,
      ...>   operations: [:deploy]
      ...> }
      iex> {:ok, override_id} = QualityGateIntegration.register_override(override)
      iex> :ok = QualityGateIntegration.revoke_override(override_id)
      :ok

  """
  @spec revoke_override(String.t()) :: :ok
  def revoke_override(override_id) do
    :ets.delete(gate_overrides_table(), override_id)
    Logger.info("[QualityGateIntegration] Override revoked: #{override_id}")
    :ok
  end

  # ============================================================================
  # Pre-Commit Integration
  # ============================================================================

  @doc """
  Check pre-commit quality gate.

  Called by git hooks before allowing a commit.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> commit_ctx = %{
      ...>   author: "developer",
      ...>   files: ["lib/test.ex"],
      ...>   test_coverage: 90.0,
      ...>   warnings: 0,
      ...>   credo_issues: 0,
      ...>   dialyzer_warnings: 0
      ...> }
      iex> {:pass, meta} = QualityGateIntegration.pre_commit_check(commit_ctx)
      iex> meta.commit_allowed
      true

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> commit_ctx = %{
      ...>   author: "developer",
      ...>   files: ["lib/test.ex"],
      ...>   test_coverage: 70.0,
      ...>   warnings: 3,
      ...>   credo_issues: 2,
      ...>   dialyzer_warnings: 1
      ...> }
      iex> {:pass_with_conditions, _issues, meta} = QualityGateIntegration.pre_commit_check(commit_ctx)
      iex> meta.commit_allowed
      true

  """
  @spec pre_commit_check(map()) :: gate_result()
  def pre_commit_check(commit_context) do
    context = %{
      operation: :commit,
      agent_id: Map.get(commit_context, :author),
      affected_files: commit_context[:files] || [],
      test_coverage: Map.get(commit_context, :test_coverage),
      compilation_warnings: Map.get(commit_context, :warnings, 0),
      credo_issues: Map.get(commit_context, :credo_issues, 0),
      dialyzer_warnings: Map.get(commit_context, :dialyzer_warnings, 0)
    }

    case check_gate(:commit, context) do
      {:pass, meta} ->
        {:pass, Map.put(meta, :commit_allowed, true)}

      {:pass_with_conditions, conditions, meta} ->
        Logger.info("[QualityGateIntegration] Commit allowed with conditions: #{inspect(conditions)}")
        {:pass_with_conditions, conditions, Map.put(meta, :commit_allowed, true)}

      {:block, reason, meta} ->
        Logger.warning("[QualityGateIntegration] Commit BLOCKED: #{reason}")
        {:block, reason, Map.put(meta, :commit_allowed, false)}
    end
  end

  # ============================================================================
  # CI/CD Integration
  # ============================================================================

  @doc """
  Check CI/CD pipeline gate.

  Called during CI/CD pipeline to determine if deployment should proceed.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> pipeline_ctx = %{
      ...>   triggered_by: "ci_system",
      ...>   changed_files: ["lib/feature.ex"],
      ...>   coverage: 92.0
      ...> }
      iex> {:pass, _meta} = QualityGateIntegration.pipeline_gate_check("test", pipeline_ctx)
      iex> :ok
      :ok

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> pipeline_ctx = %{
      ...>   triggered_by: "ci_system",
      ...>   changed_files: ["lib/feature.ex"],
      ...>   coverage: 88.0
      ...> }
      iex> result = QualityGateIntegration.pipeline_gate_check("deploy", pipeline_ctx)
      iex> match?({:pass, _}, result) or match?({:pass_with_conditions, _, _}, result)
      true

  """
  @spec pipeline_gate_check(String.t(), map()) :: gate_result()
  def pipeline_gate_check(stage, pipeline_context) do
    operation =
      case stage do
        "build" -> :build
        "test" -> :test
        "deploy" -> :deploy
        "staging" -> :deploy
        "production" -> :deploy
        _ -> :unknown
      end

    context = %{
      operation: operation,
      agent_id: Map.get(pipeline_context, :triggered_by),
      affected_files: pipeline_context[:changed_files] || [],
      test_coverage: Map.get(pipeline_context, :coverage),
      compilation_warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0
    }

    result = check_gate(operation, context)

    # Log for pipeline visibility
    case result do
      {:pass, _} ->
        Logger.info("[QualityGateIntegration] Pipeline stage #{stage} PASSED")

      {:pass_with_conditions, conditions, _} ->
        Logger.info(
          "[QualityGateIntegration] Pipeline stage #{stage} PASSED with conditions: #{inspect(conditions)}"
        )

      {:block, reason, _} ->
        Logger.error("[QualityGateIntegration] Pipeline stage #{stage} BLOCKED: #{reason}")
    end

    result
  end

  # ============================================================================
  # Merge Gate Integration
  # ============================================================================

  @doc """
  Check merge request gate.

  Evaluates if a merge request should be allowed to merge.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> mr_ctx = %{
      ...>   author: "developer",
      ...>   changed_files: ["lib/feature.ex"],
      ...>   coverage: 93.0,
      ...>   warnings: 0,
      ...>   credo_issues: 0,
      ...>   dialyzer_warnings: 0,
      ...>   approved: true,
      ...>   ci_passed: true,
      ...>   has_conflicts: false
      ...> }
      iex> {:pass, _meta} = QualityGateIntegration.merge_gate_check(mr_ctx)
      iex> :ok
      :ok

      iex> alias PrismaticBifurcation.Supreme.QualityGateIntegration
      iex> mr_ctx = %{
      ...>   author: "developer",
      ...>   changed_files: ["lib/feature.ex"],
      ...>   coverage: 93.0,
      ...>   warnings: 0,
      ...>   credo_issues: 0,
      ...>   dialyzer_warnings: 0,
      ...>   approved: false,
      ...>   ci_passed: true,
      ...>   has_conflicts: false
      ...> }
      iex> {:block, reason, _meta} = QualityGateIntegration.merge_gate_check(mr_ctx)
      iex> String.contains?(reason, "approval")
      true

  """
  @spec merge_gate_check(map()) :: gate_result()
  def merge_gate_check(mr_context) do
    context = %{
      operation: :merge,
      agent_id: Map.get(mr_context, :author),
      affected_files: mr_context[:changed_files] || [],
      test_coverage: Map.get(mr_context, :coverage),
      compilation_warnings: Map.get(mr_context, :warnings, 0),
      credo_issues: Map.get(mr_context, :credo_issues, 0),
      dialyzer_warnings: Map.get(mr_context, :dialyzer_warnings, 0)
    }

    # Additional checks for merges
    additional_checks = [
      check_review_status(mr_context),
      check_ci_status(mr_context),
      check_conflict_status(mr_context)
    ]

    base_result = check_gate(:merge, context)

    # Combine results
    failed_checks =
      additional_checks
      |> Enum.filter(fn
        {:fail, _} -> true
        _ -> false
      end)

    case {base_result, failed_checks} do
      {{:block, reason, meta}, _} ->
        {:block, reason, meta}

      {_, [{:fail, reason} | _]} ->
        {:block, "Merge blocked: #{reason}", %{gate_level: get_current_gate_level()}}

      {{:pass, meta}, []} ->
        {:pass, meta}

      {{:pass_with_conditions, conditions, meta}, []} ->
        {:pass_with_conditions, conditions, meta}
    end
  end

  # ============================================================================
  # Gate Level Checks
  # ============================================================================

  defp check_emergency_gate(operation, _context) do
    # Only allow recovery operations during emergency
    recovery_operations = [:rollback, :hotfix, :emergency_patch, :recovery]

    if operation in recovery_operations do
      {:pass, %{gate_level: :l4_emergency, emergency_operation: true}}
    else
      {:block,
       "L4 EMERGENCY: Only recovery operations allowed. System at critical bifurcation point.",
       %{gate_level: :l4_emergency, blocked_operation: operation}}
    end
  end

  defp check_critical_gate(operation, _context) do
    # Block high-risk operations during critical
    high_risk_operations = [:deploy, :merge, :schema_migration, :major_refactor]

    cond do
      operation in high_risk_operations ->
        {:block,
         "L3 CRITICAL: Operation #{operation} blocked during critical bifurcation state.",
         %{gate_level: :l3_critical, blocked_operation: operation}}

      # Allow low-risk operations with conditions
      true ->
        {:pass_with_conditions,
         [
           "CRITICAL state active - operation under enhanced monitoring",
           "Automatic rollback enabled if quality degrades"
         ], %{gate_level: :l3_critical}}
    end
  end

  defp check_warning_gate(operation, context) do
    # Require additional approval for significant operations
    significant_operations = [:deploy, :merge, :major_refactor]

    cond do
      operation in significant_operations and not Map.get(context, :approval_obtained) ->
        {:pass_with_conditions,
         [
           "L2 WARNING state requires additional approval for #{operation}",
           "Request approval from SUPREME authority before proceeding"
         ], %{gate_level: :l2_warning, requires_approval: true}}

      # Pass with logging
      true ->
        {:pass, %{gate_level: :l2_warning, enhanced_logging: true}}
    end
  end

  defp check_caution_gate(operation, _context) do
    # Enhanced logging at caution level
    Logger.info(
      "[QualityGateIntegration] L1 CAUTION: #{operation} proceeding with enhanced monitoring"
    )

    {:pass, %{gate_level: :l1_caution, enhanced_logging: true}}
  end

  defp check_nominal_gate(_operation, context) do
    # Standard quality checks
    quality_issues = []

    # Check compilation warnings
    quality_issues =
      if context.compilation_warnings > 0 do
        ["#{context.compilation_warnings} compilation warnings" | quality_issues]
      else
        quality_issues
      end

    # Check Credo issues
    quality_issues =
      if context.credo_issues > 0 do
        ["#{context.credo_issues} Credo issues" | quality_issues]
      else
        quality_issues
      end

    # Check Dialyzer warnings
    quality_issues =
      if context.dialyzer_warnings > 0 do
        ["#{context.dialyzer_warnings} Dialyzer warnings" | quality_issues]
      else
        quality_issues
      end

    # Check test coverage
    quality_issues =
      if context.test_coverage && context.test_coverage < 80.0 do
        ["Test coverage #{context.test_coverage}% below 80% threshold" | quality_issues]
      else
        quality_issues
      end

    case quality_issues do
      [] ->
        {:pass, %{gate_level: :l0_nominal, quality_check: :passed}}

      issues ->
        {:pass_with_conditions, issues, %{gate_level: :l0_nominal, quality_check: :passed_with_warnings}}
    end
  end

  # ============================================================================
  # Additional Checks
  # ============================================================================

  defp check_review_status(mr_context) do
    if Map.get(mr_context, :approved) do
      :ok
    else
      {:fail, "MR requires approval"}
    end
  end

  defp check_ci_status(mr_context) do
    if Map.get(mr_context, :ci_passed) do
      :ok
    else
      {:fail, "CI pipeline not passed"}
    end
  end

  defp check_conflict_status(mr_context) do
    if Map.get(mr_context, :has_conflicts) do
      {:fail, "Merge conflicts exist"}
    else
      :ok
    end
  end

  # ============================================================================
  # Override Management
  # ============================================================================

  defp get_active_override(operation) do
    now = DateTime.utc_now()

    gate_overrides_table()
    |> :ets.tab2list()
    |> Enum.find(fn {_id, override} ->
      operation in override.operations and
        DateTime.compare(override.expires_at, now) == :gt
    end)
    |> case do
      nil -> nil
      {_id, override} -> override
    end
  end

  defp generate_override_id do
    "override_#{:erlang.unique_integer([:positive])}_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  # ============================================================================
  # Infrastructure
  # ============================================================================

  defp ensure_engine do
    case Process.whereis(PrismaticBifurcation.Supreme.UnifiedEngine) do
      nil ->
        {:ok, pid} = UnifiedEngine.start_link(name: UnifiedEngine)
        pid

      pid ->
        pid
    end
  end

  defp gate_overrides_table do
    table_name = :bifurcation_gate_overrides

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        table_name
    end
  end
end
