defmodule Mix.Tasks.ResourceRegistryTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.ResourceRegistry, as: ResourceRegistryTask
  alias PrismaticClaude.ResourceRegistry

  @temp_dir Path.join(System.tmp_dir!(), "mix_resource_registry_test")

  setup do
    # Clean up any existing temp directory
    if File.exists?(@temp_dir) do
      File.rm_rf!(@temp_dir)
    end

    File.mkdir_p!(@temp_dir)

    # Ensure ResourceRegistry is stopped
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

    # Change to temp directory for tests
    original_cwd = File.cwd!()
    File.cd!(@temp_dir)

    on_exit(fn ->
      File.cd!(original_cwd)
    end)

    # Create minimal test structure
    create_test_resources()

    # Start ResourceRegistry
    start_supervised!(ResourceRegistry)
    # Allow scan to complete
    :timer.sleep(200)

    :ok
  end

  describe "Mix.Tasks.ResourceRegistry.run/1" do
    test "shows help with no arguments" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run([])
        end)

      assert output =~ "ResourceRegistry - Dynamic .claude/.aiad resource loading system"
      assert output =~ "Usage:"
      assert output =~ "stats"
      assert output =~ "scan"
      assert output =~ "list"
      assert output =~ "search"
      assert output =~ "get"
      assert output =~ "health"
    end

    test "shows help with invalid command" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["invalid", "command"])
        end)

      assert output =~ "ResourceRegistry - Dynamic .claude/.aiad resource loading system"
    end

    test "stats command shows basic statistics" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["stats"])
        end)

      assert output =~ "📊 ResourceRegistry Statistics"
      assert output =~ "Status:"
      assert output =~ "Resource Counts:"
      assert output =~ "Agents:"
      assert output =~ "Commands:"
      assert output =~ "Total:"
      assert output =~ "Scan Information:"
    end

    test "stats command with --verbose shows detailed information" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["stats", "--verbose"])
        end)

      assert output =~ "📊 ResourceRegistry Statistics"
      assert output =~ "Health Check Details:"
      assert output =~ "ETS Tables:"
    end

    test "stats command with --json outputs JSON format" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["stats", "--json"])
        end)

      # Should be valid JSON
      assert {:ok, parsed} = Jason.decode(String.trim(output))
      assert Map.has_key?(parsed, "agents_count")
      assert Map.has_key?(parsed, "commands_count")
      assert Map.has_key?(parsed, "total_resources")
      assert Map.has_key?(parsed, "status")
    end

    test "health command shows health status" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["health"])
        end)

      assert output =~ "🏥 ResourceRegistry Health Check"
      assert output =~ "Overall Status:"
      assert output =~ "ETS Tables:"
      assert output =~ "Registry Status:"
      assert output =~ "Total Resources:"
    end

    test "health command with --json outputs JSON format" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["health", "--json"])
        end)

      # Should be valid JSON
      assert {:ok, parsed} = Jason.decode(String.trim(output))
      assert Map.has_key?(parsed, "status")
      assert Map.has_key?(parsed, "total_resources")
    end

    test "scan command triggers resource scan" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["scan"])
        end)

      assert output =~ "✅ Scan completed successfully!"
      assert output =~ "Resources loaded:"
      assert output =~ "Errors:"
      assert output =~ "Scan duration:"
      assert output =~ "Total duration:"
    end

    test "scan command with --verbose shows detailed output" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["scan", "--verbose"])
        end)

      assert output =~ "🔄 Triggering resource scan..."
      assert output =~ "✅ Scan completed successfully!"
    end

    test "scan command with --json outputs JSON format" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["scan", "--json"])
        end)

      # Should be valid JSON
      assert {:ok, parsed} = Jason.decode(String.trim(output))
      assert Map.has_key?(parsed, "loaded")
      assert Map.has_key?(parsed, "errors")
      assert Map.has_key?(parsed, "duration_ms")
      assert Map.has_key?(parsed, "total_duration_ms")
    end

    test "list command with valid type shows resources" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent"])
        end)

      assert output =~ "📋 Agent Resources"
      # Should show test agent we created
      assert output =~ "Test Agent"
    end

    test "list command with --verbose shows detailed information" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent", "--verbose"])
        end)

      assert output =~ "📋 Agent Resources"
      assert output =~ "Source:"
      assert output =~ "Path:"
      assert output =~ "Modified:"
    end

    test "list command with --limit respects limit" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent", "--limit", "1"])
        end)

      assert output =~ "(Limited to 1 results)"
    end

    test "list command with --json outputs JSON format" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent", "--json"])
        end)

      # Should be valid JSON array
      assert {:ok, parsed} = Jason.decode(String.trim(output))
      assert is_list(parsed)
    end

    test "list command with invalid type shows error" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "invalid"])
        end)

      assert output =~ "❌ Invalid resource type"
      assert output =~ "Valid types:"
    end

    test "search command finds matching resources" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["search", "test"])
        end)

      assert output =~ "🔍 Search Results for \"test\""
      assert output =~ "Test Agent"
    end

    test "search command with --verbose shows detailed results" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["search", "test", "--verbose"])
        end)

      assert output =~ "🔍 Search Results for \"test\""
      assert output =~ "Source:"
      assert output =~ "Path:"
    end

    test "search command with --json outputs JSON format" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["search", "test", "--json"])
        end)

      # Should be valid JSON array
      assert {:ok, parsed} = Jason.decode(String.trim(output))
      assert is_list(parsed)
    end

    test "search command with no results" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["search", "nonexistent"])
        end)

      assert output =~ "No resources found matching \"nonexistent\""
    end

    test "get command retrieves specific resource" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["get", "agent", "test-agent"])
        end)

      assert output =~ "📄 Agent: Test Agent"
      assert output =~ "ID: test-agent"
      assert output =~ "Type: agent"
      assert output =~ "Source: aiad"
    end

    test "get command with --verbose shows content preview" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["get", "agent", "test-agent", "--verbose"])
        end)

      assert output =~ "📄 Agent: Test Agent"
      assert output =~ "Content Preview:"
    end

    test "get command with --json outputs JSON format" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["get", "agent", "test-agent", "--json"])
        end)

      # Should be valid JSON
      assert {:ok, parsed} = Jason.decode(String.trim(output))
      assert parsed["id"] == "test-agent"
      assert parsed["type"] == "agent"
    end

    test "get command with invalid type shows error" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["get", "invalid", "test"])
        end)

      assert output =~ "❌ Invalid resource type"
    end

    test "get command with non-existent resource shows error and suggestions" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["get", "agent", "nonexistent"])
        end)

      assert output =~ "❌ Agent 'nonexistent' not found"
      # Should show similar resources if any exist
    end

    # Test --limit parsing variations
    test "parses --limit=N format correctly" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent", "--limit=1"])
        end)

      assert output =~ "(Limited to 1 results)"
    end

    test "parses --limit N format correctly" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent", "--limit", "1"])
        end)

      assert output =~ "(Limited to 1 results)"
    end

    test "handles invalid --limit values gracefully" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent", "--limit", "invalid"])
        end)

      # Should not crash, should ignore invalid limit
      assert output =~ "📋 Agent Resources"
    end

    # Test resource type aliases
    test "handles resource type aliases correctly" do
      test_cases = [
        {"agents", :agent},
        {"commands", :command},
        {"cmd", :command},
        {"policies", :policy},
        {"workflows", :workflow},
        {"sessions", :session},
        {"metadata", :metadata},
        {"meta", :metadata}
      ]

      for {alias_type, expected_type} <- test_cases do
        output =
          capture_io(fn ->
            ResourceRegistryTask.run(["list", alias_type])
          end)

        expected_title = String.capitalize(to_string(expected_type))
        assert output =~ "📋 #{expected_title} Resources"
      end
    end

    # Test edge cases
    test "handles empty resource registry gracefully" do
      # Stop and restart with empty directory
      GenServer.stop(Process.whereis(ResourceRegistry))
      File.rm_rf!(@temp_dir)
      File.mkdir_p!(@temp_dir)

      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent"])
        end)

      assert output =~ "No agent resources found"
    end

    test "colorizes status output correctly" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["stats"])
        end)

      # Should have ANSI color codes
      assert String.contains?(output, "\e[")
    end

    test "formats datetime correctly" do
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["stats", "--verbose"])
        end)

      # Should show formatted datetime for last scan
      assert output =~ ~r/\d{4}-\d{2}-\d{2}/
    end

    # Test error scenarios
    test "handles ResourceRegistry not started gracefully" do
      # Stop ResourceRegistry
      GenServer.stop(Process.whereis(ResourceRegistry))

      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["stats"])
        end)

      # Should handle gracefully (may show error or empty stats)
      assert is_binary(output)
    end

    test "handles filesystem errors gracefully during scan" do
      # Create file with no read permissions
      File.write!(Path.join(@temp_dir, "no-access"), "content")
      File.chmod!(Path.join(@temp_dir, "no-access"), 0o000)

      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["scan"])
        end)

      # Should complete without crashing
      assert output =~ "Scan completed"

      # Clean up
      File.chmod!(Path.join(@temp_dir, "no-access"), 0o644)
    end

    test "handles large resource sets efficiently" do
      # Create many test resources
      agents_dir = Path.join([@temp_dir, ".aiad", "agents"])
      File.mkdir_p!(agents_dir)

      for i <- 1..20 do
        File.write!(Path.join(agents_dir, "agent-#{i}.md"), """
        ---
        name: Agent #{i}
        ---
        # Agent #{i}
        Test agent #{i}.
        """)
      end

      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["scan"])
        end)

      assert output =~ "Scan completed"

      # Test search with many results
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["search", "Agent"])
        end)

      assert output =~ "Search Results"
      assert output =~ "Total:"
    end
  end

  describe "helper functions" do
    # Test helper functions directly
    test "parse_resource_type handles all valid types" do
      # We can't test private functions directly, but we test their behavior through public interface
      valid_types = [
        "agent",
        "agents",
        "command",
        "commands",
        "cmd",
        "policy",
        "policies",
        "workflow",
        "workflows",
        "session",
        "sessions",
        "metadata",
        "meta"
      ]

      for type <- valid_types do
        output =
          capture_io(fn ->
            ResourceRegistryTask.run(["list", type])
          end)

        refute output =~ "Invalid resource type"
      end
    end

    test "parse_limit handles edge cases" do
      # Test through the public interface
      output =
        capture_io(fn ->
          ResourceRegistryTask.run(["list", "agent", "--limit", "0"])
        end)

      # Should handle zero limit gracefully
      assert is_binary(output)
    end
  end

  # Helper functions for tests

  defp create_test_resources do
    # Create .aiad structure
    aiad_dir = Path.join(@temp_dir, ".aiad")
    agents_dir = Path.join(aiad_dir, "agents")
    File.mkdir_p!(agents_dir)

    # Create test agent
    agent_content = """
    ---
    name: Test Agent
    version: 1.0.0
    domain: testing
    capabilities: [testing, validation]
    ---
    # Test Agent
    This is a test agent for Mix task testing.
    """

    File.write!(Path.join(agents_dir, "test-agent.md"), agent_content)

    # Create commands
    commands_dir = Path.join(aiad_dir, "commands")
    File.mkdir_p!(commands_dir)

    command_content = """
    ---
    name: Test Command
    usage: test [options]
    ---
    # Test Command
    Test command for validation.
    """

    File.write!(Path.join(commands_dir, "test-command.md"), command_content)

    # Create metadata
    File.write!(Path.join(aiad_dir, "config.json"), """
    {
      "version": "1.0.0",
      "test_config": true
    }
    """)
  end
end
