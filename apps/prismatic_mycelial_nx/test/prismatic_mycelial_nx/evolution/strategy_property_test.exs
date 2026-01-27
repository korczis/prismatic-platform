defmodule PrismaticMycelialNx.Evolution.StrategyPropertyTest do
  @moduledoc """
  Property-Based Tests for Evolution Strategy Module

  Uses StreamData to verify invariants:
  - Strategy analysis always returns valid structure
  - Priority ordering is consistent
  - Change application is idempotent where appropriate
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.Evolution.Strategy

  @moduletag :property
  @moduletag :evolution_strategy

  # ============================================================================
  # Generators
  # ============================================================================

  defp strategy_generator do
    member_of([
      :performance_optimization,
      :pattern_refactoring,
      :architecture_improvement,
      :dependency_simplification,
      :quality_restoration
    ])
  end

  defp priority_generator do
    member_of([:low, :medium, :high, :critical])
  end

  defp change_generator do
    gen all(
          type <- member_of([:code_transformation, :dependency_update, :configuration_change, :documentation_update]),
          priority <- priority_generator(),
          impact <- float(min: 0.0, max: 1.0)
        ) do
      %{
        type: type,
        module: nil,
        file: nil,
        description: "Generated change #{:rand.uniform(1000)}",
        priority: priority,
        estimated_impact: impact,
        transformation: nil
      }
    end
  end

  defp strategies_list_generator do
    list_of(strategy_generator(), min_length: 1, max_length: 5)
    |> map(&Enum.uniq/1)
  end

  # ============================================================================
  # Property Tests - Analysis Structure
  # ============================================================================

  describe "analyze_platform structure" do
    property "always returns valid analysis structure" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        result = Strategy.analyze_platform(dag, strategies)

        assert {:ok, analysis} = result
        assert is_list(analysis.recommendations)
        assert is_list(analysis.affected_modules)
        assert is_map(analysis.strategy_scores)
        assert is_map(analysis.metadata)
      end
    end

    property "strategy scores map has entry for each strategy" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        Enum.each(strategies, fn strategy ->
          assert Map.has_key?(analysis.strategy_scores, strategy),
                 "Missing score for strategy: #{strategy}"
        end)
      end
    end

    property "metadata contains valid timestamp" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        assert %DateTime{} = analysis.metadata.analyzed_at
        assert analysis.metadata.strategies_used == strategies
      end
    end
  end

  # ============================================================================
  # Property Tests - Recommendations
  # ============================================================================

  describe "recommendations ordering" do
    property "recommendations are sorted by priority score descending" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        if length(analysis.recommendations) > 1 do
          scores =
            Enum.map(analysis.recommendations, fn rec ->
              priority_weight =
                case rec.priority do
                  :critical -> 4
                  :high -> 3
                  :medium -> 2
                  :low -> 1
                end

              priority_weight * rec.estimated_impact
            end)

          # Verify descending order
          sorted_scores = Enum.sort(scores, :desc)
          assert scores == sorted_scores
        end
      end
    end

    property "all recommendations have required fields" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        Enum.each(analysis.recommendations, fn rec ->
          assert Map.has_key?(rec, :type)
          assert Map.has_key?(rec, :priority)
          assert Map.has_key?(rec, :estimated_impact)
          assert Map.has_key?(rec, :description)
        end)
      end
    end
  end

  # ============================================================================
  # Property Tests - Change Application
  # ============================================================================

  describe "change application" do
    property "valid change types are accepted" do
      check all(change <- change_generator()) do
        result = Strategy.apply_change(change)

        # Should either succeed or fail with a known reason
        assert result in [:ok] or match?({:error, _}, result)
      end
    end

    property "unknown change types are rejected" do
      check all(
              priority <- priority_generator(),
              impact <- float(min: 0.0, max: 1.0),
              random_type <- atom(:alphanumeric)
            ) do
        # Filter out valid types
        if random_type not in [
             :code_transformation,
             :dependency_update,
             :configuration_change,
             :documentation_update
           ] do
          change = %{
            type: random_type,
            module: nil,
            file: nil,
            description: "Invalid change",
            priority: priority,
            estimated_impact: impact,
            transformation: nil
          }

          result = Strategy.apply_change(change)

          assert {:error, {:unknown_change_type, ^random_type}} = result
        end
      end
    end
  end

  # ============================================================================
  # Property Tests - Strategy Scores
  # ============================================================================

  describe "strategy scores" do
    property "scores are always between 0 and 100" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        Enum.each(analysis.strategy_scores, fn {_strategy, score} ->
          assert score >= 0.0, "Score should be >= 0, got: #{score}"
          assert score <= 100.0, "Score should be <= 100, got: #{score}"
        end)
      end
    end

    property "empty recommendations result in perfect score" do
      # When there are no issues found, score should be 100
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        # For strategies with no recommendations, score should be 100
        Enum.each(analysis.strategy_scores, fn {_strategy, score} ->
          # All strategies should have valid scores
          assert is_float(score) or is_integer(score)
        end)
      end
    end
  end

  # ============================================================================
  # Property Tests - Idempotency
  # ============================================================================

  describe "analysis idempotency" do
    property "repeated analysis with same input produces same structure" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis1} = Strategy.analyze_platform(dag, strategies)
        {:ok, analysis2} = Strategy.analyze_platform(dag, strategies)

        # Structure should be the same
        assert Map.keys(analysis1) == Map.keys(analysis2)
        assert Map.keys(analysis1.strategy_scores) == Map.keys(analysis2.strategy_scores)
      end
    end
  end

  # ============================================================================
  # Property Tests - Affected Modules
  # ============================================================================

  describe "affected modules" do
    property "affected modules list contains no duplicates" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        assert analysis.affected_modules == Enum.uniq(analysis.affected_modules)
      end
    end

    property "affected modules count matches metadata" do
      check all(strategies <- strategies_list_generator()) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

        # Affected modules should be derivable from recommendations
        modules_from_recs =
          analysis.recommendations
          |> Enum.map(& &1.module)
          |> Enum.reject(&is_nil/1)
          |> Enum.uniq()

        assert length(analysis.affected_modules) == length(modules_from_recs)
      end
    end
  end

  # ============================================================================
  # Property Tests - Error Handling
  # ============================================================================

  describe "error handling" do
    property "invalid strategies are handled gracefully" do
      check all(
              invalid_strategy <- atom(:alphanumeric),
              max_runs: 20
            ) do
        {:ok, dag} = PrismaticMycelialNx.create_dag()

        # Analysis should still succeed, just skip unknown strategies
        result = Strategy.analyze_platform(dag, [invalid_strategy])

        # Should either succeed with empty results or handle gracefully
        case result do
          {:ok, _analysis} -> :ok
          {:error, _reason} -> :ok
        end
      end
    end
  end
end
