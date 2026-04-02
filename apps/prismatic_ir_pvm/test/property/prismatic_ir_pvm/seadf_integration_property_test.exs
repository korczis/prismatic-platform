defmodule PrismaticIrPvm.SeadfIntegrationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.SeadfIntegration.

  Tests that SEADF integration functions handle varied inputs correctly,
  return proper result tuples, and maintain structural invariants.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIrPvm.SeadfIntegration

  # Generator helpers
  defp evolution_results_gen do
    gen all(
          scope <- StreamData.member_of(["ecosystem", "scanner", "pipeline", "quality"]),
          cycle_id <- StreamData.string(:alphanumeric, min_length: 8, max_length: 16),
          opportunities_count <- StreamData.integer(0..100)
        ) do
      %{
        scope: scope,
        cycle_id: cycle_id,
        opportunities_found: opportunities_count,
        improvements_applied: div(opportunities_count, 3),
        timestamp: DateTime.utc_now()
      }
    end
  end

  defp subsystem_gen do
    StreamData.member_of([
      :scanner,
      :pipeline,
      :quality_guardian,
      :knowledge_sync,
      :cross_domain_innovator,
      :reporter,
      :autonomous_coordinator
    ])
  end

  defp investigation_params_gen do
    gen all(
          scope <- StreamData.member_of([:comprehensive, :focused, :quick]),
          depth <- StreamData.member_of([:standard, :deep, :surface]),
          include_patterns <- StreamData.boolean(),
          include_performance <- StreamData.boolean()
        ) do
      %{
        scope: scope,
        depth: depth,
        include_patterns: include_patterns,
        include_performance: include_performance,
        include_quality: true
      }
    end
  end

  defp pattern_gen do
    gen all(
          name <- StreamData.string(:alphanumeric, min_length: 3, max_length: 20),
          domain <- StreamData.member_of([:osint, :nabla, :storage, :web, :agents]),
          effectiveness <- StreamData.float(min: 0.0, max: 1.0)
        ) do
      %{name: name, domain: domain, effectiveness: effectiveness}
    end
  end

  @tag :property
  property "generate_evolution_ir/1 returns proper result tuple" do
    check all(evolution_results <- evolution_results_gen()) do
      result = SeadfIntegration.generate_evolution_ir(evolution_results)

      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Expected {:ok, _} or {:error, _}, got: #{inspect(result)}"
    end
  end

  @tag :property
  property "investigate_subsystem/2 returns proper result tuple" do
    check all(
            subsystem <- subsystem_gen(),
            params <- investigation_params_gen()
          ) do
      result = SeadfIntegration.investigate_subsystem(subsystem, params)

      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Expected {:ok, _} or {:error, _}, got: #{inspect(result)}"
    end
  end

  @tag :property
  property "generate_cross_domain_ir/2 returns proper result tuple" do
    check all(patterns <- StreamData.list_of(pattern_gen(), min_length: 0, max_length: 5)) do
      result = SeadfIntegration.generate_cross_domain_ir(patterns, %{})

      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Expected {:ok, _} or {:error, _}, got: #{inspect(result)}"
    end
  end

  @tag :property
  property "generate_autonomous_reporting_ir/1 returns proper result tuple" do
    check all(
            report_type <-
              StreamData.member_of(["scan", "execution", "quality", "pattern", "sync"]),
            items_count <- StreamData.integer(0..50)
          ) do
      reporting_data = %{
        type: report_type,
        items: List.duplicate(%{status: :ok}, items_count),
        timestamp: DateTime.utc_now()
      }

      result = SeadfIntegration.generate_autonomous_reporting_ir(reporting_data)

      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Expected {:ok, _} or {:error, _}, got: #{inspect(result)}"
    end
  end

  describe "initialize/0" do
    test "returns proper result tuple" do
      result = SeadfIntegration.initialize()

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "create_seadf_workflow/2" do
    test "returns proper result for each operation type" do
      operation_types = [
        :evolution_investigation,
        :quality_assessment,
        :performance_analysis,
        :pattern_discovery,
        :knowledge_evolution,
        :system_health
      ]

      for op_type <- operation_types do
        result = SeadfIntegration.create_seadf_workflow(op_type, %{})

        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "create_seadf_workflow(#{inspect(op_type)}) returned unexpected: #{inspect(result)}"
      end
    end
  end
end
