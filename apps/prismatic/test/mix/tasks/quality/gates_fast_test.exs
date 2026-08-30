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

  describe "real_warning?/1" do
    alias Mix.Tasks.Quality.GatesFast

    test "counts a genuine compiler warning" do
      assert GatesFast.real_warning?("warning: variable \"x\" is unused")
    end

    test "ignores the KuzuNif false positive" do
      refute GatesFast.real_warning?("warning: KuzuNif.load/1 is undefined")
    end

    test "ignores the redefining-module umbrella false positive" do
      # Stale BEAM re-loaded then recompiled; tolerated by the pre-push hook and
      # the Dockerfile, so this gate must tolerate it too.
      refute GatesFast.real_warning?(
               "warning: redefining module PrismaticWeb.DevTools.Coverage.AppLive"
             )
    end

    test "ignores non-warning output lines" do
      refute GatesFast.real_warning?("Compiling 12 files (.ex)")
    end

    # This is the exact line `mix compile --force` emits, seven times, across
    # five apps. It is a compiler-visibility artefact: the module is loadable
    # and the function exported (see the safety-net test below).
    @plug_crypto_line "warning: Plug.Crypto.secure_compare/2 is undefined " <>
                        "(module Plug.Crypto is not available or is yet to be defined)"

    test "ignores the Plug.Crypto.secure_compare/2 visibility false positive" do
      refute GatesFast.real_warning?(@plug_crypto_line)
    end

    test "still counts a different function on the same module" do
      assert GatesFast.real_warning?(
               "warning: Plug.Crypto.encrypt/3 is undefined " <>
                 "(module Plug.Crypto is not available or is yet to be defined)"
             )
    end

    test "still counts the same function on a different module" do
      assert GatesFast.real_warning?(
               "warning: Foo.Crypto.secure_compare/2 is undefined " <>
                 "(module Foo.Crypto is not available or is yet to be defined)"
             )
    end

    test "still counts an ordinary undefined-function warning" do
      assert GatesFast.real_warning?(
               "warning: Plug.Crypto.secure_compare/2 is undefined or private"
             )
    end
  end

  describe "Plug.Crypto availability (guards the gate exemption)" do
    alias Mix.Tasks.Quality.GatesFast

    # real_warning?/1 cannot distinguish the visibility artefact from a genuine
    # removal of :plug_crypto — both emit the identical line. The gate therefore
    # resolves the module itself before exempting anything, so the guard runs as
    # part of `mix quality.gates_fast` and not only when this suite happens to.
    test "the gate's own availability probe agrees with the runtime" do
      assert GatesFast.plug_crypto_secure_compare_available?() ==
               (Code.ensure_loaded?(Plug.Crypto) and
                  function_exported?(Plug.Crypto, :secure_compare, 2))
    end

    test "the exemption applies while the probe holds" do
      refute GatesFast.real_warning?(@plug_crypto_line, true)
    end

    test "the identical line counts again once the probe goes false" do
      # This is the branch the self-verifying probe exists for: :plug_crypto
      # genuinely removed, or secure_compare/2 renamed. The compiler emits the
      # very same text, so only the probe can tell the two apart.
      assert GatesFast.real_warning?(@plug_crypto_line, false)
    end

    test "a false probe does not resurrect the other exemptions" do
      # KuzuNif and redefining-module stay filtered regardless — the probe
      # governs the Plug.Crypto case only.
      refute GatesFast.real_warning?("warning: KuzuNif.load/1 is undefined", false)
      refute GatesFast.real_warning?("warning: redefining module Foo", false)
    end

    test "the zero-arity entry point delegates to the live probe" do
      assert GatesFast.real_warning?(@plug_crypto_line) ==
               GatesFast.real_warning?(
                 @plug_crypto_line,
                 GatesFast.plug_crypto_secure_compare_available?()
               )
    end

    test "secure_compare/2 is actually exported" do
      assert Code.ensure_loaded?(Plug.Crypto)
      assert function_exported?(Plug.Crypto, :secure_compare, 2)
    end

    test "secure_compare/2 behaves as the call sites expect" do
      assert Plug.Crypto.secure_compare("abc", "abc")
      refute Plug.Crypto.secure_compare("abc", "abd")
      # Different lengths must return false, not raise — several call sites
      # compare user-supplied tokens of arbitrary length.
      refute Plug.Crypto.secure_compare("abc", "abcd")
    end
  end

  describe "normalize_results/2 — the branches #2048 left unexercised" do
    alias Mix.Tasks.Quality.GatesFast

    # Every one of the four critical checks used to report ERROR (timeout), so
    # nothing ever asserted what a timed-out check SHOULD report. Two defects
    # caused it: each check got div(timeout, 2) despite running concurrently,
    # and Task.await_many/2 EXITS on timeout rather than raising, so the
    # try/rescue around it could never fire.
    defp fake_task,
      do: %Task{pid: self(), ref: make_ref(), owner: self(), mfa: {__MODULE__, :f, 0}}

    test "a finished check keeps its own result" do
      yielded = [{fake_task(), {:ok, {:memory_safety, {:ok, 0}}}}]
      assert %{memory_safety: {:ok, 0}} = GatesFast.normalize_results(yielded, [:memory_safety])
    end

    test "an unfinished check reports its own timeout, not success" do
      slow = Task.async(fn -> Process.sleep(:infinity) end)

      assert %{memory_safety: {:error, "timeout"}} =
               GatesFast.normalize_results([{slow, nil}], [:memory_safety])
    end

    test "a crashed check is reported as crashed, not as passing" do
      yielded = [{fake_task(), {:exit, :killed}}]
      assert %{compilation: {:error, msg}} = GatesFast.normalize_results(yielded, [:compilation])
      assert msg =~ "crashed"
    end

    test "each verdict stays attached to its own check" do
      slow = Task.async(fn -> Process.sleep(:infinity) end)
      yielded = [{slow, nil}, {fake_task(), {:ok, {:compilation, {:ok, 0}}}}]

      assert %{memory_safety: {:error, "timeout"}, compilation: {:ok, 0}} =
               GatesFast.normalize_results(yielded, [:memory_safety, :compilation])
    end
  end
end
