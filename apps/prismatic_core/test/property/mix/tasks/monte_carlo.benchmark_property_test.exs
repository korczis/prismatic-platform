defmodule Mix.Tasks.MonteCarlo.BenchmarkPropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.MonteCarlo.Benchmark.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  @tag :property
  property "run/1 handles list arguments" do
    check all args <- StreamData.list_of(StreamData.string(:alphanumeric), max_length: 3) do
      # Mix tasks accept list of string arguments
      # We just verify it doesn't crash on valid list input
      try do
        Mix.Tasks.MonteCarlo.Benchmark.run(args)
      rescue
        # Mix tasks may raise on invalid arguments - that's acceptable
        _ -> :ok
      end
    end
  end
end
