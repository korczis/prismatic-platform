# TACH:EXEMPT - Regression test for quality gates bugfix
defmodule Mix.Tasks.Quality.GatesFastTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Regression tests for Mix.Tasks.Quality.GatesFast.

  Covers the BadMapError fix where Map.get was called on a keyword list
  returned by OptionParser.parse.
  """

  describe "run/1 argument parsing" do
    test "handles empty args without BadMapError" do
      # Regression: Map.get on keyword list [] caused BadMapError
      # Fix: replaced Map.get with Keyword.get
      assert_raise Mix.Error, fn ->
        Mix.Tasks.Quality.GatesFast.run(["--count-only"])
      end
    end

    test "handles --json flag without BadMapError" do
      # Regression: Map.get(opts, :json, false) crashed on keyword list
      assert_raise Mix.Error, fn ->
        Mix.Tasks.Quality.GatesFast.run(["--json"])
      end
    end
  end
end
