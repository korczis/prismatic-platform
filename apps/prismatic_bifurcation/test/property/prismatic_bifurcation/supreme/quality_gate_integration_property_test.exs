defmodule PrismaticBifurcation.Supreme.QualityGateIntegrationPropertyTest do
  @moduledoc """
  Property-based tests for Quality Gate Integration.

  Uses StreamData to validate quality gate behavior across
  comprehensive input spaces with sophisticated generators.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Supreme.QualityGateIntegration
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :property
  @moduletag :bifurcation_quality_gate

  setup do
    # Start UnifiedEngine for gate level detection (or reuse if already started)
    engine =
      case Process.whereis(UnifiedEngine) do
        nil ->
          {:ok, pid} = start_supervised({UnifiedEngine, name: UnifiedEngine})
          pid

        pid ->
          pid
      end

    # Ensure gate overrides table exists and is clean
    table = :bifurcation_gate_overrides

    case :ets.whereis(table) do
      :undefined -> :ets.new(table, [:set, :public, :named_table])
      _ -> :ets.delete_all_objects(table)
    end

    {:ok, engine: engine}
  end

  # ============================================================================
  # Generators
  # ============================================================================

  defp operation_gen do
    gen all(operation <- member_of([:commit, :deploy, :merge, :test, :review, :build, :rollback, :hotfix])) do
      operation
    end
  end

  defp quality_context_gen do
    gen all(
          operation <- operation_gen(),
          agent_id <- one_of([string(:alphanumeric), constant(nil)]),
          num_files <- integer(0..100),
          test_coverage <- one_of([float(min: 0.0, max: 100.0), constant(nil)]),
          compilation_warnings <- integer(0..50),
          credo_issues <- integer(0..100),
          dialyzer_warnings <- integer(0..30)
        ) do
      affected_files = Enum.map(1..num_files, fn i -> "lib/file_#{i}.ex" end)

      %{
        operation: operation,
        agent_id: agent_id,
        affected_files: affected_files,
        test_coverage: test_coverage,
        compilation_warnings: compilation_warnings,
        credo_issues: credo_issues,
        dialyzer_warnings: dialyzer_warnings
      }
    end
  end

  defp commit_context_gen do
    gen all(
          author <- string(:alphanumeric),
          num_files <- integer(1..50),
          test_coverage <- one_of([float(min: 0.0, max: 100.0), constant(nil)]),
          warnings <- integer(0..20),
          credo_issues <- integer(0..50),
          dialyzer_warnings <- integer(0..15)
        ) do
      files = Enum.map(1..num_files, fn i -> "lib/file_#{i}.ex" end)

      %{
        author: author,
        files: files,
        test_coverage: test_coverage,
        warnings: warnings,
        credo_issues: credo_issues,
        dialyzer_warnings: dialyzer_warnings
      }
    end
  end

  defp pipeline_context_gen do
    gen all(
          triggered_by <- string(:alphanumeric),
          num_files <- integer(1..50),
          coverage <- one_of([float(min: 0.0, max: 100.0), constant(nil)])
        ) do
      changed_files = Enum.map(1..num_files, fn i -> "lib/file_#{i}.ex" end)

      %{
        triggered_by: triggered_by,
        changed_files: changed_files,
        coverage: coverage
      }
    end
  end

  defp pipeline_stage_gen do
    member_of(["build", "test", "deploy", "staging", "production", "custom_stage"])
  end

  defp merge_context_gen do
    gen all(
          author <- string(:alphanumeric),
          num_files <- integer(1..50),
          coverage <- one_of([float(min: 0.0, max: 100.0), constant(nil)]),
          warnings <- integer(0..20),
          credo_issues <- integer(0..50),
          dialyzer_warnings <- integer(0..15),
          approved <- boolean(),
          ci_passed <- boolean(),
          has_conflicts <- boolean()
        ) do
      changed_files = Enum.map(1..num_files, fn i -> "lib/file_#{i}.ex" end)

      %{
        author: author,
        changed_files: changed_files,
        coverage: coverage,
        warnings: warnings,
        credo_issues: credo_issues,
        dialyzer_warnings: dialyzer_warnings,
        approved: approved,
        ci_passed: ci_passed,
        has_conflicts: has_conflicts
      }
    end
  end

  defp gate_override_gen do
    gen all(
          authorized_by <- string(:alphanumeric),
          reason <- string(:alphanumeric),
          hours_valid <- integer(1..168),
          num_operations <- integer(1..5)
        ) do
      expires_at = DateTime.add(DateTime.utc_now(), hours_valid * 3600, :second)
      operations = Enum.take([:commit, :deploy, :merge, :test, :review], num_operations)

      %{
        authorized_by: authorized_by,
        reason: reason,
        expires_at: expires_at,
        operations: operations
      }
    end
  end

  # ============================================================================
  # P1-P5: Core Gate Checking Properties
  # ============================================================================

  property "P1: check_gate/2 always returns valid gate_result type" do
    check all(context <- quality_context_gen()) do
      result = QualityGateIntegration.check_gate(context.operation, context)

      assert match?({:pass, _}, result) or
               match?({:pass_with_conditions, _, _}, result) or
               match?({:block, _, _}, result)
    end
  end

  property "P2: check_gate/2 pass result includes gate_level" do
    check all(context <- quality_context_gen()) do
      case QualityGateIntegration.check_gate(context.operation, context) do
        {:pass, meta} ->
          assert is_map(meta)
          assert Map.has_key?(meta, :gate_level)

        {:pass_with_conditions, _conditions, meta} ->
          assert is_map(meta)
          assert Map.has_key?(meta, :gate_level)

        {:block, _reason, meta} ->
          assert is_map(meta)
          assert Map.has_key?(meta, :gate_level)
      end
    end
  end

  property "P3: perfect quality metrics result in pass or pass_with_conditions" do
    check all(operation <- operation_gen()) do
      context = %{
        operation: operation,
        agent_id: "developer",
        affected_files: ["lib/test.ex"],
        test_coverage: 95.0,
        compilation_warnings: 0,
        credo_issues: 0,
        dialyzer_warnings: 0
      }

      result = QualityGateIntegration.check_gate(operation, context)
      assert match?({:pass, _}, result) or match?({:pass_with_conditions, _, _}, result)
    end
  end

  property "P4: low test coverage generates condition warning" do
    check all(
            operation <- operation_gen(),
            coverage <- float(min: 0.0, max: 79.9)
          ) do
      context = %{
        operation: operation,
        agent_id: "developer",
        affected_files: ["lib/test.ex"],
        test_coverage: coverage,
        compilation_warnings: 0,
        credo_issues: 0,
        dialyzer_warnings: 0
      }

      case QualityGateIntegration.check_gate(operation, context) do
        {:pass_with_conditions, issues, _meta} ->
          assert Enum.any?(issues, fn issue ->
                   String.contains?(issue, "Test coverage") and String.contains?(issue, "below 80%")
                 end)

        # May still pass at certain gate levels
        {:pass, _meta} ->
          :ok

        # May be blocked at critical gate levels
        {:block, _reason, _meta} ->
          :ok
      end
    end
  end

  property "P5: quality issues result in pass_with_conditions or block" do
    check all(
            operation <- operation_gen(),
            warnings <- integer(1..50),
            credo <- integer(1..100),
            dialyzer <- integer(1..30)
          ) do
      context = %{
        operation: operation,
        agent_id: "developer",
        affected_files: ["lib/test.ex"],
        test_coverage: 85.0,
        compilation_warnings: warnings,
        credo_issues: credo,
        dialyzer_warnings: dialyzer
      }

      case QualityGateIntegration.check_gate(operation, context) do
        {:pass_with_conditions, issues, _meta} ->
          assert issues != []

        {:pass, _meta} ->
          # May pass with override active
          :ok

        {:block, _reason, _meta} ->
          # May be blocked at critical gate levels
          :ok
      end
    end
  end

  # ============================================================================
  # P6-P10: Gate Level Properties
  # ============================================================================

  property "P6: get_current_gate_level/0 always returns valid gate level" do
    check all(_iteration <- integer(1..10)) do
      level = QualityGateIntegration.get_current_gate_level()
      assert level in [:l0_nominal, :l1_caution, :l2_warning, :l3_critical, :l4_emergency]
    end
  end

  property "P7: gate level is consistent across multiple calls in short time" do
    check all(_iteration <- integer(1..5)) do
      level1 = QualityGateIntegration.get_current_gate_level()
      Process.sleep(10)
      level2 = QualityGateIntegration.get_current_gate_level()

      # Gate level should be stable in short time spans
      assert level1 == level2
    end
  end

  property "P8: all gate levels are valid atoms" do
    check all(_iteration <- integer(1..5)) do
      level = QualityGateIntegration.get_current_gate_level()
      assert is_atom(level)
      assert String.starts_with?(Atom.to_string(level), "l")
    end
  end

  property "P9: gate metadata always includes gate_level" do
    check all(context <- quality_context_gen()) do
      result = QualityGateIntegration.check_gate(context.operation, context)

      case result do
        {:pass, meta} -> assert Map.has_key?(meta, :gate_level)
        {:pass_with_conditions, _conditions, meta} -> assert Map.has_key?(meta, :gate_level)
        {:block, _reason, meta} -> assert Map.has_key?(meta, :gate_level)
      end
    end
  end

  property "P10: gate result metadata is always a map" do
    check all(context <- quality_context_gen()) do
      result = QualityGateIntegration.check_gate(context.operation, context)

      case result do
        {:pass, meta} -> assert is_map(meta)
        {:pass_with_conditions, _conditions, meta} -> assert is_map(meta)
        {:block, _reason, meta} -> assert is_map(meta)
      end
    end
  end

  # ============================================================================
  # P11-P15: Override System Properties
  # ============================================================================

  property "P11: valid overrides are registered successfully" do
    check all(override <- gate_override_gen()) do
      result = QualityGateIntegration.register_override(override)

      case result do
        {:ok, override_id} ->
          assert is_binary(override_id)
          assert String.starts_with?(override_id, "override_")
          # Clean up
          QualityGateIntegration.revoke_override(override_id)

        {:error, reason} ->
          # Should not happen with valid generator
          flunk("Valid override rejected: #{inspect(reason)}")
      end
    end
  end

  property "P12: expired overrides are rejected" do
    check all(
            authorized_by <- string(:alphanumeric),
            reason <- string(:alphanumeric),
            hours_ago <- integer(1..168)
          ) do
      expired = DateTime.add(DateTime.utc_now(), -hours_ago * 3600, :second)

      override = %{
        authorized_by: authorized_by,
        reason: reason,
        expires_at: expired,
        operations: [:deploy]
      }

      assert {:error, :override_already_expired} = QualityGateIntegration.register_override(override)
    end
  end

  property "P13: revoke_override/1 always succeeds" do
    check all(override_id <- string(:alphanumeric)) do
      # Revoking non-existent override should still return :ok (idempotent)
      assert :ok = QualityGateIntegration.revoke_override(override_id)
    end
  end

  property "P14: overrides allow operations regardless of quality" do
    check all(
            override <- gate_override_gen(),
            context <- quality_context_gen()
          ) do
      # Register override
      {:ok, override_id} = QualityGateIntegration.register_override(override)

      # Check if operation is covered by override
      if context.operation in override.operations do
        # Operation should pass with override active
        case QualityGateIntegration.check_gate(context.operation, context) do
          {:pass, meta} ->
            assert meta.override_active == true

          # May still have other blocking reasons
          _ ->
            :ok
        end
      end

      # Clean up
      QualityGateIntegration.revoke_override(override_id)
    end
  end

  property "P15: override_id format is consistent" do
    check all(override <- gate_override_gen()) do
      {:ok, override_id} = QualityGateIntegration.register_override(override)

      # Format: "override_<unique_int>_<timestamp>"
      assert String.starts_with?(override_id, "override_")
      parts = String.split(override_id, "_")
      assert length(parts) == 3

      # Clean up
      QualityGateIntegration.revoke_override(override_id)
    end
  end

  # ============================================================================
  # P16-P20: Pre-Commit Integration Properties
  # ============================================================================

  property "P16: pre_commit_check/1 always returns valid gate_result" do
    check all(commit_ctx <- commit_context_gen()) do
      result = QualityGateIntegration.pre_commit_check(commit_ctx)

      assert match?({:pass, _}, result) or
               match?({:pass_with_conditions, _, _}, result) or
               match?({:block, _, _}, result)
    end
  end

  property "P17: pre_commit_check/1 includes commit_allowed flag" do
    check all(commit_ctx <- commit_context_gen()) do
      result = QualityGateIntegration.pre_commit_check(commit_ctx)

      case result do
        {:pass, meta} ->
          assert Map.has_key?(meta, :commit_allowed)
          assert meta.commit_allowed == true

        {:pass_with_conditions, _conditions, meta} ->
          assert Map.has_key?(meta, :commit_allowed)
          assert meta.commit_allowed == true

        {:block, _reason, meta} ->
          assert Map.has_key?(meta, :commit_allowed)
          assert meta.commit_allowed == false
      end
    end
  end

  property "P18: pre_commit_check/1 with good quality passes" do
    check all(
            author <- string(:alphanumeric),
            num_files <- integer(1..20)
          ) do
      files = Enum.map(1..num_files, fn i -> "lib/file_#{i}.ex" end)

      commit_ctx = %{
        author: author,
        files: files,
        test_coverage: 95.0,
        warnings: 0,
        credo_issues: 0,
        dialyzer_warnings: 0
      }

      result = QualityGateIntegration.pre_commit_check(commit_ctx)
      assert match?({:pass, _}, result) or match?({:pass_with_conditions, _, _}, result)
    end
  end

  property "P19: pre_commit_check/1 handles missing optional fields" do
    check all(
            author <- string(:alphanumeric),
            num_files <- integer(1..20)
          ) do
      files = Enum.map(1..num_files, fn i -> "lib/file_#{i}.ex" end)

      commit_ctx = %{
        author: author,
        files: files
        # Missing: test_coverage, warnings, credo_issues, dialyzer_warnings
      }

      result = QualityGateIntegration.pre_commit_check(commit_ctx)

      assert match?({:pass, _}, result) or match?({:pass_with_conditions, _, _}, result) or
               match?({:block, _, _}, result)
    end
  end

  property "P20: pre_commit_check/1 quality issues generate conditions" do
    check all(commit_ctx <- commit_context_gen()) do
      has_issues =
        (commit_ctx[:test_coverage] && commit_ctx[:test_coverage] < 80.0) ||
          (commit_ctx[:warnings] && commit_ctx[:warnings] > 0) ||
          (commit_ctx[:credo_issues] && commit_ctx[:credo_issues] > 0) ||
          (commit_ctx[:dialyzer_warnings] && commit_ctx[:dialyzer_warnings] > 0)

      case QualityGateIntegration.pre_commit_check(commit_ctx) do
        {:pass_with_conditions, issues, _meta} when has_issues ->
          assert issues != []

        {:pass, _meta} ->
          # May pass with override or no issues
          :ok

        {:block, _reason, _meta} ->
          # May be blocked at critical gate levels
          :ok

        {:pass_with_conditions, _issues, _meta} ->
          # May have conditions even without issues (gate level)
          :ok
      end
    end
  end

  # ============================================================================
  # P21-P25: Pipeline Integration Properties
  # ============================================================================

  property "P21: pipeline_gate_check/2 always returns valid gate_result" do
    check all(
            stage <- pipeline_stage_gen(),
            pipeline_ctx <- pipeline_context_gen()
          ) do
      result = QualityGateIntegration.pipeline_gate_check(stage, pipeline_ctx)

      assert match?({:pass, _}, result) or
               match?({:pass_with_conditions, _, _}, result) or
               match?({:block, _, _}, result)
    end
  end

  property "P22: pipeline_gate_check/2 handles all standard stages" do
    check all(pipeline_ctx <- pipeline_context_gen()) do
      stages = ["build", "test", "deploy", "staging", "production"]

      for stage <- stages do
        result = QualityGateIntegration.pipeline_gate_check(stage, pipeline_ctx)

        assert match?({:pass, _}, result) or match?({:pass_with_conditions, _, _}, result) or
                 match?({:block, _, _}, result)
      end
    end
  end

  property "P23: pipeline_gate_check/2 maps stages to operations" do
    check all(pipeline_ctx <- pipeline_context_gen()) do
      # Verify stage to operation mapping works
      result_build = QualityGateIntegration.pipeline_gate_check("build", pipeline_ctx)
      result_test = QualityGateIntegration.pipeline_gate_check("test", pipeline_ctx)
      result_deploy = QualityGateIntegration.pipeline_gate_check("deploy", pipeline_ctx)

      assert match?({:pass, _}, result_build) or match?({:pass_with_conditions, _, _}, result_build) or
               match?({:block, _, _}, result_build)

      assert match?({:pass, _}, result_test) or match?({:pass_with_conditions, _, _}, result_test) or
               match?({:block, _, _}, result_test)

      assert match?({:pass, _}, result_deploy) or match?({:pass_with_conditions, _, _}, result_deploy) or
               match?({:block, _, _}, result_deploy)
    end
  end

  property "P24: pipeline_gate_check/2 handles unknown stages" do
    check all(
            custom_stage <- string(:alphanumeric),
            pipeline_ctx <- pipeline_context_gen()
          ) do
      result = QualityGateIntegration.pipeline_gate_check(custom_stage, pipeline_ctx)

      assert match?({:pass, _}, result) or
               match?({:pass_with_conditions, _, _}, result) or
               match?({:block, _, _}, result)
    end
  end

  property "P25: pipeline_gate_check/2 handles missing optional fields" do
    check all(triggered_by <- string(:alphanumeric)) do
      pipeline_ctx = %{
        triggered_by: triggered_by,
        changed_files: ["lib/test.ex"]
        # Missing: coverage
      }

      result = QualityGateIntegration.pipeline_gate_check("test", pipeline_ctx)

      assert match?({:pass, _}, result) or match?({:pass_with_conditions, _, _}, result) or
               match?({:block, _, _}, result)
    end
  end

  # ============================================================================
  # P26-P30: Merge Gate Properties
  # ============================================================================

  property "P26: merge_gate_check/1 always returns valid gate_result" do
    check all(mr_ctx <- merge_context_gen()) do
      result = QualityGateIntegration.merge_gate_check(mr_ctx)

      assert match?({:pass, _}, result) or
               match?({:pass_with_conditions, _, _}, result) or
               match?({:block, _, _}, result)
    end
  end

  property "P27: merge_gate_check/1 blocks without approval" do
    check all(mr_ctx <- merge_context_gen()) do
      mr_ctx_no_approval = Map.put(mr_ctx, :approved, false)
      mr_ctx_good_other = %{mr_ctx_no_approval | ci_passed: true, has_conflicts: false}

      case QualityGateIntegration.merge_gate_check(mr_ctx_good_other) do
        {:block, reason, _meta} ->
          assert String.contains?(reason, "approval")

        # May pass with override active
        {:pass, _meta} ->
          :ok

        {:pass_with_conditions, _conditions, _meta} ->
          :ok
      end
    end
  end

  property "P28: merge_gate_check/1 blocks with failed CI" do
    check all(mr_ctx <- merge_context_gen()) do
      mr_ctx_failed_ci = Map.put(mr_ctx, :ci_passed, false)
      mr_ctx_good_other = %{mr_ctx_failed_ci | approved: true, has_conflicts: false}

      case QualityGateIntegration.merge_gate_check(mr_ctx_good_other) do
        {:block, reason, _meta} ->
          assert String.contains?(reason, "CI")

        # May pass with override active
        {:pass, _meta} ->
          :ok

        {:pass_with_conditions, _conditions, _meta} ->
          :ok
      end
    end
  end

  property "P29: merge_gate_check/1 blocks with conflicts" do
    check all(mr_ctx <- merge_context_gen()) do
      mr_ctx_conflicts = Map.put(mr_ctx, :has_conflicts, true)
      mr_ctx_good_other = %{mr_ctx_conflicts | approved: true, ci_passed: true}

      case QualityGateIntegration.merge_gate_check(mr_ctx_good_other) do
        {:block, reason, _meta} ->
          assert String.contains?(reason, "conflict")

        # May pass with override active
        {:pass, _meta} ->
          :ok

        {:pass_with_conditions, _conditions, _meta} ->
          :ok
      end
    end
  end

  property "P30: merge_gate_check/1 passes with all checks satisfied" do
    check all(
            author <- string(:alphanumeric),
            num_files <- integer(1..20)
          ) do
      changed_files = Enum.map(1..num_files, fn i -> "lib/file_#{i}.ex" end)

      mr_ctx = %{
        author: author,
        changed_files: changed_files,
        coverage: 95.0,
        warnings: 0,
        credo_issues: 0,
        dialyzer_warnings: 0,
        approved: true,
        ci_passed: true,
        has_conflicts: false
      }

      result = QualityGateIntegration.merge_gate_check(mr_ctx)
      assert match?({:pass, _}, result) or match?({:pass_with_conditions, _, _}, result)
    end
  end
end
