defmodule PrismaticClaude.ResourceRegistryTest do
  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry

  setup do
    # Stop any existing registry if running
    case Process.whereis(ResourceRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    # Start fresh registry
    start_supervised!(ResourceRegistry)

    on_exit(fn ->
      case Process.whereis(ResourceRegistry) do
        nil -> :ok
        pid -> GenServer.stop(pid)
      end
    end)

    :ok
  end

  describe "GenServer lifecycle" do
    test "starts successfully and creates ETS tables" do
      assert Process.alive?(Process.whereis(ResourceRegistry))

      # Check that all ETS tables exist
      assert :ets.whereis(:prismatic_claude_agents) != :undefined
      assert :ets.whereis(:prismatic_claude_commands) != :undefined
      assert :ets.whereis(:prismatic_claude_policies) != :undefined
      assert :ets.whereis(:prismatic_claude_workflows) != :undefined
      assert :ets.whereis(:prismatic_claude_sessions) != :undefined
      assert :ets.whereis(:prismatic_claude_metadata) != :undefined
    end

    test "health check returns :ok when all tables exist" do
      assert ResourceRegistry.health() == :ok
    end

    test "stops gracefully" do
      pid = Process.whereis(ResourceRegistry)
      assert Process.alive?(pid)

      GenServer.stop(pid)

      refute Process.alive?(pid)
    end
  end

  describe "lookup/2" do
    test "returns {:error, :not_found} for non-existent resource" do
      assert ResourceRegistry.lookup(:agent, "non-existent") == {:error, :not_found}
      assert ResourceRegistry.lookup(:command, "non-existent") == {:error, :not_found}
      assert ResourceRegistry.lookup(:policy, "non-existent") == {:error, :not_found}
    end

    test "returns {:ok, entry} for existing resource" do
      # Insert test data directly into ETS for testing
      test_entry = %{
        id: "test-agent",
        type: :agent,
        name: "Test Agent",
        path: "/test/path.md",
        source: :aiad,
        content: "test content",
        metadata: %{file_size: 12},
        parsed_metadata: %{domain: "test"},
        hash: "abcdef123456",
        loaded_at: DateTime.utc_now(),
        file_modified_at: DateTime.utc_now()
      }

      :ets.insert(:prismatic_claude_agents, {"test-agent", test_entry})

      assert {:ok, retrieved_entry} = ResourceRegistry.lookup(:agent, "test-agent")
      assert retrieved_entry.id == "test-agent"
      assert retrieved_entry.type == :agent
      assert retrieved_entry.name == "Test Agent"
    end

    test "handles invalid resource types gracefully" do
      assert ResourceRegistry.lookup(:invalid_type, "test") == {:error, :not_found}
    end
  end

  describe "list/2" do
    test "returns empty list for empty tables" do
      assert ResourceRegistry.list(:agent) == []
      assert ResourceRegistry.list(:command) == []
      assert ResourceRegistry.list(:policy) == []
    end

    test "returns all entries for populated table" do
      # Insert test data
      test_entries = [
        create_test_entry("agent-1", :agent, "Agent 1"),
        create_test_entry("agent-2", :agent, "Agent 2"),
        create_test_entry("agent-3", :agent, "Agent 3")
      ]

      for entry <- test_entries do
        :ets.insert(:prismatic_claude_agents, {entry.id, entry})
      end

      result = ResourceRegistry.list(:agent)
      assert length(result) == 3
      assert Enum.all?(result, &(&1.type == :agent))
    end

    test "respects limit option" do
      # Insert test data
      test_entries = [
        create_test_entry("agent-1", :agent, "Agent 1"),
        create_test_entry("agent-2", :agent, "Agent 2"),
        create_test_entry("agent-3", :agent, "Agent 3")
      ]

      for entry <- test_entries do
        :ets.insert(:prismatic_claude_agents, {entry.id, entry})
      end

      result = ResourceRegistry.list(:agent, limit: 2)
      assert length(result) == 2
    end

    test "applies filter function when provided" do
      # Insert test data
      test_entries = [
        create_test_entry("test-agent", :agent, "Test Agent", %{domain: "test"}),
        create_test_entry("prod-agent", :agent, "Prod Agent", %{domain: "production"})
      ]

      for entry <- test_entries do
        :ets.insert(:prismatic_claude_agents, {entry.id, entry})
      end

      filter_fn = fn entry ->
        get_in(entry.parsed_metadata, ["domain"]) == "test"
      end

      result = ResourceRegistry.list(:agent, filter: filter_fn)
      assert length(result) == 1
      assert hd(result).id == "test-agent"
    end

    test "handles invalid resource types gracefully" do
      assert ResourceRegistry.list(:invalid_type) == []
    end
  end

  describe "search/2" do
    test "returns empty list when no matches found" do
      result = ResourceRegistry.search("nonexistent")
      assert result == []
    end

    test "searches across name, content, and metadata" do
      # Insert test data
      test_entries = [
        create_test_entry("agent-1", :agent, "Orchestration Agent", "This agent handles orchestration tasks"),
        create_test_entry("agent-2", :agent, "Database Agent", "This agent manages database connections"),
        create_test_entry("command-1", :command, "Orchestrate Command", "Command for orchestration")
      ]

      for entry <- test_entries do
        table =
          case entry.type do
            :agent -> :prismatic_claude_agents
            :command -> :prismatic_claude_commands
          end

        :ets.insert(table, {entry.id, entry})
      end

      # Search for "orchestration" should find 2 entries
      result = ResourceRegistry.search("orchestration")
      assert length(result) == 2

      # Search for "database" should find 1 entry
      result = ResourceRegistry.search("database")
      assert length(result) == 1
      assert hd(result).id == "agent-2"
    end

    test "respects type filter" do
      # Insert test data
      test_entries = [
        create_test_entry("agent-1", :agent, "Test Agent", "test content"),
        create_test_entry("command-1", :command, "Test Command", "test content")
      ]

      :ets.insert(:prismatic_claude_agents, {"agent-1", hd(test_entries)})
      :ets.insert(:prismatic_claude_commands, {"command-1", List.last(test_entries)})

      # Search only agents
      result = ResourceRegistry.search("test", types: [:agent])
      assert length(result) == 1
      assert hd(result).type == :agent

      # Search only commands
      result = ResourceRegistry.search("test", types: [:command])
      assert length(result) == 1
      assert hd(result).type == :command
    end

    test "respects metadata filter" do
      # Insert test data with different domains
      test_entries = [
        create_test_entry("agent-1", :agent, "Agent 1", "content", %{domain: "osint"}),
        create_test_entry("agent-2", :agent, "Agent 2", "content", %{domain: "security"})
      ]

      for entry <- test_entries do
        :ets.insert(:prismatic_claude_agents, {entry.id, entry})
      end

      # Search with metadata filter
      result = ResourceRegistry.search("Agent", metadata: %{"domain" => "osint"})
      assert length(result) == 1
      assert hd(result).id == "agent-1"
    end

    test "respects limit option" do
      # Insert multiple test entries
      test_entries =
        for i <- 1..5 do
          create_test_entry("agent-#{i}", :agent, "Agent #{i}", "test content")
        end

      for entry <- test_entries do
        :ets.insert(:prismatic_claude_agents, {entry.id, entry})
      end

      result = ResourceRegistry.search("test", limit: 3)
      assert length(result) == 3
    end

    test "is case insensitive" do
      test_entry = create_test_entry("agent-1", :agent, "Test Agent", "content")
      :ets.insert(:prismatic_claude_agents, {"agent-1", test_entry})

      # Should find with different cases
      assert length(ResourceRegistry.search("TEST")) == 1
      assert length(ResourceRegistry.search("test")) == 1
      assert length(ResourceRegistry.search("Test")) == 1
    end
  end

  describe "stats/0" do
    test "returns correct statistics" do
      # Insert test data
      :ets.insert(:prismatic_claude_agents, {"agent-1", create_test_entry("agent-1", :agent, "Agent 1")})
      :ets.insert(:prismatic_claude_commands, {"command-1", create_test_entry("command-1", :command, "Command 1")})

      stats = ResourceRegistry.stats()

      assert is_map(stats)
      assert stats.agents_count == 1
      assert stats.commands_count == 1
      assert stats.policies_count == 0
      assert stats.workflows_count == 0
      assert stats.sessions_count == 0
      assert stats.metadata_count == 0
      assert stats.total_resources == 2
      assert stats.status == :healthy
      assert is_integer(stats.scan_count)
    end

    test "includes last_scan timestamp after initial scan" do
      # Wait for initial scan to complete
      :timer.sleep(100)

      stats = ResourceRegistry.stats()

      # After initial scan, last_scan should be set
      if stats.scan_count > 0 do
        assert %DateTime{} = stats.last_scan
      end
    end
  end

  describe "rescan/0 and rescan_sync/0" do
    test "rescan/0 triggers asynchronous rescan" do
      initial_stats = ResourceRegistry.stats()
      initial_scan_count = initial_stats.scan_count

      :ok = ResourceRegistry.rescan()

      # Wait for scan to complete
      :timer.sleep(200)

      new_stats = ResourceRegistry.stats()
      assert new_stats.scan_count >= initial_scan_count
    end

    test "rescan_sync/0 returns scan results" do
      {:ok, result} = ResourceRegistry.rescan_sync()

      assert is_map(result)
      assert Map.has_key?(result, :loaded)
      assert Map.has_key?(result, :errors)
      assert Map.has_key?(result, :duration_ms)
      assert is_integer(result.loaded)
      assert is_integer(result.errors)
      assert is_integer(result.duration_ms)
    end
  end

  describe "telemetry integration" do
    test "emits scan_complete telemetry events" do
      # Set up telemetry test handler
      test_pid = self()

      :telemetry.attach(
        "test-resource-registry-handler",
        [:prismatic_claude, :resource_registry, :scan_complete],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      # Trigger a scan
      {:ok, _result} = ResourceRegistry.rescan_sync()

      # Should receive telemetry event
      assert_receive {:telemetry_event, [:prismatic_claude, :resource_registry, :scan_complete], measurements,
                      metadata},
                     5000

      assert Map.has_key?(measurements, :duration_ms)
      assert Map.has_key?(measurements, :total_loaded)
      assert Map.has_key?(measurements, :total_errors)

      assert Map.has_key?(metadata, :agents_count)
      assert Map.has_key?(metadata, :commands_count)

      # Clean up
      :telemetry.detach("test-resource-registry-handler")
    end
  end

  # Helper functions

  defp create_test_entry(id, type, name, content \\ "test content", parsed_metadata \\ %{}) do
    %{
      id: id,
      type: type,
      name: name,
      path: "/test/#{id}.md",
      source: :aiad,
      content: content,
      metadata: %{
        file_size: byte_size(content),
        line_count: 1,
        extension: ".md"
      },
      parsed_metadata: parsed_metadata,
      hash: :crypto.hash(:sha256, content) |> Base.encode16(case: :lower),
      loaded_at: DateTime.utc_now(),
      file_modified_at: DateTime.utc_now()
    }
  end
end
