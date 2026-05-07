defmodule LLM.MCPRegistryTest do
  use ExUnit.Case, async: false
  # doctest LLM.MCPRegistry

  alias LLM.MCPRegistry

  # Use a test config file for isolated testing
  @test_config_path "/tmp/mcp-servers-test.json"

  setup do
    # Create test config file
    config = %{
      "mcpServers" => %{
        "test-server-1" => %{
          "description" => "Test Server 1",
          "type" => "http",
          "enabled" => true,
          "priority" => 1,
          "baseUrl" => "http://localhost:4001",
          "capabilities" => ["test"]
        },
        "test-server-2" => %{
          "description" => "Test Server 2",
          "type" => "stdio",
          "enabled" => true,
          "priority" => 2,
          "baseUrl" => "http://localhost:4002",
          "capabilities" => ["test"]
        },
        "test-server-3" => %{
          "description" => "Test Server 3 (disabled)",
          "type" => "http",
          "enabled" => false,
          "priority" => 3,
          "baseUrl" => "http://localhost:4003"
        }
      }
    }

    File.write!(@test_config_path, Jason.encode!(config))

    # Start registry with test config
    start_supervised!({MCPRegistry, [config_path: @test_config_path]})

    on_exit(fn ->
      File.rm(@test_config_path)
    end)

    :ok
  end

  describe "startup and initialization" do
    test "loads servers from config file" do
      servers = MCPRegistry.list_servers()
      assert length(servers) == 3
      assert "test-server-1" in servers
      assert "test-server-2" in servers
      assert "test-server-3" in servers
    end

    test "provides stats on startup" do
      stats = MCPRegistry.stats()

      assert stats.total_servers == 3
      assert stats.enabled_servers == 2
      assert stats.disabled_servers == 1
      assert stats.http_servers == 2
      assert stats.stdio_servers == 1
      assert is_struct(stats.loaded_at, DateTime)
    end
  end

  describe "lookup/1" do
    test "finds enabled server by name" do
      assert {:ok, config} = MCPRegistry.lookup("test-server-1")
      assert config["description"] == "Test Server 1"
      assert config["type"] == "http"
      assert config["enabled"] == true
      assert config["baseUrl"] == "http://localhost:4001"
    end

    test "finds disabled server by name" do
      assert {:ok, config} = MCPRegistry.lookup("test-server-3")
      assert config["enabled"] == false
    end

    test "returns error for nonexistent server" do
      assert :error = MCPRegistry.lookup("nonexistent-server")
    end

    test "returns full configuration map" do
      assert {:ok, config} = MCPRegistry.lookup("test-server-1")
      assert is_map(config)
      assert Map.has_key?(config, "description")
      assert Map.has_key?(config, "type")
      assert Map.has_key?(config, "enabled")
      assert Map.has_key?(config, "baseUrl")
      assert Map.has_key?(config, "capabilities")
    end
  end

  describe "list_servers/0" do
    test "returns all server names" do
      servers = MCPRegistry.list_servers()
      assert is_list(servers)
      assert length(servers) == 3
    end

    test "includes both enabled and disabled servers" do
      servers = MCPRegistry.list_servers()
      assert "test-server-1" in servers
      assert "test-server-3" in servers
    end
  end

  describe "list_enabled_servers/0" do
    test "returns only enabled servers" do
      enabled = MCPRegistry.list_enabled_servers()
      assert length(enabled) == 2
      assert "test-server-1" in enabled
      assert "test-server-2" in enabled
      refute "test-server-3" in enabled
    end

    @tag :skip
    test "returns empty list when no servers enabled" do
      # Create config with all disabled
      all_disabled = %{
        "mcpServers" => %{
          "disabled-1" => %{"enabled" => false, "type" => "http"}
        }
      }

      config_path = "/tmp/mcp-disabled-test.json"
      File.write!(config_path, Jason.encode!(all_disabled))

      # Start new registry process for this test
      {:ok, pid} =
        start_supervised({MCPRegistry, [config_path: config_path, name: :test_registry_disabled]})

      enabled = GenServer.call(:test_registry_disabled, :list_enabled_servers, 5_000)
      assert enabled == []

      # Cleanup
      stop_supervised(pid)
      File.rm(config_path)
    end
  end

  describe "list_by_priority/0" do
    test "returns servers sorted by priority" do
      sorted = MCPRegistry.list_by_priority()
      assert length(sorted) == 3

      [{name1, config1}, {name2, config2}, {name3, config3}] = sorted

      assert name1 == "test-server-1"
      assert config1["priority"] == 1

      assert name2 == "test-server-2"
      assert config2["priority"] == 2

      assert name3 == "test-server-3"
      assert config3["priority"] == 3
    end

    @tag :skip
    test "handles servers without priority field" do
      config = %{
        "mcpServers" => %{
          "no-priority" => %{
            "enabled" => true,
            "type" => "http",
            "baseUrl" => "http://localhost:5000"
          },
          "with-priority" => %{
            "enabled" => true,
            "type" => "http",
            "priority" => 1,
            "baseUrl" => "http://localhost:5001"
          }
        }
      }

      config_path = "/tmp/mcp-priority-test.json"
      File.write!(config_path, Jason.encode!(config))

      {:ok, pid} =
        start_supervised({MCPRegistry, [config_path: config_path, name: :test_registry_priority]})

      sorted = GenServer.call(:test_registry_priority, :list_by_priority, 5_000)

      # Server with priority should come first
      [{first_name, _}, {second_name, _}] = sorted
      assert first_name == "with-priority"
      assert second_name == "no-priority"

      # Cleanup
      stop_supervised(pid)
      File.rm(config_path)
    end
  end

  describe "stats/0" do
    test "returns accurate server counts" do
      stats = MCPRegistry.stats()

      assert stats.total_servers == 3
      assert stats.enabled_servers == 2
      assert stats.disabled_servers == 1
    end

    test "counts server types correctly" do
      stats = MCPRegistry.stats()

      assert stats.http_servers == 2
      assert stats.stdio_servers == 1
    end

    test "includes loaded timestamp" do
      stats = MCPRegistry.stats()
      assert is_struct(stats.loaded_at, DateTime)
    end
  end

  describe "reload/0" do
    test "reloads configuration from file" do
      # Initial state
      assert {:ok, _} = MCPRegistry.lookup("test-server-1")

      # Update config file
      updated_config = %{
        "mcpServers" => %{
          "new-server" => %{
            "description" => "New Server",
            "type" => "http",
            "enabled" => true,
            "baseUrl" => "http://localhost:5000"
          }
        }
      }

      File.write!(@test_config_path, Jason.encode!(updated_config))

      # Reload
      assert :ok = MCPRegistry.reload()

      # Verify new config loaded
      assert {:ok, config} = MCPRegistry.lookup("new-server")
      assert config["description"] == "New Server"

      # Old servers should be gone
      assert :error = MCPRegistry.lookup("test-server-1")
    end

    test "updates stats after reload" do
      initial_stats = MCPRegistry.stats()
      initial_time = initial_stats.loaded_at

      # Wait a moment to ensure timestamp changes
      :timer.sleep(100)

      # Update config
      updated_config = %{
        "mcpServers" => %{
          "server-1" => %{"enabled" => true, "type" => "http", "baseUrl" => "http://localhost"}
        }
      }

      File.write!(@test_config_path, Jason.encode!(updated_config))

      # Reload
      MCPRegistry.reload()

      # Check stats updated
      new_stats = MCPRegistry.stats()
      assert new_stats.total_servers == 1
      assert DateTime.compare(new_stats.loaded_at, initial_time) == :gt
    end
  end

  describe "error handling" do
    @tag :skip
    test "handles missing config file gracefully" do
      config_path = "/tmp/nonexistent-mcp-config.json"

      {:ok, pid} =
        start_supervised({MCPRegistry, [config_path: config_path, name: :test_registry_missing]})

      # Registry should start with empty server list
      servers = GenServer.call(:test_registry_missing, :list_servers, 5_000)
      assert servers == []

      stats = GenServer.call(:test_registry_missing, :stats, 5_000)
      assert stats.total_servers == 0

      # Cleanup
      stop_supervised(pid)
    end

    @tag :skip
    test "handles malformed JSON gracefully" do
      config_path = "/tmp/mcp-malformed-test.json"
      File.write!(config_path, "{malformed json")

      {:ok, pid} =
        start_supervised({MCPRegistry, [config_path: config_path, name: :test_registry_malformed]})

      # Should start with empty server list
      servers = GenServer.call(:test_registry_malformed, :list_servers, 5_000)
      assert servers == []

      # Cleanup
      stop_supervised(pid)
      File.rm(config_path)
    end

    @tag :skip
    test "handles missing mcpServers key" do
      config_path = "/tmp/mcp-missing-key-test.json"
      File.write!(config_path, Jason.encode!(%{"other_key" => "value"}))

      {:ok, pid} =
        start_supervised(
          {MCPRegistry, [config_path: config_path, name: :test_registry_missing_key]}
        )

      # Should start with empty server list
      servers = GenServer.call(:test_registry_missing_key, :list_servers, 5_000)
      assert servers == []

      # Cleanup
      stop_supervised(pid)
      File.rm(config_path)
    end
  end

  describe "configuration validation" do
    @tag :skip
    test "accepts valid HTTP server config" do
      config = %{
        "mcpServers" => %{
          "valid-http" => %{
            "type" => "http",
            "enabled" => true,
            "baseUrl" => "http://localhost:4000"
          }
        }
      }

      config_path = "/tmp/mcp-valid-http-test.json"
      File.write!(config_path, Jason.encode!(config))

      {:ok, pid} =
        start_supervised({MCPRegistry, [config_path: config_path, name: :test_registry_valid_http]})

      assert {:ok, server_config} = GenServer.call(:test_registry_valid_http, {:lookup, "valid-http"}, 5_000)
      assert server_config["type"] == "http"
      assert server_config["baseUrl"] == "http://localhost:4000"

      # Cleanup
      stop_supervised(pid)
      File.rm(config_path)
    end

    @tag :skip
    test "accepts valid stdio server config" do
      config = %{
        "mcpServers" => %{
          "valid-stdio" => %{
            "type" => "stdio",
            "enabled" => true,
            "command" => "npx",
            "args" => ["-y", "@test/server"]
          }
        }
      }

      config_path = "/tmp/mcp-valid-stdio-test.json"
      File.write!(config_path, Jason.encode!(config))

      {:ok, pid} =
        start_supervised(
          {MCPRegistry, [config_path: config_path, name: :test_registry_valid_stdio]}
        )

      assert {:ok, server_config} = GenServer.call(:test_registry_valid_stdio, {:lookup, "valid-stdio"}, 5_000)
      assert server_config["type"] == "stdio"
      assert server_config["command"] == "npx"

      # Cleanup
      stop_supervised(pid)
      File.rm(config_path)
    end
  end
end
