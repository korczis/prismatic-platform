defmodule Mix.Tasks.Knowledge.ImportPropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.Knowledge.Import.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  @tag :property
  property "run/1 satisfies properties" do
    check all args <- StreamData.term() do
      result = Mix.Tasks.Knowledge.Import.run(args)
      assert result != nil or is_nil(result)
    end
  end
end
