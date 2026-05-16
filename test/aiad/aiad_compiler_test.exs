defmodule AIAD.CompilerTest do
  @moduledoc """
  Phase 5B TACH coverage — AIAD source-compilation surface.

  Originally targeted `apps/prismatic/lib/aiad/compiler.ex` which is absent
  in this worktree. The equivalent compilation surface — converting raw
  AIAD markdown into a structured intermediate (front matter + code blocks +
  content) — is `AIAD.Parser.parse/1` and `AIAD.Parser.parse_file/1`. These
  tests pin the data-transformation contract: front-matter handling, code
  block fence parsing, and tolerant behaviour for malformed input.
  """
  use ExUnit.Case, async: true

  @moduletag :aiad_phase5b_coverage

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])
  @fixture_dir Path.join([File.cwd!(), "test", "fixtures", "aiad", "phase5b"])

  setup_all do
    Code.require_file(Path.join(@aiad_lib_path, "json.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "parser.ex"))
    :ok
  end

  describe "AIAD compilation — happy path" do
    test "compiles a fixture agent file with a single code block" do
      path = Path.join(@fixture_dir, "sample_agent.agent.md")
      assert {:ok, parsed} = AIAD.Parser.parse_file(path)

      assert is_map(parsed.front_matter)
      assert is_binary(parsed.content)
      assert length(parsed.code_blocks) == 1

      [{lang, body}] = parsed.code_blocks
      assert lang == "agent-spec yaml"
      assert String.contains?(body, "phase5b-sample-agent")
    end

    test "compiles inline markdown with mixed code-block languages" do
      content = """
      # Mixed Compilation Sample

      ```agent-spec yaml
      id: alpha
      ```

      ```command-spec yaml
      name: alpha-cmd
      ```
      """

      result = AIAD.Parser.parse(content)
      langs = Enum.map(result.code_blocks, fn {l, _} -> l end)

      assert "agent-spec yaml" in langs
      assert "command-spec yaml" in langs
    end
  end

  describe "AIAD compilation — edge cases" do
    test "empty fixture file returns empty parse result" do
      path = Path.join(@fixture_dir, "empty.md")
      assert {:ok, parsed} = AIAD.Parser.parse_file(path)

      assert parsed.front_matter == %{}
      assert parsed.code_blocks == []
      assert parsed.content == ""
    end

    test "non-existent file yields a structured :file_error tuple" do
      bogus = Path.join(@fixture_dir, "does-not-exist-phase5b.md")

      assert {:error, {:file_error, ^bogus, reason}} = AIAD.Parser.parse_file(bogus)
      assert reason == :enoent
    end

    test "unclosed YAML front matter is treated as content, not metadata" do
      content = "---\nid: oops\n# no closing fence\n\nbody"
      result = AIAD.Parser.parse(content)

      assert result.front_matter == %{}
      assert String.contains?(result.content, "id: oops")
    end

    test "binary input that is only whitespace compiles to an empty structure" do
      result = AIAD.Parser.parse("   \n  \t  \n")

      assert is_map(result)
      assert result.code_blocks == []
      assert result.front_matter == %{}
    end
  end
end
