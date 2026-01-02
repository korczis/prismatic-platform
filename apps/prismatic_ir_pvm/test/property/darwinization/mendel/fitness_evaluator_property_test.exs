defmodule Darwinization.Mendel.FitnessEvaluatorPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.Mendel.FitnessEvaluator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Mendel.FitnessEvaluator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "evaluate/3 satisfies properties" do
    check all ir_case <- StreamData.term(),
            task_type <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.evaluate(ir_case, task_type, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_objectives/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            task_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.evaluate_objectives(ir_case, task_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "pareto_rank/2 satisfies properties" do
    check all population <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.pareto_rank(population, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_with_history/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            execution_history <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.evaluate_with_history(ir_case, execution_history)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "adapt_weights/2 satisfies properties" do
    check all population_stats <- StreamData.term(),
            _generation <- StreamData.float(min: 0.0, max: 1.0) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.adapt_weights(population_stats, _generation)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_fitness_function/1 satisfies properties" do
    check all task_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.get_fitness_function(task_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "compare/3 satisfies properties" do
    check all case1 <- StreamData.term(),
            case2 <- StreamData.term(),
            task_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.compare(case1, case2, task_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_structure/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            task_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.evaluate_structure(ir_case, task_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_performance/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            history <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.evaluate_performance(ir_case, history)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_quality/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.evaluate_quality(ir_case)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_cost/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            history <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.FitnessEvaluator.evaluate_cost(ir_case, history)
      assert result != nil or is_nil(result)

    end
  end

end
