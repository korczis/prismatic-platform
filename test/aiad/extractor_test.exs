defmodule AIAD.ExtractorTest do
  @moduledoc """
  Comprehensive test suite for AIAD.Extractor module.

  ARCHER SUPREME Evolution - Test Coverage Initiative
  Tests: 20 unit tests for extractor functionality
  """
  use ExUnit.Case, async: true

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])

  setup_all do
    Code.require_file(Path.join(@aiad_lib_path, "json.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "parser.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "extractor.ex"))
    :ok
  end

  describe "is_spec_block?/1" do
    test "identifies agent-spec block by language tag" do
      block = {"agent-spec yaml", "id: test"}
      assert AIAD.Extractor.is_spec_block?(block) == true
    end

    test "identifies command-spec block by language tag" do
      block = {"command-spec yaml", "name: test"}
      assert AIAD.Extractor.is_spec_block?(block) == true
    end

    test "identifies pipeline-spec block by language tag" do
      block = {"pipeline-spec yaml", "id: test"}
      assert AIAD.Extractor.is_spec_block?(block) == true
    end

    test "identifies agent-spec block by content header" do
      block = {"yaml", "agent-spec:\n  id: test"}
      assert AIAD.Extractor.is_spec_block?(block) == true
    end

    test "identifies command-spec block by content header" do
      block = {"yaml", "command-spec:\n  name: test"}
      assert AIAD.Extractor.is_spec_block?(block) == true
    end

    test "identifies pipeline-spec block by content header" do
      block = {"yaml", "pipeline-spec:\n  id: test"}
      assert AIAD.Extractor.is_spec_block?(block) == true
    end

    test "rejects non-spec blocks" do
      blocks = [
        {"yaml", "key: value"},
        {"bash", "#!/bin/bash"},
        {"json", "{}"},
        {"elixir", "defmodule Test do end"},
        {"python", "print('hello')"}
      ]

      for block <- blocks do
        assert AIAD.Extractor.is_spec_block?(block) == false
      end
    end

    test "handles empty content" do
      block = {"yaml", ""}
      assert AIAD.Extractor.is_spec_block?(block) == false
    end
  end

  describe "extract_specs/1" do
    test "extracts agent spec from parsed document" do
      parsed = %{
        code_blocks: [
          {"agent-spec yaml", """
          id: test-agent
          version: 1.0.0
          name: Test Agent
          """}
        ],
        front_matter: %{},
        content: "# Test"
      }

      specs = AIAD.Extractor.extract_specs(parsed)

      assert length(specs) == 1
      {:ok, spec} = hd(specs)
      assert spec.type == :agent_spec
      assert spec.spec["id"] == "test-agent"
    end

    test "extracts command spec from parsed document" do
      parsed = %{
        code_blocks: [
          {"command-spec yaml", """
          name: test-command
          version: 1.0.0
          """}
        ],
        front_matter: %{},
        content: "# Test"
      }

      specs = AIAD.Extractor.extract_specs(parsed)

      assert length(specs) == 1
      {:ok, spec} = hd(specs)
      assert spec.type == :command_spec
    end

    test "extracts multiple specs from document" do
      parsed = %{
        code_blocks: [
          {"agent-spec yaml", "id: agent-1\nversion: 1.0.0"},
          {"yaml", "regular: content"},  # Should be filtered out
          {"command-spec yaml", "name: cmd-1\nversion: 1.0.0"}
        ],
        front_matter: %{},
        content: "# Test"
      }

      specs = AIAD.Extractor.extract_specs(parsed)

      assert length(specs) == 2
    end

    test "returns empty list when no specs found" do
      parsed = %{
        code_blocks: [
          {"yaml", "key: value"},
          {"bash", "echo hello"}
        ],
        front_matter: %{},
        content: "# Test"
      }

      specs = AIAD.Extractor.extract_specs(parsed)

      assert specs == []
    end

    test "handles YAML header format" do
      parsed = %{
        code_blocks: [
          {"yaml", "command-spec:\n  name: my-command\n  version: 1.0.0"}
        ],
        front_matter: %{},
        content: "# Test"
      }

      specs = AIAD.Extractor.extract_specs(parsed)

      assert length(specs) == 1
      {:ok, spec} = hd(specs)
      assert spec.type == :command_spec
    end
  end

  describe "parse_spec_block/1" do
    test "parses agent-spec with YAML format" do
      block = {"agent-spec yaml", """
      id: my-agent
      version: 2.0.0
      name: My Agent
      capabilities:
        - planning
        - execution
      """}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)

      assert result.type == :agent_spec
      assert result.format == :yaml
      assert result.spec["id"] == "my-agent"
      assert result.spec["version"] == "2.0.0"
      assert is_list(result.spec["capabilities"])
    end

    test "parses command-spec with name field" do
      block = {"command-spec yaml", """
      name: orchestrate
      version: 1.0.0
      agent: orchestrator
      """}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)

      assert result.type == :command_spec
      assert result.spec["name"] == "orchestrate"
    end

    test "parses boolean values correctly" do
      block = {"agent-spec yaml", """
      id: test
      enabled: true
      deprecated: false
      """}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)

      assert result.spec["enabled"] == true
      assert result.spec["deprecated"] == false
    end

    test "parses integer values correctly" do
      block = {"agent-spec yaml", """
      id: test
      priority: 100
      max_retries: 3
      """}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)

      assert result.spec["priority"] == 100
      assert result.spec["max_retries"] == 3
    end

    test "parses array values" do
      block = {"agent-spec yaml", """
      id: test
      tags:
        - osint
        - analysis
        - reporting
      """}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)

      assert is_list(result.spec["tags"])
      assert "osint" in result.spec["tags"]
    end

    test "parses quoted strings" do
      block = {"agent-spec yaml", """
      id: "test-id"
      name: "Test Agent Name"
      """}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)

      assert result.spec["id"] == "test-id"
      assert result.spec["name"] == "Test Agent Name"
    end

    test "handles YAML header format in content" do
      block = {"yaml", """
      agent-spec:
        id: nested-agent
        version: 1.0.0
      """}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)

      assert result.type == :agent_spec
    end
  end

  describe "edge cases" do
    test "handles empty code block" do
      parsed = %{
        code_blocks: [{"agent-spec yaml", ""}],
        front_matter: %{},
        content: "# Test"
      }

      specs = AIAD.Extractor.extract_specs(parsed)

      # Should still return a result (possibly empty map)
      assert length(specs) == 1
    end

    test "handles malformed YAML gracefully" do
      block = {"agent-spec yaml", """
      id: test
      malformed: [unclosed
      """}

      # Should not crash
      result = AIAD.Extractor.parse_spec_block(block)
      assert is_tuple(result)
    end

    test "handles whitespace-only content" do
      block = {"agent-spec yaml", "   \n   \n   "}

      {:ok, result} = AIAD.Extractor.parse_spec_block(block)
      assert is_map(result.spec)
    end
  end
end
