defmodule PrismaticClaude.ResourceRegistryDoctestTest do
  @moduledoc """
  Documentation tests to verify all examples in module documentation work correctly.

  This ensures 100% accuracy of documentation and provides living examples.
  """

  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry
  alias PrismaticClaude.ResourceRegistry.{Loader, Parser}

  doctest PrismaticClaude.ResourceRegistry
  doctest PrismaticClaude.ResourceRegistry.Loader
  doctest PrismaticClaude.ResourceRegistry.Parser

  @temp_dir Path.join(System.tmp_dir!(), "resource_registry_doctest")

  setup_all do
    # Create comprehensive test structure for documentation examples
    create_doctest_resources()

    on_exit(fn ->
      if File.exists?(@temp_dir) do
        File.rm_rf!(@temp_dir)
      end
    end)

    :ok
  end

  setup do
    # Stop any existing registry
    case Process.whereis(ResourceRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    on_exit(fn ->
      case Process.whereis(ResourceRegistry) do
        nil -> :ok
        pid -> GenServer.stop(pid)
      end
    end)

    :ok
  end

  describe "ResourceRegistry documentation examples" do
    test "lookup examples work as documented" do
      # Change to test directory for proper resource scanning
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(500)

        # Test the documented example for existing resource
        {:ok, agent} = ResourceRegistry.lookup(:agent, "archer-supreme")
        assert agent.id == "archer-supreme"
        assert agent.type == :agent

        # Test the documented example for non-existent resource
        result = ResourceRegistry.lookup(:agent, "nonexistent")
        assert result == {:error, :not_found}
      after
        File.cd!(original_cwd)
      end
    end

    test "list examples work as documented" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(500)

        # Test basic list
        agents = ResourceRegistry.list(:agent)
        assert is_list(agents)
        assert agents != []

        # Test list with limit
        limited_agents = ResourceRegistry.list(:agent, limit: 10)
        assert is_list(limited_agents)
        assert length(limited_agents) <= 10
      after
        File.cd!(original_cwd)
      end
    end

    test "search examples work as documented" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(500)

        # Test search for orchestration
        results = ResourceRegistry.search("orchestration", types: [:agent, :command])
        assert is_list(results)

        # Should find the archer-supreme agent
        assert Enum.any?(results, &(&1.id == "archer-supreme"))

        # Test search with metadata filter
        metadata_results = ResourceRegistry.search("Agent", metadata: %{"domain" => "osint"})
        assert is_list(metadata_results)
      after
        File.cd!(original_cwd)
      end
    end

    test "stats example works as documented" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(500)

        stats = ResourceRegistry.stats()

        # Verify stats structure matches documentation
        assert Map.has_key?(stats, :agents_count)
        assert Map.has_key?(stats, :commands_count)
        assert Map.has_key?(stats, :policies_count)
        assert Map.has_key?(stats, :workflows_count)
        assert Map.has_key?(stats, :sessions_count)
        assert Map.has_key?(stats, :metadata_count)
        assert Map.has_key?(stats, :total_resources)
        assert Map.has_key?(stats, :last_scan)
        assert Map.has_key?(stats, :scan_count)
        assert Map.has_key?(stats, :status)

        # Verify counts are non-negative
        assert stats.agents_count >= 0
        assert stats.total_resources >= 0
        assert stats.scan_count >= 0
        assert stats.status in [:healthy, :unhealthy]
      after
        File.cd!(original_cwd)
      end
    end

    test "rescan examples work as documented" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(500)

        # Test async rescan
        result = ResourceRegistry.rescan()
        assert result == :ok

        # Wait for async rescan
        :timer.sleep(200)

        # Test sync rescan
        {:ok, sync_result} = ResourceRegistry.rescan_sync()
        assert Map.has_key?(sync_result, :loaded)
        assert Map.has_key?(sync_result, :errors)
        assert Map.has_key?(sync_result, :duration_ms)
        assert is_integer(sync_result.loaded)
        assert is_integer(sync_result.errors)
        assert is_integer(sync_result.duration_ms)
      after
        File.cd!(original_cwd)
      end
    end
  end

  describe "Loader documentation examples" do
    test "scan_directory examples work as documented" do
      # Test AIAD directory scan
      {:ok, aiad_result} = Loader.scan_directory(Path.join(@temp_dir, ".aiad"), :aiad)

      # Verify result structure
      assert Map.has_key?(aiad_result, :agents)
      assert Map.has_key?(aiad_result, :commands)
      assert Map.has_key?(aiad_result, :total_loaded)
      assert is_list(aiad_result.agents)
      assert is_integer(aiad_result.total_loaded)

      # Test Claude directory scan
      {:ok, claude_result} = Loader.scan_directory(Path.join(@temp_dir, ".claude"), :claude)

      assert Map.has_key?(claude_result, :sessions)
      assert Map.has_key?(claude_result, :metadata)
      assert is_list(claude_result.sessions)
    end

    test "handles non-existent directory as documented" do
      non_existent = Path.join(@temp_dir, "non_existent")

      {:ok, result} = Loader.scan_directory(non_existent, :aiad)

      # Should return empty result as documented
      assert result.agents == []
      assert result.commands == []
      assert result.total_loaded == 0
      assert result.total_errors == 0
    end
  end

  describe "Parser documentation examples" do
    test "agent parsing example works as documented" do
      agent_content = """
      ---
      name: "Archer Supreme"
      version: "1.0.0"
      domain: "orchestration"
      capabilities: ["coordination", "strategy"]
      commands: ["orchestrate", "command"]
      ---

      # Archer Supreme

      Supreme orchestration agent.
      """

      result = Parser.parse_metadata(agent_content, :agent, "path/to/agent.md")

      # Verify documented output structure
      assert result["name"] == "Archer Supreme"
      assert result["version"] == "1.0.0"
      assert result["domain"] == "orchestration"
      assert result["capabilities"] == ["coordination", "strategy"]
      assert result["commands"] == ["orchestrate", "command"]
    end

    test "JSON parsing example works as documented" do
      json_content = """
      {
        "key": "value",
        "nested": {
          "data": true
        }
      }
      """

      result = Parser.parse_metadata(json_content, :metadata, "path/to/config.json")

      assert result["key"] == "value"
      assert result["nested"]["data"] == true
    end

    test "handles all documented file extensions" do
      test_cases = [
        {".md", "# Test\nMarkdown content", :agent},
        {".json", "{\"test\": true}", :metadata},
        {".yaml", "test: true", :metadata},
        {".yml", "test: true", :metadata}
      ]

      for {ext, content, type} <- test_cases do
        result = Parser.parse_metadata(content, type, "test#{ext}")
        assert is_map(result)
      end
    end

    test "type-specific pattern extraction works as documented" do
      # Agent patterns
      agent_content = """
      Domain: orchestration
      Capabilities: [coordination, strategy, execution]
      Commands: [orchestrate, coordinate, execute]
      Agent Type: supreme
      Version: 2.1.0
      """

      agent_result = Parser.parse_metadata(agent_content, :agent, "agent.md")
      assert agent_result["domain"] == "orchestration"
      assert agent_result["capabilities"] == ["coordination", "strategy", "execution"]
      assert agent_result["commands"] == ["orchestrate", "coordinate", "execute"]

      # Command patterns
      command_content = """
      # Test Command

      Usage: test [options] <target>

      ## Parameters

      - `target`: The target to test
      - `--verbose`: Enable verbose output

      ## Examples

      ```bash
      test --verbose myapp
      ```

      Domain: testing
      """

      command_result = Parser.parse_metadata(command_content, :command, "command.md")
      assert command_result["usage"] == "test [options] <target>"
      assert command_result["domain"] == "testing"
      assert is_list(command_result["parameters"])
      assert is_list(command_result["examples"])
    end
  end

  describe "Mix Task documentation examples" do
    test "all documented commands are available" do
      # This tests that the documented commands exist and have proper help
      task_module = Mix.Tasks.ResourceRegistry

      # The module should exist and have the documented functions
      assert function_exported?(task_module, :run, 1)

      # Test help output contains documented commands
      help_output =
        capture_io(fn ->
          task_module.run([])
        end)

      documented_commands = ["stats", "scan", "list", "search", "get", "health"]

      for command <- documented_commands do
        assert help_output =~ command
      end

      # Test documented options appear in help
      documented_options = ["--limit", "--verbose", "--json"]

      for option <- documented_options do
        assert help_output =~ option
      end
    end
  end

  describe "integration documentation examples" do
    test "full workflow example works as documented" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        # Start registry (documented workflow)
        start_supervised!(ResourceRegistry)
        :timer.sleep(500)

        # Lookup resource (documented)
        {:ok, agent} = ResourceRegistry.lookup(:agent, "archer-supreme")
        assert agent.type == :agent

        # Search resources (documented)
        results = ResourceRegistry.search("orchestration")
        assert results != []

        # Get stats (documented)
        stats = ResourceRegistry.stats()
        assert stats.status == :healthy

        # Rescan (documented)
        {:ok, rescan_result} = ResourceRegistry.rescan_sync()
        assert rescan_result.loaded >= 0
      after
        File.cd!(original_cwd)
      end
    end
  end

  # Helper functions

  defp create_doctest_resources do
    if File.exists?(@temp_dir) do
      File.rm_rf!(@temp_dir)
    end

    File.mkdir_p!(@temp_dir)

    # Create .aiad structure
    create_aiad_structure()

    # Create .claude structure
    create_claude_structure()
  end

  defp create_aiad_structure do
    aiad_dir = Path.join(@temp_dir, ".aiad")

    # Create agents matching documentation examples
    agents_dir = Path.join(aiad_dir, "agents")
    File.mkdir_p!(agents_dir)

    # Archer Supreme agent (referenced in documentation)
    archer_content = """
    ---
    name: "Archer Supreme"
    version: "1.0.0"
    domain: "orchestration"
    capabilities: ["coordination", "strategy", "execution"]
    commands: ["orchestrate", "coordinate", "execute"]
    agent_type: "supreme"
    ---

    # Archer Supreme

    Supreme orchestration agent for complex multi-domain operations.

    ## Capabilities

    - Strategic coordination
    - Multi-agent orchestration
    - Complex decision making
    """

    File.write!(Path.join(agents_dir, "archer-supreme.md"), archer_content)

    # OSINT agent for metadata filter examples
    osint_content = """
    ---
    name: "OSINT Agent"
    version: "1.2.0"
    domain: "osint"
    capabilities: ["intelligence", "reconnaissance"]
    ---

    # OSINT Agent

    Open Source Intelligence gathering agent.
    """

    File.write!(Path.join(agents_dir, "osint-agent.md"), osint_content)

    # Create commands
    commands_dir = Path.join(aiad_dir, "commands")
    File.mkdir_p!(commands_dir)

    orchestrate_content = """
    ---
    name: "Orchestrate Command"
    usage: "orchestrate [options] <operation>"
    domain: "orchestration"
    ---

    # Orchestrate Command

    Primary orchestration command for complex operations.

    ## Parameters

    - `operation`: The operation to orchestrate
    - `--verbose`: Enable verbose output

    ## Examples

    ```bash
    orchestrate --verbose complex_operation
    ```
    """

    File.write!(Path.join(commands_dir, "orchestrate.md"), orchestrate_content)

    investigate_content = """
    ---
    name: "Investigate Command"
    usage: "investigate <target>"
    domain: "osint"
    ---

    # Investigate Command

    Command for conducting investigations.
    """

    File.write!(Path.join(commands_dir, "investigate.md"), investigate_content)

    # Create policies
    policies_dir = Path.join(aiad_dir, "policies")
    File.mkdir_p!(policies_dir)

    security_policy_content = """
    ---
    name: "Security Policy"
    enforcement: "strict"
    compliance: "GDPR, SOC2"
    ---

    # Security Policy

    Defines security requirements and enforcement mechanisms.
    """

    File.write!(Path.join(policies_dir, "security-policy.md"), security_policy_content)

    # Create workflows
    workflows_dir = Path.join(aiad_dir, "workflows")
    File.mkdir_p!(workflows_dir)

    deployment_workflow = """
    ---
    name: "Deployment Workflow"
    triggers: ["push", "release"]
    ---

    # Deployment Workflow

    1. Run tests
    2. Build application
    3. Deploy to production
    """

    File.write!(Path.join(workflows_dir, "deployment.md"), deployment_workflow)

    # Create metadata files
    config_json = """
    {
      "version": "1.0.0",
      "key": "value",
      "nested": {
        "data": true
      }
    }
    """

    File.write!(Path.join(aiad_dir, "config.json"), config_json)

    config_yaml = """
    version: 1.0.0
    test: true
    settings:
      enabled: true
    """

    File.write!(Path.join(aiad_dir, "config.yaml"), config_yaml)
  end

  defp create_claude_structure do
    claude_dir = Path.join(@temp_dir, ".claude")

    # Create session context
    session_context_dir = Path.join(claude_dir, "session-context")
    File.mkdir_p!(session_context_dir)

    session_content = """
    # Session Context - 2026-02-23

    ## Objectives
    - Test ResourceRegistry system
    - Validate documentation examples

    ## Actions Taken
    - Created comprehensive test resources
    - Verified all documentation examples

    ## Key Decisions
    - Use ETS for storage
    - Implement hot-reload
    """

    File.write!(Path.join(session_context_dir, "2026-02-23-test-session.md"), session_content)

    # Create metadata
    claude_config = """
    {
      "claude_config": {
        "version": "1.0.0",
        "features": ["resource_registry", "hot_reload"]
      }
    }
    """

    File.write!(Path.join(claude_dir, "config.json"), claude_config)
  end

  defp capture_io(fun) do
    ExUnit.CaptureIO.capture_io(fun)
  end
end
