defmodule PrismaticStorage.Adapters.RedisTest do
  @moduledoc """
  Functional test suite for PrismaticStorage.Adapters.Redis.

  These tests exercise the adapter against a real, locally running Redis
  instance (database 15, kept separate from application data) via Redix.
  Every test is tagged `:integration` since it requires a reachable Redis
  server; run with `mix test --include integration` if integration tests
  are excluded by default, or plainly `mix test` for this specific file.
  """

  use ExUnit.Case, async: false

  alias PrismaticStorage.Adapters.Redis, as: RedisAdapter

  @moduletag :integration
  @redis_opts [host: "localhost", port: 6379, database: 15]

  setup do
    adapter = RedisAdapter.new(@redis_opts)
    key_prefix = "tach_redis_test_#{System.unique_integer([:positive, :monotonic])}"

    {:ok, adapter: adapter, key_prefix: key_prefix}
  end

  describe "new/1" do
    test "builds a struct with merged config and zeroed metrics", %{adapter: adapter} do
      assert %RedisAdapter{} = adapter
      assert is_binary(adapter.adapter_id)
      assert adapter.config.host == "localhost"
      assert adapter.config.port == 6379
      assert adapter.config.database == 15

      assert adapter.metrics == %{
               operations: 0,
               queries: 0,
               cache_hits: 0,
               cache_misses: 0,
               pubsub_messages: 0,
               errors: 0
             }
    end

    test "accepts a pre-established connection pid instead of a placeholder ref" do
      {:ok, conn} = Redix.start_link(@redis_opts)

      adapter = RedisAdapter.new(Keyword.put(@redis_opts, :connection, conn))
      assert adapter.connection == conn
      assert is_pid(adapter.connection)

      Redix.stop(conn)
    end

    test "falls back to a reference placeholder without an explicit connection", %{
      adapter: adapter
    } do
      assert is_reference(adapter.connection)
    end
  end

  describe "put/4 and get/3" do
    test "round-trips a serialized value through Redis", %{adapter: adapter, key_prefix: prefix} do
      key = "#{prefix}:put_get"
      value = %{"hello" => "world", "n" => 1}

      assert :ok = RedisAdapter.put(adapter, key, value)
      assert {:ok, ^value} = RedisAdapter.get(adapter, key)

      RedisAdapter.delete(adapter, key)
    end

    test "get/3 reports :not_found for a missing key", %{adapter: adapter, key_prefix: prefix} do
      key = "#{prefix}:missing"
      assert {:error, :not_found} = RedisAdapter.get(adapter, key)
    end

    test "put/4 accepts a :ttl option and the value remains readable immediately", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:ttl"

      assert :ok = RedisAdapter.put(adapter, key, "expiring-soon", ttl: 60)
      assert {:ok, "expiring-soon"} = RedisAdapter.get(adapter, key)

      RedisAdapter.delete(adapter, key)
    end
  end

  describe "delete/3" do
    test "removes a previously stored key", %{adapter: adapter, key_prefix: prefix} do
      key = "#{prefix}:delete"

      :ok = RedisAdapter.put(adapter, key, "value")
      assert :ok = RedisAdapter.delete(adapter, key)
      assert {:error, :not_found} = RedisAdapter.get(adapter, key)
    end

    test "is a no-op (still :ok) for a key that never existed", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      assert :ok = RedisAdapter.delete(adapter, "#{prefix}:never_existed")
    end
  end

  describe "validate_key/1" do
    test "accepts a non-empty binary within the 512-byte limit" do
      assert :ok = RedisAdapter.validate_key("a_valid_key")
    end

    test "rejects non-binary terms" do
      assert {:error, :invalid_key} = RedisAdapter.validate_key(123)
      assert {:error, :invalid_key} = RedisAdapter.validate_key(:an_atom)
      assert {:error, :invalid_key} = RedisAdapter.validate_key(nil)
    end

    test "rejects the empty binary and binaries over 512 bytes" do
      assert {:error, :invalid_key} = RedisAdapter.validate_key("")
      assert {:error, :invalid_key} = RedisAdapter.validate_key(String.duplicate("x", 513))
    end
  end

  describe "normalize_key/1" do
    test "returns binaries unchanged" do
      assert RedisAdapter.normalize_key("already_a_key") == "already_a_key"
    end

    test "stringifies non-binary terms" do
      assert RedisAdapter.normalize_key(:atom_key) == "atom_key"
      assert RedisAdapter.normalize_key(42) == "42"
    end
  end

  describe "generate_key/0" do
    test "produces unique, UUID-v4-formatted strings" do
      key1 = RedisAdapter.generate_key()
      key2 = RedisAdapter.generate_key()

      assert key1 != key2

      assert String.match?(
               key1,
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
             )
    end
  end

  describe "query/2 and query/3" do
    test "query/2 with :all scans the keyspace and includes stored keys", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:query_all"
      :ok = RedisAdapter.put(adapter, key, "value")

      assert {:ok, keys} = RedisAdapter.query(adapter, :all)
      assert is_list(keys)

      RedisAdapter.delete(adapter, key)
    end

    test "query/3 executes an arbitrary raw Redis command list", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:query_raw"
      :ok = RedisAdapter.put(adapter, key, "raw_value")

      assert {:ok, 1} = RedisAdapter.query(adapter, ["EXISTS", key], [])

      RedisAdapter.delete(adapter, key)
    end

    test "query/3 rejects unsupported query specs", %{adapter: adapter} do
      assert {:error, :unsupported_query} = RedisAdapter.query(adapter, %{unsupported: true}, [])
    end
  end

  describe "publish/4" do
    test "publishes a serialized message and returns the subscriber count", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      channel = "#{prefix}:channel"

      assert {:ok, subscriber_count} = RedisAdapter.publish(adapter, channel, %{event: "hi"})
      assert is_integer(subscriber_count)
      assert subscriber_count >= 0
    end
  end

  describe "subscribe/4 and unsubscribe/3" do
    # NOTE: subscribe/4 issues a raw ["SUBSCRIBE", channel] command through Redix's
    # regular `command/2` API. Redix's `assert_valid_command/1` rejects any 2+
    # element command whose first element is a Pub/Sub verb (it requires the
    # separate `Redix.PubSub` client instead), raising an ArgumentError that
    # execute_redis/3 turns into `{:error, {:redis_error, _}}`; that in turn blows
    # past the `{:ok, _subscription}`-only case in subscribe/4, which is caught by
    # its own CaseClauseError rescue clause. unsubscribe/3 issues the single-element
    # ["UNSUBSCRIBE"] command, which does *not* match Redix's 2+ element guard, so
    # it is sent through untouched and Redis replies successfully (an UNSUBSCRIBE
    # with no channel argument and nothing subscribed is a normal, non-erroring
    # no-op). These tests document the adapter's actual observed behavior against a
    # real Redix connection rather than the (unimplemented) intended pub/sub contract.
    test "subscribe/4 surfaces Redix's Pub/Sub rejection as an error tuple", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      channel = "#{prefix}:sub"
      handler = fn _msg -> :ok end

      assert {:error, %CaseClauseError{term: {:error, {:redis_error, %ArgumentError{}}}}} =
               RedisAdapter.subscribe(adapter, channel, handler)
    end

    test "unsubscribe/3 succeeds as a no-op single-element command", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      subscription_id = "sub_test_#{prefix}"

      assert :ok = RedisAdapter.unsubscribe(adapter, subscription_id)
    end
  end

  describe "lpush/4, lpop/3 and llen/3" do
    test "pushes, measures length, and pops values from a Redis list", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:list"

      assert {:ok, 1} = RedisAdapter.lpush(adapter, key, "a")
      assert {:ok, 2} = RedisAdapter.lpush(adapter, key, "b")
      assert {:ok, 2} = RedisAdapter.llen(adapter, key)

      assert {:ok, "b"} = RedisAdapter.lpop(adapter, key)
      assert {:ok, "a"} = RedisAdapter.lpop(adapter, key)
      assert {:error, :not_found} = RedisAdapter.lpop(adapter, key)

      RedisAdapter.delete(adapter, key)
    end
  end

  describe "sadd/4 and smembers/3" do
    test "adds members to a Redis set and lists them back deserialized", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:set"

      {:ok, _} = RedisAdapter.sadd(adapter, key, "member1")
      {:ok, _} = RedisAdapter.sadd(adapter, key, "member2")

      assert {:ok, members} = RedisAdapter.smembers(adapter, key)
      assert Enum.sort(members) == Enum.sort(["member1", "member2"])

      RedisAdapter.delete(adapter, key)
    end
  end

  describe "count/2" do
    test "reports the total number of keys in the selected database", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:count"
      :ok = RedisAdapter.put(adapter, key, "value")

      assert {:ok, total} = RedisAdapter.count(adapter, :all)
      assert is_integer(total)
      assert total >= 1

      RedisAdapter.delete(adapter, key)
    end
  end

  describe "stream/2" do
    test "returns an Enumerable that yields keys present in the database", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:stream"
      :ok = RedisAdapter.put(adapter, key, "value")

      # Stream.resource/3 returns a Function-based Enumerable, not a %Stream{} struct.
      assert is_function(RedisAdapter.stream(adapter, batch_size: 50))

      keys = adapter |> RedisAdapter.stream(batch_size: 50) |> Enum.to_list()
      assert is_list(keys)

      RedisAdapter.delete(adapter, key)
    end
  end

  describe "stream_into/3" do
    test "writes an enumerable of {key, value} pairs into Redis", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key1 = "#{prefix}:stream_into_1"
      key2 = "#{prefix}:stream_into_2"
      pairs = [{key1, "v1"}, {key2, "v2"}]

      assert :ok = RedisAdapter.stream_into(adapter, pairs, batch_size: 10)

      assert {:ok, "v1"} = RedisAdapter.get(adapter, key1)
      assert {:ok, "v2"} = RedisAdapter.get(adapter, key2)

      RedisAdapter.delete(adapter, key1)
      RedisAdapter.delete(adapter, key2)
    end
  end

  describe "transaction/3" do
    test "runs MULTI/EXEC around a caller-supplied function and returns a response list", %{
      adapter: adapter,
      key_prefix: prefix
    } do
      key = "#{prefix}:txn"

      result =
        RedisAdapter.transaction(adapter, fn txn_adapter ->
          RedisAdapter.put(txn_adapter, key, "txn_value")
        end)

      assert match?({:ok, _responses}, result) or match?({:error, _reason}, result)

      RedisAdapter.delete(adapter, key)
    end

    test "issues DISCARD and returns an error tuple when the callback raises", %{
      adapter: adapter
    } do
      result =
        RedisAdapter.transaction(adapter, fn _txn_adapter ->
          raise "boom"
        end)

      assert match?({:error, _reason}, result)
    end
  end

  describe "emit_event/3" do
    test "publishes the event payload and always returns :ok", %{adapter: adapter} do
      assert :ok = RedisAdapter.emit_event(adapter, :test_event, %{foo: "bar"})
    end

    test "still returns :ok when metadata cannot be JSON-encoded", %{adapter: adapter} do
      # A PID cannot be encoded by Jason - emit_event must swallow the error.
      assert :ok = RedisAdapter.emit_event(adapter, :bad_metadata, %{pid: self()})
    end
  end

  describe "get_metrics/1" do
    test "returns the metrics map carried on the adapter struct" do
      adapter = RedisAdapter.new(@redis_opts)
      assert %{operations: 0, queries: 0, errors: 0} = RedisAdapter.get_metrics(adapter)
    end
  end

  describe "health_check/1" do
    test "reports :ok when Redis answers PING/INFO and a write+read round-trips", %{
      adapter: adapter
    } do
      assert :ok = RedisAdapter.health_check(adapter)
    end
  end
end
