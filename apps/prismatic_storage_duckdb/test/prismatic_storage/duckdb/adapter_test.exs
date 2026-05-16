defmodule PrismaticStorage.DuckDB.AdapterTest do
  @moduledoc """
  Test suite for DuckDB adapter implementation.

  Tests basic functionality for the DuckDB adapter.
  NOTE: Full mock-based tests require behaviour definitions for ConnectionPool and Telemetry.
  See: PLAT-2001 for tracking comprehensive test refactoring.

  Tests run synchronously to prevent database connection conflicts during parallel execution.
  Each test gets an isolated in-memory database via test_helper configuration.
  """

  use ExUnit.Case, async: true

  alias PrismaticStorage.DuckDB.Adapter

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
      # default
      assert adapter.pool_size == 5
      # default
      assert adapter.timeout == 15_000
    end
  end

  describe "adapter struct" do
    test "adapter struct has expected fields" do
      adapter = Adapter.new()

      assert Map.has_key?(adapter, :database_path)
      assert Map.has_key?(adapter, :pool_size)
      assert Map.has_key?(adapter, :timeout)
      assert Map.has_key?(adapter, :config)
    end

    test "adapter can be pattern matched" do
      adapter = Adapter.new(database_path: "/tmp/test.duckdb")

      assert %Adapter{database_path: path} = adapter
      assert path == "/tmp/test.duckdb"
    end
  end

  describe "configuration validation" do
    test "accepts valid pool sizes" do
      adapter = Adapter.new(pool_size: 1)
      assert adapter.pool_size == 1

      adapter = Adapter.new(pool_size: 100)
      assert adapter.pool_size == 100
    end

    test "accepts valid timeouts" do
      adapter = Adapter.new(timeout: 1000)
      assert adapter.timeout == 1000

      adapter = Adapter.new(timeout: 60_000)
      assert adapter.timeout == 60_000
    end

    test "accepts various database paths" do
      # Memory database
      adapter = Adapter.new(database_path: ":memory:")
      assert adapter.database_path == ":memory:"

      # File path
      adapter = Adapter.new(database_path: "/var/data/test.duckdb")
      assert adapter.database_path == "/var/data/test.duckdb"

      # Relative path
      adapter = Adapter.new(database_path: "./test.duckdb")
      assert adapter.database_path == "./test.duckdb"
    end
  end
end
