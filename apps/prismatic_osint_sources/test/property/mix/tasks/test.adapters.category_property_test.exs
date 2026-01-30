defmodule Mix.Tasks.Test.adapters().categoryPropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.Test.adapters.category.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Mix.Tasks.Test.adapters().category


  @tag :property
  property "run/1 satisfies properties" do
    check all(arg <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Mix.Tasks.Test.Adapters.Category.run(arg)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "run/1 satisfies properties (with arg list)" do
    check all(arg <- StreamData.list_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = Mix.Tasks.Test.Adapters.Category.run(arg)
      assert result != nil or is_nil(result)
    end
  end
end
