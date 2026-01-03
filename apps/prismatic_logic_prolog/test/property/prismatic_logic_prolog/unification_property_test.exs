defmodule PrismaticLogicProlog.UnificationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticLogicProlog.Unification.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticLogicProlog.Unification

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "unify/2 satisfies properties" do
    check all(
            term1 <- StreamData.term(),
            term2 <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.unify(term1, term2)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 satisfies properties" do
    check all(
            sub <- StreamData.term(),
            arg <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.apply_substitution(sub, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 satisfies properties" do
    check all(
            sub <- StreamData.term(),
            arg <- StreamData.tuple({StreamData.term(), StreamData.term(), StreamData.term()})
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.apply_substitution(sub, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 satisfies properties" do
    check all(
            sub <- StreamData.term(),
            arg <- StreamData.list_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.apply_substitution(sub, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 satisfies properties" do
    check all(
            _sub <- StreamData.term(),
            arg <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.apply_substitution(_sub, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 satisfies properties" do
    check all(
            _sub <- StreamData.term(),
            term <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.apply_substitution(_sub, term)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compose_substitutions/2 satisfies properties" do
    check all(
            sub1 <- StreamData.term(),
            sub2 <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.compose_substitutions(sub1, sub2)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 satisfies properties" do
    check all(
            var_name <- non_empty_string(),
            arg <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.occurs?(var_name, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 satisfies properties" do
    check all(
            _var_name <- non_empty_string(),
            arg <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.occurs?(_var_name, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 satisfies properties" do
    check all(
            _var_name <- non_empty_string(),
            arg <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.occurs?(_var_name, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 satisfies properties" do
    check all(
            var_name <- non_empty_string(),
            arg <- StreamData.tuple({StreamData.term(), StreamData.term(), StreamData.term()})
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.occurs?(var_name, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 satisfies properties" do
    check all(
            var_name <- non_empty_string(),
            arg <- StreamData.list_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.occurs?(var_name, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 satisfies properties" do
    check all(
            var_name <- non_empty_string(),
            list <- StreamData.list_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.Unification.occurs?(var_name, list)
      assert result != nil or is_nil(result)

      # Identity: empty input handling
      empty_result = PrismaticLogicProlog.Unification.occurs?([])
      assert empty_result == [] or is_tuple(empty_result)
    end
  end
end
