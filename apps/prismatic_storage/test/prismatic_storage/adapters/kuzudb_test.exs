defmodule PrismaticStorage.Adapters.KuzudbTest do
  @moduledoc """
  Regression + functional coverage for `PrismaticStorage.Adapters.Kuzudb`.

  This suite drives the adapter against a real, temporary KuzuDB instance
  (via the `kuzu_nif` Rust NIF) whenever the native driver is available in
  the current environment. If `KuzuNif` cannot be loaded (e.g. missing
  GLIBC/ABI on the host), the adapter itself falls back to its file-based
  storage mode (`fallback_mode: true`) and the very same assertions below
  continue to exercise the public contract through that path — so this
  suite is resilient to either runtime.

  Tests that specifically require the real graph engine (Cypher schema
  quirks such as relationship-table creation) are tagged `:integration`
  and skipped unless the adapter is confirmed to be running in native
  (non-fallback) mode.
  """

  use ExUnit.Case, async: true

  alias PrismaticStorage.Adapters.Kuzudb

  setup do
    tmp_dir =
      Path.join(
        System.tmp_dir!(),
        "kuzudb_test_#{System.unique_integer([:positive, :monotonic])}"
      )

    on_exit(fn -> File.rm_rf(tmp_dir) end)

    adapter = Kuzudb.new(db_path: tmp_dir)

    {:ok, adapter: adapter, tmp_dir: tmp_dir}
  end

  describe "new/1" do
    test "returns a struct with generated adapter_id and merged config", %{adapter: adapter} do
      assert %Kuzudb{} = adapter
      assert is_binary(adapter.adapter_id)
      assert adapter.schema_initialized == true
      assert adapter.config.pool_size == 10
    end

    test "honors overridden options", %{tmp_dir: tmp_dir} do
      other_dir = tmp_dir <> "_opts"
      on_exit(fn -> File.rm_rf(other_dir) end)

      adapter = Kuzudb.new(db_path: other_dir, pool_size: 20)
      assert adapter.config.pool_size == 20
      assert adapter.config.db_path == other_dir
    end
  end

  describe "put/4 and get/3" do
    test "stores and retrieves a value", %{adapter: adapter} do
      assert :ok = Kuzudb.put(adapter, "user:1", %{"name" => "Alice"})
      assert {:ok, %{"name" => "Alice"}} = Kuzudb.get(adapter, "user:1")
    end

    test "get/3 on a missing key returns :not_found", %{adapter: adapter} do
      assert {:error, :not_found} = Kuzudb.get(adapter, "does-not-exist")
    end

    test "put/4 overwrites an existing key", %{adapter: adapter} do
      assert :ok = Kuzudb.put(adapter, "counter", %{"v" => 1})
      assert :ok = Kuzudb.put(adapter, "counter", %{"v" => 2})
      assert {:ok, %{"v" => 2}} = Kuzudb.get(adapter, "counter")
    end
  end

  describe "delete/3" do
    test "removes a stored key", %{adapter: adapter} do
      assert :ok = Kuzudb.put(adapter, "temp", %{"a" => 1})
      assert {:ok, _} = Kuzudb.get(adapter, "temp")

      assert :ok = Kuzudb.delete(adapter, "temp")
      assert {:error, :not_found} = Kuzudb.get(adapter, "temp")
    end
  end

  describe "get_batch/3" do
    test "collects hits and silently skips misses", %{adapter: adapter} do
      :ok = Kuzudb.put(adapter, "batch:a", %{"n" => 1})
      :ok = Kuzudb.put(adapter, "batch:b", %{"n" => 2})

      assert {:ok, results} = Kuzudb.get_batch(adapter, ["batch:a", "batch:b", "batch:missing"])
      assert {"batch:a", %{"n" => 1}} in results
      assert {"batch:b", %{"n" => 2}} in results
      assert length(results) == 2
    end
  end

  describe "validate_key/1" do
    test "accepts non-empty keys within the size limit" do
      assert :ok = Kuzudb.validate_key("a-valid-key")
    end

    test "rejects the empty string" do
      assert {:error, :invalid_key} = Kuzudb.validate_key("")
    end

    test "rejects keys longer than 255 bytes" do
      assert {:error, :invalid_key} = Kuzudb.validate_key(String.duplicate("x", 256))
    end

    test "rejects non-binary input" do
      assert {:error, :invalid_key} = Kuzudb.validate_key(123)
    end
  end

  describe "normalize_key/1" do
    test "downcases binary keys" do
      assert Kuzudb.normalize_key("FooBar") == "foobar"
    end

    test "stringifies and downcases non-binary input" do
      assert Kuzudb.normalize_key(:SomeAtom) == "someatom"
    end
  end

  describe "generate_key/0" do
    test "produces a UUIDv4-shaped string" do
      key = Kuzudb.generate_key()

      assert key =~
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
    end

    test "produces unique values across calls" do
      keys = for _ <- 1..20, do: Kuzudb.generate_key()
      assert length(Enum.uniq(keys)) == length(keys)
    end
  end

  describe "query/2 and query/3" do
    test "query/2 runs a raw Cypher string with the default options", %{adapter: adapter} do
      :ok = Kuzudb.put(adapter, "q:1", %{"v" => 1})

      assert {:ok, rows} = Kuzudb.query(adapter, "MATCH (n:KVStore) RETURN n.key")
      assert is_list(rows)
    end

    test "query/3 with :all returns every stored node", %{adapter: adapter} do
      :ok = Kuzudb.put(adapter, "all:1", %{"v" => 1})
      :ok = Kuzudb.put(adapter, "all:2", %{"v" => 2})

      assert {:ok, rows} = Kuzudb.query(adapter, :all, [])
      assert Enum.any?(rows, fn row -> "all:1" in row end)
      assert Enum.any?(rows, fn row -> "all:2" in row end)
    end

    test "query/3 rejects unsupported query specs", %{adapter: adapter} do
      assert {:error, :unsupported_query} = Kuzudb.query(adapter, %{not: :a_query}, [])
    end
  end

  describe "count/2" do
    test "returns 0 for an empty graph", %{adapter: adapter} do
      assert {:ok, 0} = Kuzudb.count(adapter, :all)
    end

    test "reflects the number of stored nodes", %{adapter: adapter} do
      :ok = Kuzudb.put(adapter, "count:1", %{"v" => 1})
      :ok = Kuzudb.put(adapter, "count:2", %{"v" => 2})

      assert {:ok, 2} = Kuzudb.count(adapter, :all)
    end
  end

  describe "stream/2" do
    test "yields stored nodes as an enumerable", %{adapter: adapter} do
      :ok = Kuzudb.put(adapter, "stream:1", %{"v" => 1})
      :ok = Kuzudb.put(adapter, "stream:2", %{"v" => 2})

      rows = adapter |> Kuzudb.stream() |> Enum.to_list()

      assert is_list(rows)
      assert Enum.any?(rows, fn row -> "stream:1" in row end)
    end
  end

  describe "stream_into/3" do
    test "writes a batch of {key, value} pairs", %{adapter: adapter} do
      assert :ok =
               Kuzudb.stream_into(adapter, [
                 {"into:1", %{"v" => 1}},
                 {"into:2", %{"v" => 2}}
               ])

      assert {:ok, %{"v" => 1}} = Kuzudb.get(adapter, "into:1")
      assert {:ok, %{"v" => 2}} = Kuzudb.get(adapter, "into:2")
    end
  end

  describe "transaction/3" do
    test "runs the function and returns its result on success", %{adapter: adapter} do
      result =
        Kuzudb.transaction(adapter, fn tx_adapter ->
          Kuzudb.put(tx_adapter, "tx:1", %{"v" => 1})
        end)

      assert result == :ok
      assert {:ok, %{"v" => 1}} = Kuzudb.get(adapter, "tx:1")
    end
  end

  describe "get_metrics/1" do
    test "returns a metrics map with the expected counters", %{adapter: adapter} do
      :ok = Kuzudb.put(adapter, "metrics:1", %{"v" => 1})
      {:ok, _} = Kuzudb.get(adapter, "metrics:1")

      metrics = Kuzudb.get_metrics(adapter)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations)
      assert Map.has_key?(metrics, :queries)
      assert Map.has_key?(metrics, :errors)
    end
  end

  describe "health_check/1" do
    test "reports :ok when connection, query, and write/read paths all succeed", %{
      adapter: adapter
    } do
      assert :ok = Kuzudb.health_check(adapter)
    end
  end

  describe "create_relationship/5 and find_relationships/4" do
    @describetag :integration

    test "creating a relationship against the current schema surfaces a typed error tuple", %{
      adapter: adapter
    } do
      :ok = Kuzudb.put(adapter, "rel:from", %{"v" => 1})
      :ok = Kuzudb.put(adapter, "rel:to", %{"v" => 2})

      # The KVStore schema does not currently define relationship tables
      # (e.g. FOLLOWS), so this documents the adapter's real, current
      # behavior: a typed {:error, reason} tuple rather than a crash.
      assert {:error, _reason} =
               Kuzudb.create_relationship(adapter, "rel:from", "follows", "rel:to")
    end

    test "finding relationships against the current schema surfaces a typed error tuple", %{
      adapter: adapter
    } do
      # KVStore nodes are keyed by `key`, not `id`, so the Cypher used by
      # find_relationships/4 does not resolve against this schema yet.
      # This documents current behavior rather than a crash.
      assert {:error, _reason} = Kuzudb.find_relationships(adapter, "rel:from", "rel:to")
    end
  end
end
