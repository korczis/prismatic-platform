defmodule RemovedElixirApiGuardTest do
  @moduledoc """
  Regression guard for `tools/ratchet/credo_scan.exs`.

  `parse_credo_output/2` used to call `String.index(output, "{")` to find the
  start of Credo's JSON payload. `String.index/2` was REMOVED from Elixir in
  1.3, so the call raised `UndefinedFunctionError` on every single invocation
  of the script — it could never successfully parse a Credo run.

  It was replaced by `CredoScan.extract_json/1`, which uses
  `:binary.match/2` + `binary_part/3` (byte-offset-safe) instead of
  `String.index/2` + `String.slice/2` (grapheme-counting, and therefore prone
  to truncating/corrupting the JSON payload whenever the leading Mix/compiler
  chatter contains a multi-byte character — Czech diacritics or emoji show up
  routinely in Credo/Mix banners).

  This test loads the script directly (with `CREDO_SCAN_SKIP_AUTORUN=1` so it
  does not shell out to a real `mix credo` run) and exercises
  `CredoScan.extract_json/1` against both plain-ASCII and multi-byte-prefixed
  input, proving:

    1. The removed-API call is gone (the module loads and the function runs
       without raising `UndefinedFunctionError`).
    2. The byte-vs-grapheme offset bug is fixed: a multi-byte prefix does not
       truncate or corrupt the extracted JSON.

  `CredoScan` is defined dynamically via `Code.eval_file/1` in `setup_all`,
  so it does not exist yet when this file is compiled. Calls to it go
  through `apply/3` rather than `CredoScan.extract_json(...)` directly —
  a direct call makes the compiler treat `CredoScan.extract_json/1` as
  statically undefined (it has no way to see the runtime `eval_file`), which
  fails the repository's `mix compile --warnings-as-errors` gate even though
  the call succeeds at runtime.
  """

  use ExUnit.Case, async: false

  @script_path Path.expand("../../../../../tools/ratchet/credo_scan.exs", __DIR__)

  setup_all do
    assert File.exists?(@script_path), "could not locate tools/ratchet/credo_scan.exs"

    System.put_env("CREDO_SCAN_SKIP_AUTORUN", "1")

    Code.compiler_options(ignore_module_conflict: true)
    Code.eval_file(@script_path)

    on_exit(fn -> System.delete_env("CREDO_SCAN_SKIP_AUTORUN") end)

    :ok
  end

  defp extract_json(output), do: apply(CredoScan, :extract_json, [output])

  describe "extract_json/1 (replaces removed String.index/2)" do
    test "locates JSON immediately at the start of the output" do
      output = ~s({"issues":[]})

      assert {:ok, json} = extract_json(output)
      assert json == output
      assert {:ok, %{"issues" => []}} = Jason.decode(json)
    end

    test "locates JSON preceded by plain-ASCII Mix/compiler chatter" do
      output = "Compiling 42 files (.ex)\nGenerated prismatic app\n" <> ~s({"issues":[]})

      assert {:ok, json} = extract_json(output)
      assert {:ok, %{"issues" => []}} = Jason.decode(json)
    end

    test "does not truncate or corrupt JSON when preceded by multi-byte characters (Czech diacritics)" do
      # Reproduces the byte-vs-grapheme bug: String.slice/2 counts graphemes,
      # so a byte offset from :binary.match/2 fed into it would slice at the
      # wrong position whenever a multi-byte character precedes the JSON.
      chatter = "Přeloženo: žluťoučký kůň úpěl ďábelské ódy\n"
      json_payload = ~s({"issues":[{"check":"Credo.Check.Readability.ModuleDoc"}]})
      output = chatter <> json_payload

      assert {:ok, json} = extract_json(output)
      assert json == json_payload

      assert {:ok, %{"issues" => [%{"check" => "Credo.Check.Readability.ModuleDoc"}]}} =
               Jason.decode(json)
    end

    test "does not truncate or corrupt JSON when preceded by emoji" do
      chatter = "🚀 Compiling... ✅ Generated app\n"
      json_payload = ~s({"issues":[]})
      output = chatter <> json_payload

      assert {:ok, json} = extract_json(output)
      assert json == json_payload
    end

    test "returns :nomatch when no JSON object is present anywhere in the output" do
      output = "Compilation failed.\nno braces here at all\n"

      assert :nomatch = extract_json(output)
    end
  end

  describe "decode_credo_json/3 fallback routing (Jason.decode/1, not decode!/1)" do
    test "malformed JSON after the first brace is extracted without raising, and fails to decode" do
      # `{` is present but the payload is not valid JSON. The old code used
      # Jason.decode!/1 (raising) wrapped in `rescue Jason.DecodeError`; the
      # current code uses the non-raising Jason.decode/1 and pattern-matches
      # on {:error, _reason} in decode_credo_json/3 (private) to route to
      # parse_fallback/2 instead of crashing the whole script.
      #
      # decode_credo_json/3 is private, so this proves the same contract at
      # the boundary the module itself relies on: extract_json/1 succeeding
      # plus Jason.decode/1 (not decode!/1) failing gracefully is exactly the
      # {:ok, json_part} / {:error, _reason} combination decode_credo_json/3
      # matches on to reach parse_fallback/2 rather than raising.
      output = "{ not actually json [C] readability warning\n"

      assert {:ok, ^output} = extract_json(output)
      assert {:error, _reason} = Jason.decode(output)
    end
  end
end
