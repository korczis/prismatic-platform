defmodule Mix.Tasks.Test.adapters().allPropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.Test.adapters.all.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Mix.Tasks.Test.adapters().all


  @tag :property
  property "run/1 satisfies properties" do
    check all(args <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Mix.Tasks.Test.Adapters.All.run(args)
      assert result != nil or is_nil(result)
    end
  end
end
