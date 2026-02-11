defmodule AppIde.AIAD.ScannerTest do
  use ExUnit.Case, async: true

  alias AppIde.AIAD.Scanner

  @fixture_root Path.join([System.tmp_dir!(), "app_ide_scanner_test_#{:rand.uniform(100_000)}"])

  setup do
    # Create fixture directory structure
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/agents"))
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/commands"))
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/policies"))
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/pipelines"))
    File.mkdir_p!(Path.join(@fixture_root, ".aiad/patterns"))
    File.mkdir_p!(Path.join(@fixture_root, ".claude/workflows"))
    File.mkdir_p!(Path.join(@fixture_root, ".claude/protocols"))
    File.mkdir_p!(Path.join(@fixture_root, ".claude/session-context"))

    # Create sample agent file
    File.write!(
      Path.join(@fixture_root, ".aiad/agents/test-agent.agent.md"),
      """
      # test-agent

      **Agent ID**: `test-agent` **Version**: 1.0.0 **Type**: specialist **Hierarchy Level**: L2 **Status**: active

      ## Purpose

      A test agent for unit testing the AIAD scanner.

      ## Agent Specification

      `agent-spec yaml agent-spec: id: "test-agent" version: "1.0.0" name: "test-agent" tier: specialist model: "sonnet" tools: [Read, Write, Edit] domains: - "testing" - "quality"`
      """
    )

    # Create sample command file
    File.write!(
      Path.join(@fixture_root, ".aiad/commands/test-cmd.cmd.md"),
      """
      # /test-cmd - Command Specification

      **Command**: `/test-cmd` **Agent**: `test-agent` **Category**: testing **Priority**: normal

      ## Description

      A test command for unit testing the AIAD scanner.

      ## Command Specification

      `command-spec yaml command-spec: id: "test-cmd" name: "/test-cmd" version: "1.0.0" agent: "test-agent" category: "testing"`
      """
    )

    # Create sample policy file
    File.write!(
      Path.join(@fixture_root, ".aiad/policies/test-enforcement.policy.md"),
      """
      # Test Enforcement Policy

      **Policy ID**: `test-enforcement`
      **Version**: 1.0.0
      **Status**: MANDATORY

      ## Purpose

      A test policy for unit testing.
      """
    )

    # Create sample pipeline file
    File.write!(
      Path.join(@fixture_root, ".aiad/pipelines/test-flow.pipe.md"),
      """
      # Test Pipeline

      **Version**: 1.0.0

      ## Description

      A test pipeline for unit testing.

      `pipeline-spec yaml pipeline-spec: id: "test-flow" name: "Test Pipeline" version: "1.0.0" category: "testing"`
      """
    )

    # Create sample pattern file
    File.write!(
      Path.join(@fixture_root, ".aiad/patterns/test-safety.pattern.md"),
      """
      # Test Safety Pattern

      **Version**: 1.0.0

      ## Purpose

      A test pattern for unit testing.
      """
    )

    # Create sample workflow file
    File.write!(
      Path.join(@fixture_root, ".claude/workflows/test-workflow.md"),
      """
      # Test Workflow

      ## Description

      A test workflow for unit testing.
      """
    )

    # Create sample protocol file
    File.write!(
      Path.join(@fixture_root, ".claude/protocols/TEST-PROTOCOL.md"),
      """
      # Test Protocol

      ## Purpose

      A test protocol for unit testing.
      """
    )

    # Create sample session context file
    File.write!(
      Path.join(@fixture_root, ".claude/session-context/2026-02-11-test-session.md"),
      """
      # Test Session

      ## Objectives

      Test session for unit testing.
      """
    )

    on_exit(fn ->
      File.rm_rf!(@fixture_root)
    end)

    :ok
  end

  describe "resource_types/0" do
    test "returns all supported resource types" do
      types = Scanner.resource_types()

      assert :agent in types
      assert :command in types
      assert :policy in types
      assert :pipeline in types
      assert :pattern in types
      assert :workflow in types
      assert :protocol in types
      assert :session_context in types
    end
  end

  describe "scan_all/1" do
    test "discovers all resource types" do
      {:ok, resources} = Scanner.scan_all(@fixture_root)

      assert length(resources) >= 8

      types = Enum.map(resources, & &1.type) |> Enum.uniq()
      assert :agent in types
      assert :command in types
      assert :policy in types
      assert :pipeline in types
      assert :pattern in types
      assert :workflow in types
      assert :protocol in types
      assert :session_context in types
    end

    test "returns empty list for non-existent project root" do
      {:ok, resources} = Scanner.scan_all("/non/existent/path")
      assert resources == []
    end
  end

  describe "scan_agents/1" do
    test "discovers agent files" do
      {:ok, agents} = Scanner.scan_agents(@fixture_root)

      assert length(agents) == 1
      agent = hd(agents)

      assert agent.id == "test-agent"
      assert agent.type == :agent
      assert agent.name == "test-agent"
      assert is_binary(agent.path)
      assert is_binary(agent.description)
      assert %DateTime{} = agent.scanned_at
    end

    test "extracts agent metadata" do
      {:ok, [agent]} = Scanner.scan_agents(@fixture_root)

      assert Map.get(agent.metadata, :version) == "1.0.0"
      assert Map.get(agent.metadata, :status) == "active"
      assert Map.get(agent.metadata, :hierarchy_level) == "L2"
    end

    test "extracts spec block metadata" do
      {:ok, [agent]} = Scanner.scan_agents(@fixture_root)

      assert Map.get(agent.metadata, :spec_id) == "test-agent"
      assert Map.get(agent.metadata, :spec_version) == "1.0.0"
      assert Map.get(agent.metadata, :tier) == "specialist"
      assert Map.get(agent.metadata, :model) == "sonnet"
      assert Map.get(agent.metadata, :tools) == ["Read", "Write", "Edit"]
    end
  end

  describe "scan_commands/1" do
    test "discovers command files" do
      {:ok, commands} = Scanner.scan_commands(@fixture_root)

      assert length(commands) == 1
      cmd = hd(commands)

      assert cmd.id == "test-cmd"
      assert cmd.type == :command
      assert cmd.description =~ "test command"
    end

    test "extracts command metadata" do
      {:ok, [cmd]} = Scanner.scan_commands(@fixture_root)

      assert Map.get(cmd.metadata, :category) == "testing"
      assert Map.get(cmd.metadata, :priority) == "normal"
    end
  end

  describe "scan_policies/1" do
    test "discovers policy files" do
      {:ok, policies} = Scanner.scan_policies(@fixture_root)

      assert length(policies) >= 1

      policy = Enum.find(policies, &(&1.id == "test-enforcement"))
      assert policy != nil
      assert policy.type == :policy
    end
  end

  describe "scan_pipelines/1" do
    test "discovers pipeline files" do
      {:ok, pipelines} = Scanner.scan_pipelines(@fixture_root)

      assert length(pipelines) == 1
      pipeline = hd(pipelines)

      assert pipeline.id == "test-flow"
      assert pipeline.type == :pipeline
    end
  end

  describe "scan_patterns/1" do
    test "discovers pattern files" do
      {:ok, patterns} = Scanner.scan_patterns(@fixture_root)

      assert length(patterns) == 1
      pattern = hd(patterns)

      assert pattern.id == "test-safety"
      assert pattern.type == :pattern
    end
  end

  describe "scan_workflows/1" do
    test "discovers workflow files" do
      {:ok, workflows} = Scanner.scan_workflows(@fixture_root)

      assert length(workflows) == 1
      workflow = hd(workflows)

      assert workflow.id == "test-workflow"
      assert workflow.type == :workflow
    end
  end

  describe "scan_protocols/1" do
    test "discovers protocol files" do
      {:ok, protocols} = Scanner.scan_protocols(@fixture_root)

      assert length(protocols) == 1
      protocol = hd(protocols)

      assert protocol.id == "TEST-PROTOCOL"
      assert protocol.type == :protocol
    end
  end

  describe "scan_session_contexts/1" do
    test "discovers session context files" do
      {:ok, sessions} = Scanner.scan_session_contexts(@fixture_root)

      assert length(sessions) == 1
      session = hd(sessions)

      assert session.id == "2026-02-11-test-session"
      assert session.type == :session_context
    end
  end

  describe "scan_type/2" do
    test "returns error for unknown type" do
      assert {:error, {:unknown_resource_type, :invalid}} =
               Scanner.scan_type(@fixture_root, :invalid)
    end

    test "returns empty list for missing directory" do
      {:ok, resources} = Scanner.scan_type("/non/existent", :agent)
      assert resources == []
    end
  end

  describe "extract_name/1" do
    test "extracts markdown heading" do
      assert Scanner.extract_name("# My Agent\n\nSome content") == "My Agent"
    end

    test "returns nil for content without heading" do
      assert Scanner.extract_name("No heading here") == nil
    end
  end

  describe "parse_yaml_like/1" do
    test "extracts key-value pairs from YAML-like content" do
      content = """
      id: "test-id"
      version: "2.0.0"
      name: "Test Name"
      tier: supreme
      model: "claude-opus-4.5"
      tools: [Read, Write, Edit, Bash]
      """

      result = Scanner.parse_yaml_like(content)

      assert result.spec_id == "test-id"
      assert result.spec_version == "2.0.0"
      assert result.spec_name == "Test Name"
      assert result.tier == "supreme"
      assert result.model == "claude-opus-4.5"
      assert result.tools == ["Read", "Write", "Edit", "Bash"]
    end

    test "handles missing fields gracefully" do
      result = Scanner.parse_yaml_like("empty content")
      assert result == %{}
    end
  end

  describe "parse_file/2" do
    test "parses a single file" do
      path = Path.join(@fixture_root, ".aiad/agents/test-agent.agent.md")
      resource = Scanner.parse_file(path, :agent)

      assert resource != nil
      assert resource.type == :agent
      assert resource.id == "test-agent"
    end

    test "returns nil for non-existent file" do
      resource = Scanner.parse_file("/non/existent/file.md", :agent)
      assert resource == nil
    end
  end
end
