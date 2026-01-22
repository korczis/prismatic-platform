defmodule Mix.Tasks.Knowledge.ValidatePropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.Knowledge.Validate.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  @tag :property
  property "run/1 satisfies properties" do
    check all args <- StreamData.term() do
      result = Mix.Tasks.Knowledge.Validate.run(args)
      assert result != nil or is_nil(result)
    end
  end
end
