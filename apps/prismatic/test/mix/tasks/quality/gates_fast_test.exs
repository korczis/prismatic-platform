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

  describe "encode_result/1 (--json tuple-encoder regression)" do
    # Regression: When a sub-check timed out, output_json/3 shoved raw
    # tuples like {:error, "timeout"} into the report and crashed with
    # Protocol.UndefinedError (Jason.Encoder not implemented for Tuple).
    # Fix: encode_result/1 converts tuples → JSON-encodable maps.

    alias Mix.Tasks.Quality.GatesFast

    test "wraps {:ok, count} into a map" do
      assert %{ok: 0} = GatesFast.encode_result({:ok, 0})
      assert %{ok: 42} = GatesFast.encode_result({:ok, 42})
    end

    test "wraps {:error, reason} into a map with stringified reason" do
      assert %{error: "timeout"} = GatesFast.encode_result({:error, "timeout"})
      assert %{error: "timeout"} = GatesFast.encode_result({:error, :timeout})
      assert %{error: "exception: boom"} = GatesFast.encode_result({:error, "exception: boom"})
    end

    test "encoded results survive Jason.encode/1 (the original crash)" do
      assert {:ok, _} = Jason.encode(GatesFast.encode_result({:ok, 5}))
      assert {:ok, _} = Jason.encode(GatesFast.encode_result({:error, "timeout"}))
      assert {:ok, _} = Jason.encode(GatesFast.encode_result({:error, :timeout}))
    end

    test "falls back to inspect/1 for unexpected shapes" do
      assert %{unknown: ":weird"} = GatesFast.encode_result(:weird)
      assert {:ok, _} = Jason.encode(GatesFast.encode_result(:weird))
    end
  end
end
