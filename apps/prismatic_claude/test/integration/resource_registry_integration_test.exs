defmodule PrismaticClaude.ResourceRegistryIntegrationTest do
  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry
  alias PrismaticClaude.ResourceRegistry.{Loader, Parser}

  @temp_dir Path.join(System.tmp_dir!(), "resource_registry_integration_test")
  @aiad_dir Path.join(@temp_dir, ".aiad")
  @claude_dir Path.join(@temp_dir, ".claude")

  setup do
    # Clean up any existing temp directory
    if File.exists?(@temp_dir) do
      File.rm_rf!(@temp_dir)
    end

    File.mkdir_p!(@temp_dir)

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

      if File.exists?(@temp_dir) do
        File.rm_rf!(@temp_dir)
      end
    end)

    %{temp_dir: @temp_dir, aiad_dir: @aiad_dir, claude_dir: @claude_dir}
  end

  describe "end-to-end resource loading" do
    test "loads complete AIAD and Claude resource structure", %{aiad_dir: aiad_dir, claude_dir: claude_dir} do
      # Create comprehensive test structure
      create_test_aiad_structure(aiad_dir)
      create_test_claude_structure(claude_dir)

      # Change to temp directory so ResourceRegistry scans it
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        # Start ResourceRegistry - it will automatically scan .aiad and .claude
        start_supervised!(ResourceRegistry)

        # Wait for initial scan to complete
        :timer.sleep(500)

        # Verify all resource types were loaded
        stats = ResourceRegistry.stats()

        assert stats.agents_count >= 3
        assert stats.commands_count >= 2
        assert stats.policies_count >= 1
        assert stats.workflows_count >= 2
        assert stats.sessions_count >= 1
        assert stats.metadata_count >= 2
        assert stats.total_resources >= 11

        # Verify specific resources can be looked up
        {:ok, archer_agent} = ResourceRegistry.lookup(:agent, "archer-supreme")
        assert archer_agent.name == "Archer Supreme"
        assert archer_agent.type == :agent
        assert archer_agent.source == :aiad

        {:ok, orchestrate_cmd} = ResourceRegistry.lookup(:command, "orchestrate")
        assert orchestrate_cmd.name == "Orchestrate"
        assert orchestrate_cmd.type == :command

        # Verify search functionality
        search_results = ResourceRegistry.search("orchestration")
        assert length(search_results) >= 2

        # Verify list functionality with filters
        all_agents = ResourceRegistry.list(:agent)
        assert length(all_agents) >= 3

        osint_agents =
          ResourceRegistry.list(:agent,
            filter: fn entry ->
              get_in(entry.parsed_metadata, ["domain"]) == "osint"
            end
          )

        assert osint_agents != []

        # Verify metadata was parsed correctly
        {:ok, osint_agent} = ResourceRegistry.lookup(:agent, "osint-specialist")
        assert osint_agent.parsed_metadata["domain"] == "osint"
        assert osint_agent.parsed_metadata["capabilities"] == ["intelligence", "reconnaissance"]
      after
        File.cd!(original_cwd)
      end
    end

    test "handles hot-reload correctly", %{aiad_dir: aiad_dir} do
      # Create initial structure
      create_basic_aiad_structure(aiad_dir)

      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(200)

        initial_stats = ResourceRegistry.stats()
        initial_count = initial_stats.total_resources

        # Add new resource
        new_agent_dir = Path.join(aiad_dir, "agents")
        new_agent_file = Path.join(new_agent_dir, "new-agent.md")

        File.write!(new_agent_file, """
        ---
        name: New Agent
        domain: dynamic
        ---
        # New Agent
        Dynamically added agent for testing.
        """)

        # Trigger rescan
        {:ok, result} = ResourceRegistry.rescan_sync()

        assert result.loaded > initial_count

        # Verify new resource is available
        {:ok, new_agent} = ResourceRegistry.lookup(:agent, "new-agent")
        assert new_agent.name == "New Agent"
        assert new_agent.parsed_metadata["domain"] == "dynamic"
      after
        File.cd!(original_cwd)
      end
    end

    test "handles resource modifications correctly", %{aiad_dir: aiad_dir} do
      create_basic_aiad_structure(aiad_dir)

      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(200)

        # Get original resource
        {:ok, original_agent} = ResourceRegistry.lookup(:agent, "archer-supreme")
        original_hash = original_agent.hash

        # Modify the resource
        agent_file = Path.join([aiad_dir, "agents", "archer-supreme.md"])

        modified_content = """
        ---
        name: Archer Supreme Modified
        version: 2.0.0
        domain: orchestration
        ---
        # Archer Supreme Modified
        Modified agent content for testing.
        """

        File.write!(agent_file, modified_content)

        # Trigger rescan
        ResourceRegistry.rescan_sync()

        # Verify resource was updated
        {:ok, updated_agent} = ResourceRegistry.lookup(:agent, "archer-supreme")
        assert updated_agent.name == "Archer Supreme Modified"
        assert updated_agent.parsed_metadata["version"] == "2.0.0"
        assert updated_agent.hash != original_hash
      after
        File.cd!(original_cwd)
      end
    end

    test "handles resource deletion correctly", %{aiad_dir: aiad_dir} do
      create_basic_aiad_structure(aiad_dir)

      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(200)

        # Verify resource exists
        {:ok, _agent} = ResourceRegistry.lookup(:agent, "archer-supreme")

        # Delete the resource file
        agent_file = Path.join([aiad_dir, "agents", "archer-supreme.md"])
        File.rm!(agent_file)

        # Trigger rescan
        ResourceRegistry.rescan_sync()

        # Verify resource was removed
        assert ResourceRegistry.lookup(:agent, "archer-supreme") == {:error, :not_found}
      after
        File.cd!(original_cwd)
      end
    end

    test "handles errors gracefully during scanning", %{aiad_dir: aiad_dir} do
      create_basic_aiad_structure(aiad_dir)

      # Create a file that will cause parsing errors
      agents_dir = Path.join(aiad_dir, "agents")
      error_file = Path.join(agents_dir, "error-agent.md")
      File.write!(error_file, "corrupted content")
      # Make unreadable
      File.chmod!(error_file, 0o000)

      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(200)

        stats = ResourceRegistry.stats()

        # Should still be healthy despite errors
        assert stats.status == :healthy

        # Should have loaded other resources successfully
        assert stats.total_resources > 0
      after
        File.cd!(original_cwd)
        # Restore permissions for cleanup
        File.chmod!(error_file, 0o644)
      end
    end

    test "telemetry events are emitted correctly", %{aiad_dir: aiad_dir} do
      create_basic_aiad_structure(aiad_dir)

      test_pid = self()

      # Attach test telemetry handler
      :telemetry.attach(
        "integration-test-handler",
        [:prismatic_claude, :resource_registry, :scan_complete],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)

        # Should receive scan_complete event
        assert_receive {:telemetry, [:prismatic_claude, :resource_registry, :scan_complete], measurements, metadata},
                       5000

        assert is_integer(measurements.duration_ms)
        assert is_integer(measurements.total_loaded)
        assert is_integer(measurements.total_errors)

        assert is_integer(metadata.agents_count)
        assert is_integer(metadata.commands_count)
        assert is_integer(metadata.policies_count)
        assert is_integer(metadata.workflows_count)
        assert is_integer(metadata.sessions_count)
        assert is_integer(metadata.metadata_count)
      after
        File.cd!(original_cwd)
        :telemetry.detach("integration-test-handler")
      end
    end

    @tag :performance
    test "handles large resource sets efficiently", %{aiad_dir: aiad_dir} do
      # Create many resources
      agents_dir = Path.join(aiad_dir, "agents")
      File.mkdir_p!(agents_dir)

      num_agents = 50

      for i <- 1..num_agents do
        agent_content = """
        ---
        name: Agent #{i}
        version: 1.0.0
        domain: performance_test
        capabilities: [test_#{i}]
        ---
        # Agent #{i}
        Performance test agent number #{i}.
        """

        agent_file = Path.join(agents_dir, "agent-#{i}.md")
        File.write!(agent_file, agent_content)
      end

      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_time = System.monotonic_time(:microsecond)
        start_supervised!(ResourceRegistry)
        # Wait for scan to complete
        :timer.sleep(1000)

        stats = ResourceRegistry.stats()
        end_time = System.monotonic_time(:microsecond)

        duration_ms = (end_time - start_time) / 1000

        # Should have loaded all agents
        assert stats.agents_count == num_agents

        # Should complete in reasonable time (less than 10 seconds for 50 agents)
        assert duration_ms < 10_000

        # Search should be efficient
        search_start = System.monotonic_time(:microsecond)
        results = ResourceRegistry.search("performance_test")
        search_end = System.monotonic_time(:microsecond)
        search_duration = (search_end - search_start) / 1000

        assert length(results) == num_agents
        # Search should complete in under 100ms
        assert search_duration < 100
      after
        File.cd!(original_cwd)
      end
    end
  end

  describe "cross-module integration" do
    test "Loader and Parser work together correctly", %{aiad_dir: aiad_dir} do
      create_test_aiad_structure(aiad_dir)

      # Test direct Loader + Parser integration
      {:ok, results} = Loader.scan_directory(aiad_dir, :aiad)

      assert results.total_loaded >= 3
      assert length(results.agents) >= 3

      # Verify parsed metadata is correct
      archer_agent = Enum.find(results.agents, &(&1.id == "archer-supreme"))
      assert archer_agent
      assert archer_agent.parsed_metadata["name"] == "Archer Supreme"
      assert archer_agent.parsed_metadata["domain"] == "orchestration"
      assert is_list(archer_agent.parsed_metadata["capabilities"])

      # Test Parser directly on content
      {:ok, agent_content} = File.read(archer_agent.path)
      direct_parsed = Parser.parse_metadata(agent_content, :agent, archer_agent.path)

      # Should get same results
      assert direct_parsed["name"] == archer_agent.parsed_metadata["name"]
      assert direct_parsed["domain"] == archer_agent.parsed_metadata["domain"]
    end

    test "ResourceRegistry integrates with Application correctly" do
      # This is tested by the very fact that we can start_supervised! and it works
      # But let's verify the ETS tables are created properly
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)

        # All expected ETS tables should exist and be accessible
        expected_tables = [
          :prismatic_claude_agents,
          :prismatic_claude_commands,
          :prismatic_claude_policies,
          :prismatic_claude_workflows,
          :prismatic_claude_sessions,
          :prismatic_claude_metadata
        ]

        for table <- expected_tables do
          assert :ets.whereis(table) != :undefined
          # Should be able to perform basic operations
          assert :ets.info(table, :size) >= 0
        end

        # Health check should pass
        assert ResourceRegistry.health() == :ok
      after
        File.cd!(original_cwd)
      end
    end
  end

  # Helper functions for creating test structures

  defp create_test_aiad_structure(aiad_dir) do
    create_basic_aiad_structure(aiad_dir)

    # Add additional resources for comprehensive testing

    # More agents
    agents_dir = Path.join(aiad_dir, "agents")

    File.write!(Path.join(agents_dir, "osint-specialist.md"), """
    ---
    name: OSINT Specialist
    version: 1.5.0
    domain: osint
    capabilities: [intelligence, reconnaissance]
    ---
    # OSINT Specialist
    Specialized agent for open source intelligence gathering.
    """)

    # More commands
    commands_dir = Path.join(aiad_dir, "commands")

    File.write!(Path.join(commands_dir, "investigate.md"), """
    ---
    name: Investigate
    usage: investigate <target>
    domain: osint
    ---
    # Investigate Command
    Command for conducting investigations.
    """)

    # Add workflows
    workflows_dir = Path.join(aiad_dir, "workflows")
    File.mkdir_p!(workflows_dir)

    File.write!(Path.join(workflows_dir, "deployment.md"), """
    ---
    name: Deployment Workflow
    triggers: [push, release]
    ---
    # Deployment Workflow
    1. Run tests
    2. Build application
    3. Deploy to production
    """)

    File.write!(Path.join(workflows_dir, "security-scan.yaml"), """
    name: Security Scan Workflow
    triggers:
      - commit
      - pull_request
    steps:
      - name: Security Scan
        action: scan_security
      - name: Report Results
        action: report
    """)

    # Add metadata files
    File.write!(Path.join(aiad_dir, "config.json"), """
    {
      "version": "1.0.0",
      "aiad_config": {
        "enabled": true,
        "scan_interval": 30000
      }
    }
    """)

    File.write!(Path.join(aiad_dir, "settings.yaml"), """
    version: 1.0.0
    settings:
      auto_load: true
      cache_enabled: true
    """)
  end

  defp create_basic_aiad_structure(aiad_dir) do
    # Create agents
    agents_dir = Path.join(aiad_dir, "agents")
    File.mkdir_p!(agents_dir)

    File.write!(Path.join(agents_dir, "archer-supreme.md"), """
    ---
    name: Archer Supreme
    version: 1.0.0
    domain: orchestration
    capabilities: [coordination, strategy, execution]
    commands: [orchestrate, coordinate, execute]
    ---
    # Archer Supreme
    Supreme orchestration agent for complex multi-domain operations.
    """)

    File.write!(Path.join(agents_dir, "fix-specialist.md"), """
    ---
    name: Fix Specialist
    version: 1.0.0
    domain: debugging
    capabilities: [analysis, repair, validation]
    ---
    # Fix Specialist
    Specialized agent for identifying and fixing issues.
    """)

    # Create commands
    commands_dir = Path.join(aiad_dir, "commands")
    File.mkdir_p!(commands_dir)

    File.write!(Path.join(commands_dir, "orchestrate.md"), """
    ---
    name: Orchestrate
    usage: orchestrate [options] <operation>
    domain: orchestration
    ---
    # Orchestrate Command
    Primary orchestration command for complex operations.
    """)

    # Create policies
    policies_dir = Path.join(aiad_dir, "policies")
    File.mkdir_p!(policies_dir)

    File.write!(Path.join(policies_dir, "security-policy.md"), """
    ---
    name: Security Policy
    enforcement: strict
    compliance: GDPR, SOC2
    ---
    # Security Policy
    Defines security requirements and enforcement mechanisms.
    """)
  end

  defp create_test_claude_structure(claude_dir) do
    # Create session context
    session_context_dir = Path.join(claude_dir, "session-context")
    File.mkdir_p!(session_context_dir)

    File.write!(Path.join(session_context_dir, "2026-02-23-test-session.md"), """
    # Session Context - 2026-02-23

    ## Objectives
    - Test resource loading system
    - Validate integration functionality

    ## Actions Taken
    - Created comprehensive test structure
    - Implemented resource registry

    ## Key Decisions
    - Use ETS for in-memory storage
    - Implement hot-reload capabilities
    """)

    # Create metadata
    File.write!(Path.join(claude_dir, "config.json"), """
    {
      "claude_config": {
        "version": "1.0.0",
        "features": ["resource_registry", "hot_reload"]
      }
    }
    """)
  end
end
