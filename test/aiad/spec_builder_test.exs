defmodule AIAD.SpecBuilderTest do
  @moduledoc """
  Phase 5B TACH coverage — spec-building surface.

  Originally targeted `apps/prismatic/lib/prismatic/trinity_bridge/spec_builder.ex`
  which is absent in this worktree. The equivalent spec-construction surface
  lives in `AIAD.Extractor.parse_spec_block/1` (turns a `{language, content}`
  tuple into a `%{type, format, spec}` record). These tests pin the type
  detection, format detection and graceful malformed-content handling.
  """
  use ExUnit.Case, async: true

  @moduletag :aiad_phase5b_coverage

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])

  setup_all do
    Code.require_file(Path.join(@aiad_lib_path, "json.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "parser.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "extractor.ex"))
    :ok
  end

  describe "spec building — happy path" do
    test "builds an agent_spec from a yaml language tag" do
      block = {"agent-spec yaml", "id: built-agent\nversion: 1.2.3"}

      assert {:ok, result} = AIAD.Extractor.parse_spec_block(block)
      assert result.type == :agent_spec
      assert result.format == :yaml
      assert result.spec["id"] == "built-agent"
      assert result.spec["version"] == "1.2.3"
    end

    test "builds a command_spec preserving the canonical fields" do
      block = {"command-spec yaml", "name: built-cmd\nversion: 0.1.0\nagent: built-agent"}

      assert {:ok, result} = AIAD.Extractor.parse_spec_block(block)
      assert result.type == :command_spec
      assert result.spec["name"] == "built-cmd"
      assert result.spec["agent"] == "built-agent"
    end

    test "extract_specs/1 builds multiple specs from a single parsed document" do
      parsed = %{
        front_matter: %{},
        content: "# Doc",
        code_blocks: [
          {"agent-spec yaml", "id: a1\nversion: 1.0.0"},
          {"command-spec yaml", "name: c1\nversion: 1.0.0"},
          {"bash", "echo skip-me"}
        ]
      }

      built = AIAD.Extractor.extract_specs(parsed)
      types = Enum.map(built, fn {:ok, s} -> s.type end)

      assert :agent_spec in types
      assert :command_spec in types
      assert length(built) == 2
    end
  end

  describe "spec building — edge cases" do
    test "empty code_blocks list yields empty spec list" do
      parsed = %{front_matter: %{}, content: "", code_blocks: []}
      assert AIAD.Extractor.extract_specs(parsed) == []
    end

    test "malformed content does not crash the builder" do
      block = {"agent-spec yaml", "id: ok\nbroken: [unclosed"}
      result = AIAD.Extractor.parse_spec_block(block)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end

    test "unknown format in language tag falls back to yaml" do
      block = {"agent-spec madeupformat", "id: fallback"}

      assert {:ok, result} = AIAD.Extractor.parse_spec_block(block)
      assert result.format == :yaml
    end
  end
end
