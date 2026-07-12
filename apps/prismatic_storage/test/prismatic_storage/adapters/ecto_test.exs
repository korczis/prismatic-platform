defmodule PrismaticStorage.Adapters.EctoTest do
  @moduledoc """
  Functional test suite for `PrismaticStorage.Adapters.Ecto`.

  This suite exercises the adapter against a real, locally running
  PostgreSQL/TimescaleDB instance (the same `prismatic-timescaledb` Docker
  container used by the rest of the platform, database `prismatic_test`) via
  a dedicated Ecto repo scoped to this test module. No mocking - every
  assertion below drives the adapter's actual SQL (raw upsert INSERT,
  Ecto.Query reads/deletes, `insert_all`, `Repo.stream`, `Repo.transaction`)
  against a real connection.

  Every test is tagged `:integration` since it requires a reachable Postgres
  server; run with `mix test --include integration` if integration tests are
  excluded by default, or plainly `mix test` for this specific file.
  """

  use ExUnit.Case, async: false

  alias PrismaticStorage.Adapters.Ecto, as: EctoAdapter

  @moduletag :integration

  @table "tach_ecto_adapter_coverage_test"

  defmodule Repo do
    use Ecto.Repo,
      otp_app: :prismatic_storage,
      adapter: Ecto.Adapters.Postgres
  end

  setup_all do
    repo_config = [
      username: "postgres",
      password: "postgres",
      hostname: System.get_env("POSTGRES_HOST") || "localhost",
      database: "prismatic_test",
      pool_size: 5
    ]

    {:ok, _pid} = Repo.start_link(repo_config)

    Ecto.Adapters.SQL.query!(Repo, """
    CREATE TABLE IF NOT EXISTS #{@table} (
      key VARCHAR(500) PRIMARY KEY,
      value TEXT NOT NULL,
      inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMP NOT NULL DEFAULT NOW()
    )
    """)

    on_exit(fn ->
      # The repo/connection may already have been torn down by the time
      # ExUnit runs this callback; guard defensively so cleanup never masks
      # the actual test results.
      try do
        Ecto.Adapters.SQL.query(Repo, "DROP TABLE IF EXISTS #{@table}", [])
      rescue
        _ -> :ok
      catch
        :exit, _ -> :ok
      end
    end)

    :ok
  end

  setup do
    Ecto.Adapters.SQL.query!(Repo, "TRUNCATE TABLE #{@table}")
    adapter = EctoAdapter.new(repo: Repo, table_name: @table)
    {:ok, adapter: adapter}
  end

  describe "new/1" do
    test "builds a struct with merged config and zeroed metrics" do
      adapter = EctoAdapter.new(repo: Repo)

      assert %EctoAdapter{} = adapter
      assert adapter.repo == Repo
      assert adapter.config.table_name == "prismatic_storage"
      assert adapter.config.timeout == 15_000
      assert adapter.adapter_id =~ "ecto_"

      assert adapter.metrics == %{
               operations: 0,
               queries: 0,
               transactions: 0,
               errors: 0
             }
    end

    test "accepts custom table_name and timeout overrides" do
      adapter = EctoAdapter.new(repo: Repo, table_name: "custom_storage", timeout: 5_000)

      assert adapter.config.table_name == "custom_storage"
      assert adapter.config.timeout == 5_000
    end

    test "raises when :repo is missing" do
      assert_raise KeyError, fn -> EctoAdapter.new() end
    end
  end

  describe "put/4 and get/3" do
    test "round-trips a value through Postgres", %{adapter: adapter} do
      assert :ok = EctoAdapter.put(adapter, "test_key", %{data: "test_value"})
      assert {:ok, %{data: "test_value"}} = EctoAdapter.get(adapter, "test_key")
    end

    test "get/3 reports :not_found for a missing key", %{adapter: adapter} do
      assert {:error, :not_found} = EctoAdapter.get(adapter, "does-not-exist")
    end

    test "put/4 overwrites an existing key via ON CONFLICT upsert", %{adapter: adapter} do
      assert :ok = EctoAdapter.put(adapter, "key", %{version: 1})
      assert :ok = EctoAdapter.put(adapter, "key", %{version: 2})
      assert {:ok, %{version: 2}} = EctoAdapter.get(adapter, "key")
    end

    test "stores and retrieves nested structures", %{adapter: adapter} do
      data = %{
        user: %{
          name: "Alice",
          preferences: %{theme: "dark", notifications: ["email", "push"]}
        }
      }

      assert :ok = EctoAdapter.put(adapter, "nested_key", data)
      assert {:ok, ^data} = EctoAdapter.get(adapter, "nested_key")
    end

    test "put/4 honors a custom :timeout option", %{adapter: adapter} do
      assert :ok = EctoAdapter.put(adapter, "timeout_key", %{ok: true}, timeout: 5_000)
      assert {:ok, %{ok: true}} = EctoAdapter.get(adapter, "timeout_key", timeout: 5_000)
    end
  end

  describe "delete/3" do
    test "removes a previously stored key", %{adapter: adapter} do
      :ok = EctoAdapter.put(adapter, "key", %{data: "value"})
      assert {:ok, _} = EctoAdapter.get(adapter, "key")

      assert :ok = EctoAdapter.delete(adapter, "key")
      assert {:error, :not_found} = EctoAdapter.get(adapter, "key")
    end

    test "is a no-op (still :ok) for a key that never existed", %{adapter: adapter} do
      assert :ok = EctoAdapter.delete(adapter, "never_existed")
    end
  end

  describe "validate_key/1" do
    test "accepts a non-empty binary within the 255-byte limit" do
      assert :ok = EctoAdapter.validate_key("valid_key")
      assert :ok = EctoAdapter.validate_key(String.duplicate("x", 255))
    end

    test "rejects the empty binary, oversized binaries, and non-binaries" do
      assert {:error, :invalid_key} = EctoAdapter.validate_key("")
      assert {:error, :invalid_key} = EctoAdapter.validate_key(String.duplicate("x", 256))
      assert {:error, :invalid_key} = EctoAdapter.validate_key(123)
      assert {:error, :invalid_key} = EctoAdapter.validate_key(nil)
    end
  end

  describe "normalize_key/1" do
    test "downcases binary keys" do
      assert EctoAdapter.normalize_key("USER:123") == "user:123"
    end

    test "downcases inspected atoms" do
      assert EctoAdapter.normalize_key(:AtomKey) == ":atomkey"
    end

    test "stringifies and downcases other terms" do
      assert EctoAdapter.normalize_key(123) == "123"
    end
  end

  describe "generate_key/0" do
    test "produces unique UUID-v4-formatted strings" do
      key1 = EctoAdapter.generate_key()
      key2 = EctoAdapter.generate_key()

      assert is_binary(key1)
      assert key1 != key2

      assert String.match?(
               key1,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
             )
    end
  end

  describe "query/2 and query/3" do
    test "query/2 with :all returns all stored entries", %{adapter: adapter} do
      :ok = EctoAdapter.put(adapter, "key1", %{value: 1})
      :ok = EctoAdapter.put(adapter, "key2", %{value: 2})

      assert {:ok, results} = EctoAdapter.query(adapter, :all)
      assert length(results) == 2

      keys = Enum.map(results, fn {key, _value} -> key end)
      assert "key1" in keys
      assert "key2" in keys
    end

    test "query/3 respects the :limit option", %{adapter: adapter} do
      for i <- 1..5, do: EctoAdapter.put(adapter, "key#{i}", %{value: i})

      assert {:ok, results} = EctoAdapter.query(adapter, :all, limit: 2)
      assert length(results) == 2
    end

    test "query/3 rejects unsupported query specs", %{adapter: adapter} do
      assert {:error, :unsupported_query} = EctoAdapter.query(adapter, {:custom, :query}, [])
    end
  end

  describe "count/2" do
    test "reports the total number of stored entries", %{adapter: adapter} do
      assert {:ok, 0} = EctoAdapter.count(adapter, :all)

      :ok = EctoAdapter.put(adapter, "key1", %{value: 1})
      :ok = EctoAdapter.put(adapter, "key2", %{value: 2})

      assert {:ok, 2} = EctoAdapter.count(adapter, :all)
    end
  end

  describe "stream/2 and stream_into/3" do
    test "stream_into/3 bulk-inserts an enumerable of {key, value} pairs", %{adapter: adapter} do
      data_stream = Stream.map(1..5, fn i -> {"skey#{i}", %{value: i}} end)

      assert :ok = EctoAdapter.stream_into(adapter, data_stream)
      assert {:ok, 5} = EctoAdapter.count(adapter, :all)
      assert {:ok, %{value: 3}} = EctoAdapter.get(adapter, "skey3")
    end

    test "stream_into/3 honors a custom :batch_size", %{adapter: adapter} do
      data_stream = Stream.map(1..10, fn i -> {"bkey#{i}", %{value: i}} end)

      assert :ok = EctoAdapter.stream_into(adapter, data_stream, batch_size: 3)
      assert {:ok, 10} = EctoAdapter.count(adapter, :all)
    end

    test "stream/2 yields every stored {key, value} pair inside a transaction", %{
      adapter: adapter
    } do
      for i <- 1..5, do: EctoAdapter.put(adapter, "stream_key#{i}", %{value: i})

      {:ok, data} =
        Repo.transaction(fn ->
          adapter |> EctoAdapter.stream() |> Enum.to_list()
        end)

      assert length(data) == 5
    end

    test "stream/2 honors a custom :batch_size", %{adapter: adapter} do
      for i <- 1..10, do: EctoAdapter.put(adapter, "stream_b_key#{i}", %{value: i})

      {:ok, data} =
        Repo.transaction(fn ->
          adapter |> EctoAdapter.stream(batch_size: 3) |> Enum.to_list()
        end)

      assert length(data) == 10
    end
  end

  describe "transaction/3" do
    test "commits successfully and persists writes", %{adapter: adapter} do
      {:ok, result} =
        EctoAdapter.transaction(adapter, fn ->
          :ok = EctoAdapter.put(adapter, "tx_key", %{data: "tx_value"})
          "transaction_completed"
        end)

      assert result == "transaction_completed"
      assert {:ok, %{data: "tx_value"}} = EctoAdapter.get(adapter, "tx_key")
    end

    test "rolls back on an explicit Repo.rollback/1", %{adapter: adapter} do
      assert {:error, :rolled_back} =
               EctoAdapter.transaction(adapter, fn ->
                 :ok = EctoAdapter.put(adapter, "tx_rollback_key", %{data: "tx_value"})
                 Repo.rollback(:rolled_back)
               end)

      assert {:error, :not_found} = EctoAdapter.get(adapter, "tx_rollback_key")
    end
  end

  describe "get_metrics/1" do
    test "returns the metrics map carried on the adapter struct", %{adapter: adapter} do
      metrics = EctoAdapter.get_metrics(adapter)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations)
      assert Map.has_key?(metrics, :queries)
      assert Map.has_key?(metrics, :transactions)
      assert Map.has_key?(metrics, :errors)
    end
  end

  describe "health_check/1" do
    test "reports :ok when Postgres answers and a write+read round-trips", %{adapter: adapter} do
      assert :ok = EctoAdapter.health_check(adapter)
    end
  end
end
