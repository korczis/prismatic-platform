defmodule Mix.Tasks.Knowledge.BenchmarkPropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.Knowledge.Benchmark.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Mix.Tasks.Knowledge.Benchmark

  @tag :property
  @tag :skip
  property "run/1 handles valid arguments" do
    check all(
            args <-
              StreamData.list_of(
                StreamData.one_of([
                  StreamData.string(:alphanumeric),
                  "--iterations",
                  "--duration"
                ]),
                max_length: 5
              )
          ) do
      try do
        result = Benchmark.run(args)
        assert result == :ok or is_nil(result)
      catch
        :exit, _reason -> :ok
        kind, reason -> flunk("Unexpected #{kind}: #{inspect(reason)}")
      end
    end
  end
end
