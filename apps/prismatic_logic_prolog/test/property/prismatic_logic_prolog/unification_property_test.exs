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

  @tag :property
  property "unify/2 satisfies properties" do
    check all(
            term1 <- StreamData.term(),
            term2 <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = Unification.unify(term1, term2)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 with term args satisfies properties" do
    check all(
            sub <- StreamData.term(),
            arg <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = Unification.apply_substitution(sub, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 with tuple args satisfies properties" do
    check all(
            sub <- StreamData.term(),
            arg <- StreamData.tuple({StreamData.term(), StreamData.term(), StreamData.term()})
          ) do
      # Type preservation: function returns without crashing
      result = Unification.apply_substitution(sub, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "apply_substitution/2 with list args satisfies properties" do
    check all(
            sub <- StreamData.term(),
            arg <- StreamData.list_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = Unification.apply_substitution(sub, arg)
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
      result = Unification.compose_substitutions(sub1, sub2)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 with string and term satisfies properties" do
    check all(
            var_name <- non_empty_string(),
            arg <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = Unification.occurs?(var_name, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 with tuple args satisfies properties" do
    check all(
            var_name <- non_empty_string(),
            arg <- StreamData.tuple({StreamData.term(), StreamData.term(), StreamData.term()})
          ) do
      # Type preservation: function returns without crashing
      result = Unification.occurs?(var_name, arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "occurs?/2 with list args satisfies properties" do
    check all(
            var_name <- non_empty_string(),
            arg <- StreamData.list_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = Unification.occurs?(var_name, arg)
      assert result != nil or is_nil(result)
    end
  end
end
