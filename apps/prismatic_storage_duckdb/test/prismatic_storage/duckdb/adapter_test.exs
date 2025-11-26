defmodule PrismaticStorage.DuckDB.AdapterTest do
  @moduledoc """
  Test suite for DuckDB adapter implementation.

  Tests all functionality implemented in ARCHER SUPREME startup error fix,
  including the new/0 function, initialization, and adapter behavior compliance.
  """

  use ExUnit.Case, async: true

  import Mox

  alias PrismaticStorage.DuckDB.Adapter

  # Setup mocks for testing
  defmock ConnectionPoolMock, for: PrismaticStorage.DuckDB.ConnectionPool
  defmock TelemetryMock, for: PrismaticStorage.DuckDB.Telemetry

  setup :verify_on_exit!

  describe "new/0 and new/1 - instance creation" do
    test "new/0 creates adapter with default options" do
      adapter = Adapter.new()

      assert %Adapter{} = adapter
      assert adapter.database_path == ":memory:"
      assert adapter.pool_size == 5
      assert adapter.timeout == 15_000
      assert adapter.config == []
    end

    test "new/1 creates adapter with custom options" do
      opts = [
        database_path: "./custom.duckdb",
        pool_size: 10,
        timeout: 30_000,
        custom_option: "test"
      ]

      adapter = Adapter.new(opts)

      assert adapter.database_path == "./custom.duckdb"
      assert adapter.pool_size == 10
      assert adapter.timeout == 30_000
      assert adapter.config == opts
    end

    test "new/1 with partial options uses defaults for missing values" do
      opts = [database_path: "./partial.duckdb"]
      adapter = Adapter.new(opts)

      assert adapter.database_path == "./partial.duckdb"
      assert adapter.pool_size == 5  # default
      assert adapter.timeout == 15_000  # default
    end
  end

  describe "init/1 - table initialization" do
    setup do
      adapter = Adapter.new()
      {:ok, adapter: adapter}
    end

    test "init/1 creates all required tables", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql -> {:ok, %{}} end
        ]}
      ] do
        assert {:ok, ^adapter} = Adapter.init(adapter)

        # Verify all table creation queries were called
        assert called PrismaticStorage.DuckDB.ConnectionPool.query(:_)
      end
    end

    test "init/1 handles table creation failure", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql -> {:error, :connection_failed} end
        ]}
      ] do
        assert {:error, {:init_failed, :connection_failed}} = Adapter.init(adapter)
      end
    end
  end

  describe "PrismaticStorage.Adapter behaviour implementation" do
    setup do
      adapter = Adapter.new()
      {:ok, adapter: adapter}
    end

    test "put/3 stores data successfully", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :put, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params -> {:ok, %{}} end
        ]}
      ] do
        data = %{name: "test-agent", capabilities: ["storage"], domain: "test"}

        assert {:ok, _result} = Adapter.put(adapter, "test-key", data)
      end
    end

    test "get/2 retrieves data successfully", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :get, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params ->
            {:ok, %{rows: [["{\\"name\\": \\"test-agent\\", \\"domain\\": \\"test\\"}"]]}}
          end
        ]}
      ] do
        assert {:ok, result} = Adapter.get(adapter, "test-key")
        assert result["name"] == "test-agent"
        assert result["domain"] == "test"
      end
    end

    test "get/2 handles not found", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :get, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params -> {:ok, %{rows: []}} end
        ]}
      ] do
        assert {:error, :not_found} = Adapter.get(adapter, "nonexistent-key")
      end
    end

    test "delete/2 removes data successfully", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :delete, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params -> {:ok, %{num_rows: 1}} end
        ]}
      ] do
        assert {:ok, "test-key"} = Adapter.delete(adapter, "test-key")
      end
    end

    test "list_keys/1 returns all keys", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql ->
            {:ok, %{rows: [
              ["agent:test-agent"],
              ["command:test-command"],
              ["workflow:workflow-123"]
            ]}}
          end
        ]}
      ] do
        assert {:ok, keys} = Adapter.list_keys(adapter)
        assert length(keys) == 3
        assert "agent:test-agent" in keys
        assert "command:test-command" in keys
        assert "workflow:workflow-123" in keys
      end
    end

    test "exists?/2 returns true for existing key", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :get, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params -> {:ok, %{rows: [["data"]]}} end
        ]}
      ] do
        assert Adapter.exists?(adapter, "existing-key") == true
      end
    end

    test "exists?/2 returns false for non-existing key", %{adapter: adapter} do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :get, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params -> {:ok, %{rows: []}} end
        ]}
      ] do
        assert Adapter.exists?(adapter, "nonexistent-key") == false
      end
    end
  end

  describe "entity type detection" do
    setup do
      adapter = Adapter.new()
      {:ok, adapter: adapter}
    end

    test "detects agent data correctly" do
      data = %{"agent-spec" => %{}, "name" => "test-agent", "capabilities" => []}

      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :put, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn sql, _params ->
            # Verify it's trying to insert into agents table
            assert sql =~ "INSERT OR REPLACE INTO agents"
            {:ok, %{}}
          end
        ]}
      ] do
        Adapter.put(adapter, "agent:test", data)
      end
    end

    test "detects command data correctly" do
      data = %{"command-spec" => %{}, "name" => "test-command", "agent_id" => "test-agent"}

      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :put, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn sql, _params ->
            # Verify it's trying to insert into commands table
            assert sql =~ "INSERT OR REPLACE INTO commands"
            {:ok, %{}}
          end
        ]}
      ] do
        Adapter.put(adapter, "command:test", data)
      end
    end

    test "falls back to generic storage for unknown data" do
      data = %{"unknown_type" => true, "data" => "test"}

      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :put, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn sql, _params ->
            # Should create generic storage table first, then insert
            if sql =~ "CREATE TABLE IF NOT EXISTS generic_storage" do
              {:ok, %{}}
            else
              assert sql =~ "INSERT OR REPLACE INTO generic_storage"
              {:ok, %{}}
            end
          end
        ]}
      ] do
        Adapter.put(adapter, "generic:test", data)
      end
    end
  end

  describe "error handling" do
    setup do
      adapter = Adapter.new()
      {:ok, adapter: adapter}
    end

    test "handles database connection errors gracefully" do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :get, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params -> {:error, :database_unavailable} end
        ]}
      ] do
        assert {:error, :database_unavailable} = Adapter.get(adapter, "test-key")
      end
    end

    test "handles JSON decode errors" do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_operation: fn :get, _metadata, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params ->
            # Return invalid JSON
            {:ok, %{rows: [["invalid json {"]]}}
          end
        ]}
      ] do
        assert_raise Jason.DecodeError, fn ->
          Adapter.get(adapter, "test-key")
        end
      end
    end
  end

  describe "analytics and search" do
    setup do
      adapter = Adapter.new()
      {:ok, adapter: adapter}
    end

    test "analytics/0 returns system statistics" do
      with_mocks [
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql ->
            {:ok, %{rows: [[150, 45, 12, 1200, 8]], columns: ["agents", "commands", "workflows", "docs", "sessions"]}}
          end
        ]}
      ] do
        assert {:ok, stats} = Adapter.analytics()
        assert stats.agents == 150
        assert stats.commands == 45
        assert stats.workflows == 12
        assert stats.documentation == 1200
        assert stats.sessions == 8
        assert stats.total == 1415
      end
    end

    test "search/1 performs full-text search" do
      with_mocks [
        {PrismaticStorage.DuckDB.Telemetry, [], [
          instrument_search: fn _query, fun -> fun.() end
        ]},
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql, _params ->
            {:ok, %{rows: [
              ["agent", "storage-specialist", "{\\"name\\": \\"storage-specialist\\"}"],
              ["command", "storage-migrate", "{\\"name\\": \\"storage-migrate\\"}"]
            ]}}
          end
        ]}
      ] do
        assert {:ok, results} = Adapter.search("storage")
        assert length(results) == 2

        agent_result = Enum.find(results, &(&1.type == "agent"))
        assert agent_result.name == "storage-specialist"

        command_result = Enum.find(results, &(&1.type == "command"))
        assert command_result.name == "storage-migrate"
      end
    end

    test "agent_domain_distribution/0 returns domain statistics" do
      with_mocks [
        {PrismaticStorage.DuckDB.ConnectionPool, [], [
          query: fn _sql ->
            {:ok, %{rows: [
              ["storage", 25],
              ["osint", 18],
              ["llm", 12]
            ]}}
          end
        ]}
      ] do
        assert {:ok, distribution} = Adapter.agent_domain_distribution()
        assert length(distribution) == 3

        storage_domain = Enum.find(distribution, &(&1.domain == "storage"))
        assert storage_domain.count == 25
      end
    end
  end

  describe "configuration compliance" do
    test "adapter is correctly configured in config.exs" do
      config = Application.get_env(:prismatic_storage, :adapters)

      refute is_nil(config)

      knowledge_adapter = Keyword.get(config, :knowledge)

      assert knowledge_adapter == {PrismaticStorage.DuckDB.Adapter, []}
    end
  end
end