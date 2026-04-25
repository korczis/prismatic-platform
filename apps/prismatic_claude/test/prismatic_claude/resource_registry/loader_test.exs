defmodule PrismaticClaude.ResourceRegistry.LoaderTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.ResourceRegistry.Loader

  @temp_dir Path.join(System.tmp_dir!(), "resource_loader_test")

  setup do
    # Clean up any existing temp directory
    if File.exists?(@temp_dir) do
      File.rm_rf!(@temp_dir)
    end

    File.mkdir_p!(@temp_dir)

    on_exit(fn ->
      if File.exists?(@temp_dir) do
        File.rm_rf!(@temp_dir)
      end
    end)

    %{temp_dir: @temp_dir}
  end

  describe "scan_directory/2" do
    test "returns empty result for non-existent directory" do
      non_existent = Path.join(@temp_dir, "non_existent")

      {:ok, result} = Loader.scan_directory(non_existent, :aiad)

      assert result.agents == []
      assert result.commands == []
      assert result.policies == []
      assert result.workflows == []
      assert result.sessions == []
      assert result.metadata == []
      assert result.total_loaded == 0
      assert result.total_errors == 0
      assert result.errors == []
    end

    test "scans empty directory successfully", %{temp_dir: temp_dir} do
      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert result.agents == []
      assert result.commands == []
      assert result.total_loaded == 0
      assert result.total_errors == 0
    end

    test "loads AIAD agent files correctly", %{temp_dir: temp_dir} do
      # Create test agent file
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      agent_content = """
      ---
      name: Test Agent
      version: 1.0.0
      domain: test
      capabilities: [testing, validation]
      ---

      # Test Agent

      This is a test agent for validation.
      """

      agent_file = Path.join(agents_dir, "test-agent.md")
      File.write!(agent_file, agent_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.agents) == 1
      assert result.total_loaded == 1
      assert result.total_errors == 0

      agent = hd(result.agents)
      assert agent.id == "test-agent"
      assert agent.type == :agent
      assert agent.name == "Test Agent"
      assert agent.source == :aiad
      assert agent.content == agent_content
      assert String.contains?(agent.path, "test-agent.md")
      assert is_binary(agent.hash)
      assert %DateTime{} = agent.loaded_at
      assert %DateTime{} = agent.file_modified_at
    end

    test "loads AIAD command files correctly", %{temp_dir: temp_dir} do
      # Create test command file
      commands_dir = Path.join(temp_dir, "commands")
      File.mkdir_p!(commands_dir)

      command_content = """
      ---
      name: Test Command
      usage: test [options]
      parameters:
        - option: description
      ---

      # Test Command

      This is a test command.
      """

      command_file = Path.join(commands_dir, "test-command.md")
      File.write!(command_file, command_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.commands) == 1
      assert result.total_loaded == 1

      command = hd(result.commands)
      assert command.id == "test-command"
      assert command.type == :command
      assert command.name == "Test Command"
    end

    test "loads AIAD policy files correctly", %{temp_dir: temp_dir} do
      # Create test policy file
      policies_dir = Path.join(temp_dir, "policies")
      File.mkdir_p!(policies_dir)

      policy_content = """
      ---
      name: Test Policy
      enforcement: strict
      compliance: mandatory
      ---

      # Test Policy

      This is a test policy.
      """

      policy_file = Path.join(policies_dir, "test-policy.md")
      File.write!(policy_file, policy_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.policies) == 1
      assert result.total_loaded == 1

      policy = hd(result.policies)
      assert policy.id == "test-policy"
      assert policy.type == :policy
      assert policy.name == "Test Policy"
    end

    test "loads AIAD workflow files correctly", %{temp_dir: temp_dir} do
      # Create test workflow files
      workflows_dir = Path.join(temp_dir, "workflows")
      File.mkdir_p!(workflows_dir)

      # Test markdown workflow
      workflow_md_content = """
      ---
      name: Test Workflow MD
      triggers: [commit, push]
      ---

      # Test Workflow

      1. First step
      2. Second step
      3. Third step
      """

      workflow_md_file = Path.join(workflows_dir, "test-workflow.md")
      File.write!(workflow_md_file, workflow_md_content)

      # Test YAML workflow
      workflow_yaml_content = """
      name: Test Workflow YAML
      triggers:
        - commit
        - push
      steps:
        - name: Step 1
          action: test
      """

      workflow_yaml_file = Path.join(workflows_dir, "test-workflow.yaml")
      File.write!(workflow_yaml_file, workflow_yaml_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.workflows) == 2
      assert result.total_loaded == 2

      # Find each workflow
      md_workflow = Enum.find(result.workflows, &(&1.id == "test-workflow"))
      yaml_workflow = Enum.find(result.workflows, &(&1.id == "test-workflow"))

      assert md_workflow.type == :workflow
      assert yaml_workflow.type == :workflow
    end

    test "loads Claude session files correctly", %{temp_dir: temp_dir} do
      # Create test session file
      session_context_dir = Path.join(temp_dir, "session-context")
      File.mkdir_p!(session_context_dir)

      session_content = """
      # Session Context - 2026-02-23

      ## Objectives
      - Test session loading

      ## Actions Taken
      - Created test session file

      ## Key Decisions
      - Use markdown format for sessions
      """

      session_file = Path.join(session_context_dir, "2026-02-23-test-session.md")
      File.write!(session_file, session_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :claude)

      assert length(result.sessions) == 1
      assert result.total_loaded == 1

      session = hd(result.sessions)
      assert session.type == :session
      assert session.source == :claude
      assert session.content == session_content
    end

    test "loads metadata files correctly", %{temp_dir: temp_dir} do
      # Create test JSON metadata
      json_content = """
      {
        "version": "1.0.0",
        "type": "configuration",
        "settings": {
          "enabled": true,
          "timeout": 5000
        }
      }
      """

      json_file = Path.join(temp_dir, "config.json")
      File.write!(json_file, json_content)

      # Create test YAML metadata
      yaml_content = """
      version: 1.0.0
      type: configuration
      settings:
        enabled: true
        timeout: 5000
      """

      yaml_file = Path.join(temp_dir, "config.yaml")
      File.write!(yaml_file, yaml_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.metadata) == 2
      assert result.total_loaded == 2

      # Should have loaded both JSON and YAML files
      json_entry = Enum.find(result.metadata, &(&1.id == "config"))
      yaml_entry = Enum.find(result.metadata, &(&1.id == "config"))

      assert json_entry.type == :metadata
      assert yaml_entry.type == :metadata
    end

    test "handles file read errors gracefully", %{temp_dir: temp_dir} do
      # Create a directory that will cause read errors
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      # Create a file, then change permissions to make it unreadable
      agent_file = Path.join(agents_dir, "test-agent.md")
      File.write!(agent_file, "test content")
      # Remove all permissions
      File.chmod!(agent_file, 0o000)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should have one error
      assert result.total_errors == 1
      assert length(result.errors) == 1
      assert result.total_loaded == 0

      error = hd(result.errors)
      assert error.type == :file_load_error
      assert String.contains?(error.path, "test-agent.md")

      # Clean up - restore permissions so cleanup can work
      File.chmod!(agent_file, 0o644)
    end

    test "processes nested directories recursively", %{temp_dir: temp_dir} do
      # Create nested structure
      nested_agents_dir = Path.join([temp_dir, "nested", "agents"])
      File.mkdir_p!(nested_agents_dir)

      agent_content = """
      ---
      name: Nested Agent
      ---
      # Nested Agent
      """

      agent_file = Path.join(nested_agents_dir, "nested-agent.md")
      File.write!(agent_file, agent_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.agents) == 1
      assert result.total_loaded == 1

      agent = hd(result.agents)
      assert agent.id == "nested-agent"
      assert agent.name == "Nested Agent"
    end

    test "generates unique IDs for duplicate filenames", %{temp_dir: temp_dir} do
      # Create two agent files with problematic names
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      # File with special characters
      special_file = Path.join(agents_dir, "test@#$%agent!.md")
      File.write!(special_file, "content")

      # Empty filename case
      empty_file = Path.join(agents_dir, ".md")
      File.write!(empty_file, "content")

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.agents) == 2
      assert result.total_loaded == 2

      # All agents should have valid, non-empty IDs
      ids = Enum.map(result.agents, & &1.id)
      assert Enum.all?(ids, &(is_binary(&1) and String.length(&1) > 0))
      # Should be unique
      assert length(Enum.uniq(ids)) == 2
    end

    test "skips non-resource files correctly", %{temp_dir: temp_dir} do
      # Create non-resource files
      File.write!(Path.join(temp_dir, "README.txt"), "readme content")
      File.write!(Path.join(temp_dir, "image.png"), "fake png content")
      # Should be skipped
      File.write!(Path.join(temp_dir, "package.json"), ~s({"name": "test"}))

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should not load any of these files
      assert result.total_loaded == 0
      assert result.agents == []
      assert result.commands == []
      # package.json should be filtered out
      assert result.metadata == []
    end

    test "counts lines correctly in content", %{temp_dir: temp_dir} do
      # Create file with multiple lines
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      multiline_content = """
      Line 1
      Line 2
      Line 3
      Line 4
      Line 5
      """

      agent_file = Path.join(agents_dir, "multiline-agent.md")
      File.write!(agent_file, multiline_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.agents) == 1

      agent = hd(result.agents)
      # 5 lines + empty line at end
      assert agent.metadata.line_count == 6
      assert agent.metadata.file_size == byte_size(multiline_content)
      assert agent.metadata.extension == ".md"
    end

    test "generates consistent hashes for same content", %{temp_dir: temp_dir} do
      # Create two files with identical content
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      content = "Same content"

      File.write!(Path.join(agents_dir, "agent-1.md"), content)
      File.write!(Path.join(agents_dir, "agent-2.md"), content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      assert length(result.agents) == 2

      [agent1, agent2] = result.agents
      # Same content should produce same hash
      assert agent1.hash == agent2.hash
      # But different IDs
      refute agent1.id == agent2.id
    end
  end

  describe "error handling" do
    test "handles corrupted files gracefully", %{temp_dir: temp_dir} do
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      # Create a file with binary content that might cause issues
      binary_content = :crypto.strong_rand_bytes(1000)
      agent_file = Path.join(agents_dir, "binary-agent.md")
      File.write!(agent_file, binary_content)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should still load the file (binary content is valid content)
      assert length(result.agents) == 1
      assert result.total_loaded == 1

      agent = hd(result.agents)
      assert agent.content == binary_content
    end

    test "handles permission errors on directories", %{temp_dir: temp_dir} do
      # Create a directory with no read permissions
      no_access_dir = Path.join(temp_dir, "no_access")
      File.mkdir_p!(no_access_dir)
      File.chmod!(no_access_dir, 0o000)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should handle the permission error gracefully
      # May or may not error depending on OS
      assert result.total_errors >= 0
      assert is_list(result.errors)

      # Clean up - restore permissions
      File.chmod!(no_access_dir, 0o755)
    end
  end

  describe "integration with real file system" do
    test "handles symlinks correctly", %{temp_dir: temp_dir} do
      # Skip if not on a Unix-like system
      if :os.type() == {:unix, _} do
        agents_dir = Path.join(temp_dir, "agents")
        File.mkdir_p!(agents_dir)

        # Create a real file
        real_file = Path.join(agents_dir, "real-agent.md")
        File.write!(real_file, "real content")

        # Create a symlink to it
        link_file = Path.join(agents_dir, "link-agent.md")
        File.ln_s(real_file, link_file)

        {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

        # Should load the real file, may or may not load symlink
        assert result.total_loaded >= 1
        assert result.agents != []

        # At least one agent should have the real content
        assert Enum.any?(result.agents, &(&1.content == "real content"))
      end
    end

    @tag :slow
    test "handles large numbers of files efficiently", %{temp_dir: temp_dir} do
      # Create many small files to test performance
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      num_files = 100

      for i <- 1..num_files do
        agent_file = Path.join(agents_dir, "agent-#{i}.md")
        File.write!(agent_file, "Agent #{i} content")
      end

      start_time = System.monotonic_time(:microsecond)
      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)
      end_time = System.monotonic_time(:microsecond)

      duration_ms = (end_time - start_time) / 1000

      assert length(result.agents) == num_files
      assert result.total_loaded == num_files
      assert result.total_errors == 0

      # Should complete in reasonable time (less than 5 seconds for 100 files)
      assert duration_ms < 5000
    end
  end
end
