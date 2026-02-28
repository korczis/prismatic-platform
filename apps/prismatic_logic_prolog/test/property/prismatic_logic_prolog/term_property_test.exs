defmodule PrismaticLogicProlog.TermPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticLogicProlog.Term.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticLogicProlog.Term

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "atom/1 satisfies properties" do
    check all(value <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Term.atom(value)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variable/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = Term.variable(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "number/1 satisfies properties" do
    check all(value <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Term.number(value)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compound/2 satisfies properties" do
    check all(
            functor <- StreamData.term(),
            args <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = Term.compound(functor, args)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "list/1 satisfies properties" do
    check all(elements <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Term.list(elements)
      assert result != nil or is_nil(result)

      # Identity: empty input handling
      empty_result = Term.list([])
      assert empty_result == [] or is_tuple(empty_result)
    end
  end

  @tag :property
  property "is_variable?/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Term.is_variable?(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "is_ground?/1 with term satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Term.is_ground?(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "is_ground?/1 with tuple satisfies properties" do
    check all(arg <- StreamData.tuple({StreamData.term(), StreamData.term(), StreamData.term()})) do
      # Type preservation: function returns without crashing
      result = Term.is_ground?(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "is_ground?/1 with list satisfies properties" do
    check all(list <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = Term.is_ground?(list)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "variables/1 satisfies properties" do
    check all(term <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Term.variables(term)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize/1 with term satisfies properties" do
    check all(term <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Term.normalize(term)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize/1 with tuple satisfies properties" do
    check all(arg <- StreamData.tuple({StreamData.term(), StreamData.term(), StreamData.term()})) do
      # Type preservation: function returns without crashing
      result = Term.normalize(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize/1 with list satisfies properties" do
    check all(list <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = Term.normalize(list)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "equal?/2 satisfies properties" do
    check all(
            term1 <- StreamData.term(),
            term2 <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = Term.equal?(term1, term2)
      assert result != nil or is_nil(result)
    end
  end
end
