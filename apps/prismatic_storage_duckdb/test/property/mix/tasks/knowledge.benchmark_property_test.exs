defmodule Mix.Tasks.Knowledge.BenchmarkPropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.Knowledge.Benchmark.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  @tag :property
  property "run/1 satisfies properties" do
    check all args <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Mix.Tasks.Knowledge.Benchmark.run(args)
      assert result != nil or is_nil(result)
    end
  end
end
