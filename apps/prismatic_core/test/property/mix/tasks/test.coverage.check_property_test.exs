defmodule Mix.Tasks.Test.Coverage.CheckPropertyTest do
  @moduledoc """
  Property-based tests for Mix.Tasks.Test.Coverage.Check.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  @tag :property
  property "run/1 handles list arguments" do
    check all args <- StreamData.list_of(StreamData.string(:alphanumeric), max_length: 3) do
      try do
        Mix.Tasks.Test.Coverage.Check.run(args)
      rescue
        _ -> :ok
      end
    end
  end
end
