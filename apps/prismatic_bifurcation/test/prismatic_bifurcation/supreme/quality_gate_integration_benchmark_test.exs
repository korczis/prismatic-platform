defmodule PrismaticBifurcation.Supreme.QualityGateIntegrationBenchmarkTest do
  @moduledoc """
  Benchmark tests for Quality Gate Integration.

  Measures performance of gate evaluation operations across
  different scenarios and gate levels.
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Supreme.QualityGateIntegration
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :benchmark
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
  # B1-B3: Core Gate Checking Benchmarks
  # ============================================================================

  @tag :benchmark
  test "B1: single gate check with perfect quality" do
    context = %{
      operation: :commit,
      agent_id: "developer",
      affected_files: ["lib/test.ex"],
      test_coverage: 95.0,
      compilation_warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0
    }

    Benchee.run(%{
      "gate_check_perfect" => fn -> QualityGateIntegration.check_gate(:commit, context) end
    })
  end

  @tag :benchmark
  test "B2: single gate check with quality issues" do
    context = %{
      operation: :commit,
      agent_id: "developer",
      affected_files: ["lib/test.ex"],
      test_coverage: 70.0,
      compilation_warnings: 5,
      credo_issues: 10,
      dialyzer_warnings: 3
    }

    Benchee.run(%{
      "gate_check_issues" => fn -> QualityGateIntegration.check_gate(:commit, context) end
    })
  end

  @tag :benchmark
  test "B3: bulk sequential gate checks" do
    contexts =
      Enum.map(1..100, fn i ->
        %{
          operation: :commit,
          agent_id: "developer_#{i}",
          affected_files: ["lib/test_#{i}.ex"],
          test_coverage: 75.0 + rem(i, 20),
          compilation_warnings: rem(i, 5),
          credo_issues: rem(i, 10),
          dialyzer_warnings: rem(i, 3)
        }
      end)

    Benchee.run(%{
      "bulk_10" => fn ->
        Enum.take(contexts, 10)
        |> Enum.map(fn ctx -> QualityGateIntegration.check_gate(:commit, ctx) end)
      end,
      "bulk_50" => fn ->
        Enum.take(contexts, 50)
        |> Enum.map(fn ctx -> QualityGateIntegration.check_gate(:commit, ctx) end)
      end,
      "bulk_100" => fn ->
        contexts
        |> Enum.map(fn ctx -> QualityGateIntegration.check_gate(:commit, ctx) end)
      end
    })
  end

  # ============================================================================
  # B4-B6: Integration Point Benchmarks
  # ============================================================================

  @tag :benchmark
  test "B4: pre_commit_check performance" do
    commit_ctx = %{
      author: "developer",
      files: ["lib/test.ex"],
      test_coverage: 90.0,
      warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0
    }

    Benchee.run(%{
      "pre_commit_perfect" => fn -> QualityGateIntegration.pre_commit_check(commit_ctx) end,
      "pre_commit_with_issues" => fn ->
        QualityGateIntegration.pre_commit_check(%{commit_ctx | test_coverage: 70.0, warnings: 5})
      end
    })
  end

  @tag :benchmark
  test "B5: pipeline_gate_check performance across stages" do
    pipeline_ctx = %{
      triggered_by: "ci_system",
      changed_files: ["lib/feature.ex"],
      coverage: 92.0
    }

    Benchee.run(%{
      "pipeline_build" => fn -> QualityGateIntegration.pipeline_gate_check("build", pipeline_ctx) end,
      "pipeline_test" => fn -> QualityGateIntegration.pipeline_gate_check("test", pipeline_ctx) end,
      "pipeline_deploy" => fn -> QualityGateIntegration.pipeline_gate_check("deploy", pipeline_ctx) end,
      "pipeline_staging" => fn ->
        QualityGateIntegration.pipeline_gate_check("staging", pipeline_ctx)
      end,
      "pipeline_production" => fn ->
        QualityGateIntegration.pipeline_gate_check("production", pipeline_ctx)
      end
    })
  end

  @tag :benchmark
  test "B6: merge_gate_check performance" do
    mr_ctx = %{
      author: "developer",
      changed_files: ["lib/feature.ex"],
      coverage: 93.0,
      warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0,
      approved: true,
      ci_passed: true,
      has_conflicts: false
    }

    Benchee.run(%{
      "merge_all_checks_pass" => fn -> QualityGateIntegration.merge_gate_check(mr_ctx) end,
      "merge_not_approved" => fn ->
        QualityGateIntegration.merge_gate_check(%{mr_ctx | approved: false})
      end,
      "merge_ci_failed" => fn ->
        QualityGateIntegration.merge_gate_check(%{mr_ctx | ci_passed: false})
      end,
      "merge_has_conflicts" => fn ->
        QualityGateIntegration.merge_gate_check(%{mr_ctx | has_conflicts: true})
      end
    })
  end

  # ============================================================================
  # B7-B9: Gate Level Detection Benchmarks
  # ============================================================================

  @tag :benchmark
  test "B7: get_current_gate_level performance" do
    Benchee.run(%{
      "gate_level_single" => fn -> QualityGateIntegration.get_current_gate_level() end,
      "gate_level_10x" => fn ->
        Enum.each(1..10, fn _ -> QualityGateIntegration.get_current_gate_level() end)
      end,
      "gate_level_100x" => fn ->
        Enum.each(1..100, fn _ -> QualityGateIntegration.get_current_gate_level() end)
      end
    })
  end

  @tag :benchmark
  test "B8: gate check with different operations" do
    context_base = %{
      agent_id: "developer",
      affected_files: ["lib/test.ex"],
      test_coverage: 90.0,
      compilation_warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0
    }

    Benchee.run(%{
      "operation_commit" => fn ->
        QualityGateIntegration.check_gate(:commit, Map.put(context_base, :operation, :commit))
      end,
      "operation_deploy" => fn ->
        QualityGateIntegration.check_gate(:deploy, Map.put(context_base, :operation, :deploy))
      end,
      "operation_merge" => fn ->
        QualityGateIntegration.check_gate(:merge, Map.put(context_base, :operation, :merge))
      end,
      "operation_test" => fn ->
        QualityGateIntegration.check_gate(:test, Map.put(context_base, :operation, :test))
      end,
      "operation_review" => fn ->
        QualityGateIntegration.check_gate(:review, Map.put(context_base, :operation, :review))
      end
    })
  end

  @tag :benchmark
  test "B9: gate check with varying file counts" do
    Benchee.run(%{
      "files_1" => fn ->
        context = %{
          operation: :commit,
          agent_id: "developer",
          affected_files: ["lib/test.ex"],
          test_coverage: 90.0,
          compilation_warnings: 0,
          credo_issues: 0,
          dialyzer_warnings: 0
        }

        QualityGateIntegration.check_gate(:commit, context)
      end,
      "files_10" => fn ->
        context = %{
          operation: :commit,
          agent_id: "developer",
          affected_files: Enum.map(1..10, fn i -> "lib/test_#{i}.ex" end),
          test_coverage: 90.0,
          compilation_warnings: 0,
          credo_issues: 0,
          dialyzer_warnings: 0
        }

        QualityGateIntegration.check_gate(:commit, context)
      end,
      "files_100" => fn ->
        context = %{
          operation: :commit,
          agent_id: "developer",
          affected_files: Enum.map(1..100, fn i -> "lib/test_#{i}.ex" end),
          test_coverage: 90.0,
          compilation_warnings: 0,
          credo_issues: 0,
          dialyzer_warnings: 0
        }

        QualityGateIntegration.check_gate(:commit, context)
      end
    })
  end

  # ============================================================================
  # B10-B12: Override System Benchmarks
  # ============================================================================

  @tag :benchmark
  test "B10: override registration and revocation" do
    Benchee.run(%{
      "register_override" => fn ->
        expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)

        override = %{
          authorized_by: "SUPREME_COMMANDER",
          reason: "Benchmark test",
          expires_at: expires_at,
          operations: [:deploy]
        }

        {:ok, id} = QualityGateIntegration.register_override(override)
        QualityGateIntegration.revoke_override(id)
      end,
      "register_multi_operation" => fn ->
        expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)

        override = %{
          authorized_by: "SUPREME_COMMANDER",
          reason: "Multi-op test",
          expires_at: expires_at,
          operations: [:deploy, :merge, :commit]
        }

        {:ok, id} = QualityGateIntegration.register_override(override)
        QualityGateIntegration.revoke_override(id)
      end
    })
  end

  @tag :benchmark
  test "B11: gate check with active overrides" do
    # Setup multiple overrides
    overrides =
      Enum.map(1..5, fn i ->
        expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)

        override = %{
          authorized_by: "COMMANDER_#{i}",
          reason: "Override #{i}",
          expires_at: expires_at,
          operations: [:deploy, :merge]
        }

        {:ok, id} = QualityGateIntegration.register_override(override)
        id
      end)

    context = %{
      operation: :deploy,
      agent_id: "developer",
      affected_files: ["lib/test.ex"],
      test_coverage: 50.0,
      compilation_warnings: 10,
      credo_issues: 20,
      dialyzer_warnings: 5
    }

    Benchee.run(%{
      "check_with_overrides" => fn -> QualityGateIntegration.check_gate(:deploy, context) end,
      "check_non_override_op" => fn -> QualityGateIntegration.check_gate(:commit, context) end
    })

    # Cleanup
    Enum.each(overrides, &QualityGateIntegration.revoke_override/1)
  end

  @tag :benchmark
  test "B12: override lookup performance" do
    # Setup 20 overrides
    overrides =
      Enum.map(1..20, fn i ->
        expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)

        override = %{
          authorized_by: "COMMANDER_#{i}",
          reason: "Override #{i}",
          expires_at: expires_at,
          operations: [Enum.random([:deploy, :merge, :commit, :test])]
        }

        {:ok, id} = QualityGateIntegration.register_override(override)
        id
      end)

    context = %{
      operation: :deploy,
      agent_id: "developer",
      affected_files: ["lib/test.ex"],
      test_coverage: 90.0,
      compilation_warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0
    }

    Benchee.run(%{
      "lookup_with_20_overrides" => fn ->
        QualityGateIntegration.check_gate(:deploy, context)
      end
    })

    # Cleanup
    Enum.each(overrides, &QualityGateIntegration.revoke_override/1)
  end

  # ============================================================================
  # B13-B15: End-to-End Workflow Benchmarks
  # ============================================================================

  @tag :benchmark
  test "B13: complete commit workflow" do
    commit_ctx = %{
      author: "developer",
      files: ["lib/feature.ex"],
      test_coverage: 92.0,
      warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0
    }

    Benchee.run(%{
      "commit_workflow" => fn ->
        # Pre-commit check
        QualityGateIntegration.pre_commit_check(commit_ctx)
      end
    })
  end

  @tag :benchmark
  test "B14: complete merge workflow" do
    mr_ctx = %{
      author: "developer",
      changed_files: ["lib/feature.ex"],
      coverage: 93.0,
      warnings: 0,
      credo_issues: 0,
      dialyzer_warnings: 0,
      approved: true,
      ci_passed: true,
      has_conflicts: false
    }

    Benchee.run(%{
      "merge_workflow" => fn ->
        # Merge gate check with all validations
        QualityGateIntegration.merge_gate_check(mr_ctx)
      end
    })
  end

  @tag :benchmark
  test "B15: complete CI/CD pipeline workflow" do
    pipeline_ctx = %{
      triggered_by: "ci_system",
      changed_files: ["lib/feature.ex"],
      coverage: 92.0
    }

    Benchee.run(%{
      "cicd_workflow" => fn ->
        # Full pipeline: build -> test -> deploy
        QualityGateIntegration.pipeline_gate_check("build", pipeline_ctx)
        QualityGateIntegration.pipeline_gate_check("test", pipeline_ctx)
        QualityGateIntegration.pipeline_gate_check("deploy", pipeline_ctx)
      end
    })
  end
end
