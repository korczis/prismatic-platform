defmodule PrismaticVisitorIntelligence.Cache.MultiLayerTest do
  @moduledoc """
  Functional tests for `PrismaticVisitorIntelligence.Cache.MultiLayer` — the
  two-tier ETS (L1) + Redis (L2) cache.

  `MultiLayer`'s private Redis helpers (`get_from_redis/1`, `put_to_redis/3`,
  `clear_redis/0`, etc.) all call the literal atom `:multilayer_redis`
  directly — they never consult `state.redis_conn` or `state.redis_enabled`
  (a known architectural gap; not fixed here, only exercised). That means
  every one of `MultiLayer`'s public functions reaches for a process
  registered under that exact name regardless of whether the GenServer's own
  Redis config was ever set. This suite starts a *real* Redix connection
  under `:multilayer_redis` against database 15 on a local Redis instance
  (kept separate from application data), mirroring the convention used by
  `PrismaticStorage.Adapters.RedisTest` and
  `PrismaticStorage.Test.RealBackends`. It also includes one test that
  removes that connection to document the module's *actual* behavior when
  Redis is genuinely unreachable: the `rescue _ in ArgumentError` clauses
  sprinkled through the Redis helpers do **not** catch this case, because
  Redix's `GenServer.whereis/1` -> `Process.monitor/1` -> `:DOWN` path raises
  an `exit({:redix_exited_during_call, :noproc})`, which is an `:exit`
  signal, not a rescuable `:error`. That is a real, load-bearing (if
  surprising) fact about this module worth locking down with a regression
  test rather than silently working around it.

  A second, unrelated real bug lives in `stats/0`: its `handle_call`
  callback does `Map.get(:ets.info(table), :size)`, but `:ets.info/1`
  returns a keyword list, not a map, on every OTP version — so calling
  `stats/0` always raises `BadMapError` inside the GenServer, which crashes
  the process and (since it owns the ETS table) destroys the cache's ETS
  table along with it. This suite documents that crash directly rather than
  asserting a `stats/0` contract the module doesn't actually honor, and
  every `setup` defensively restarts both the GenServer and the Redis
  connection so one test's crash can never cascade into unrelated failures.
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Cache.MultiLayer

  @redis_name :multilayer_redis
  @redis_opts [host: "localhost", port: 6379, database: 15, name: @redis_name, sync_connect: true]
  @ets_table :multilayer_cache

  # Redix is not a declared dependency of :prismatic_visitor_intelligence
  # (only sibling apps depend on it), even though it is present on the
  # umbrella's shared build/deps path at test time. Mirror the lib module's
  # own defensive `apply/3` + `@compile {:no_warn_undefined, Redix}`
  # convention instead of calling `Redix` directly.
  @compile {:no_warn_undefined, Redix}

  setup do
    :ok = ensure_multi_layer_started()
    :ok = ensure_redis_connection_started()
    :ok = MultiLayer.clear()
    :ok
  end

  describe "get/1 and put/3" do
    test "put stores a value and get retrieves it from L1 (ETS)" do
      assert :ok = MultiLayer.put("greeting", "hello world")
      assert {:ok, "hello world"} = MultiLayer.get("greeting")
    end

    test "get returns {:error, :not_found} for a key that was never stored" do
      key = "no-such-key-#{System.unique_integer([:positive])}"
      assert {:error, :not_found} = MultiLayer.get(key)
    end

    test "put accepts arbitrary term values, not just strings" do
      value = %{score: 0.87, tags: [:hot_lead, :enterprise]}
      assert :ok = MultiLayer.put("complex-value", value)
      assert {:ok, ^value} = MultiLayer.get("complex-value")
    end

    test "put respects a custom :ttl option and the value is readable before expiry" do
      assert :ok = MultiLayer.put("ttl-key", 42, ttl: 50)
      assert {:ok, 42} = MultiLayer.get("ttl-key")
    end

    test "an expired entry is treated as not found and evicted from ETS" do
      key = "expiring-key"
      assert :ok = MultiLayer.put(key, "soon-gone", ttl: 1)
      Process.sleep(20)
      assert {:error, :not_found} = MultiLayer.get(key)
    end
  end

  describe "get_many/1 and put_many/2" do
    test "put_many writes several keys and get_many retrieves all of them" do
      items = [{"k1", "v1"}, {"k2", "v2"}, {"k3", "v3"}]
      assert :ok = MultiLayer.put_many(items)

      assert {:ok, results} = MultiLayer.get_many(["k1", "k2", "k3"])
      assert results == %{"k1" => "v1", "k2" => "v2", "k3" => "v3"}
    end

    test "get_many returns only the keys that were actually stored" do
      assert :ok = MultiLayer.put("only-key", "only-value")

      assert {:ok, results} = MultiLayer.get_many(["only-key", "missing-key-xyz"])
      assert results == %{"only-key" => "only-value"}
    end

    test "get_many returns an empty map for an empty key list" do
      assert {:ok, %{}} = MultiLayer.get_many([])
    end

    test "put_many honors a custom :ttl option for the whole batch" do
      items = [{"batch-ttl-1", "a"}, {"batch-ttl-2", "b"}]
      assert :ok = MultiLayer.put_many(items, ttl: 50)

      assert {:ok, %{"batch-ttl-1" => "a", "batch-ttl-2" => "b"}} =
               MultiLayer.get_many(["batch-ttl-1", "batch-ttl-2"])
    end
  end

  describe "delete/1" do
    test "delete removes a key so subsequent get misses" do
      assert :ok = MultiLayer.put("to-delete", "gone-soon")
      assert {:ok, "gone-soon"} = MultiLayer.get("to-delete")

      assert :ok = MultiLayer.delete("to-delete")
      assert {:error, :not_found} = MultiLayer.get("to-delete")
    end

    test "delete on a key that was never stored is a harmless no-op" do
      assert :ok = MultiLayer.delete("never-existed-#{System.unique_integer([:positive])}")
    end
  end

  describe "clear/0" do
    test "clear empties both the ETS and Redis layers" do
      assert :ok = MultiLayer.put("survivor", "no")
      assert :ok = MultiLayer.clear()
      assert {:error, :not_found} = MultiLayer.get("survivor")
    end
  end

  describe "L2 -> L1 promotion" do
    test "get/1 promotes a Redis-only hit back into the ETS layer" do
      key = "promote-test"
      assert :ok = MultiLayer.put(key, "from-redis")

      # Simulate an ETS eviction (e.g. the periodic cleanup sweep) while the
      # Redis copy survives, then confirm the documented L2 read-through +
      # L1 promotion behavior actually happens.
      :ets.delete(@ets_table, key)
      assert [] = :ets.lookup(@ets_table, key)

      assert {:ok, "from-redis"} = MultiLayer.get(key)
      assert [{^key, "from-redis", _expiry}] = :ets.lookup(@ets_table, key)
    end
  end

  describe "warm_cache/2" do
    test "scans matching Redis keys and warms the ETS layer via the fetch function" do
      assert :ok = MultiLayer.put("warm:test:1", "original-value")
      assert :ok = MultiLayer.put("warm:test:2", "original-value")

      fetch_fn = fn key -> {:ok, "warmed:" <> key} end

      assert {:ok, count} = MultiLayer.warm_cache("warm:test:*", fetch_fn)
      assert count >= 2

      assert {:ok, "warmed:warm:test:1"} = MultiLayer.get("warm:test:1")
      assert {:ok, "warmed:warm:test:2"} = MultiLayer.get("warm:test:2")
    end

    test "returns a zero count when no Redis keys match the pattern" do
      assert {:ok, 0} =
               MultiLayer.warm_cache("no-such-prefix:*:#{System.unique_integer([:positive])}", fn _ ->
                 {:ok, "unused"}
               end)
    end
  end

  describe "stats/0" do
    test "currently crashes the GenServer instead of returning metrics (documents a real bug)" do
      # `handle_call(:stats, ...)` does `Map.get(:ets.info(table), :size)`, but
      # `:ets.info/1` returns a keyword list on every OTP version, not a map.
      # That raises `BadMapError` inside the GenServer callback, which crashes
      # the process (and, since it owns the ETS table, destroys the table
      # too). This is real, current behavior for *any* caller of `stats/0` in
      # any environment — not specific to this test's setup.
      #
      # NOTE: the exit reason that actually reaches the caller is the *raw*,
      # unnormalized erlang crash term `{:badmap, ets_info_keyword_list}` —
      # `BadMapError` is only how `Exception.normalize/2` (used by loggers
      # and `rescue`) chooses to *display* that term, not what propagates
      # through a crashed GenServer's exit signal.
      assert :ok = MultiLayer.put("stats-key", "stats-value")

      assert {{:badmap, _ets_info}, {GenServer, :call, _args}} =
               catch_exit(MultiLayer.stats())

      # The GenServer really did die (and, with it, the ETS table it owned).
      # The next test's `setup` restarts both, regardless of ExUnit's
      # randomized test order.
      assert Process.whereis(MultiLayer) == nil
    end
  end

  describe "redis_available?/0" do
    test "reports Redis as unavailable because no :redis app config is set" do
      # NOTE: this reflects `state.redis_enabled`, which only tracks whether
      # `Application.get_env(:prismatic_visitor_intelligence, :redis)` was
      # configured at `init/1` time. It does *not* reflect whether the
      # hardcoded `:multilayer_redis` connection this suite started is
      # actually alive and successfully serving the get/put/etc. tests above
      # — another facet of the same architectural gap described in the
      # module doc for this test file.
      refute MultiLayer.redis_available?()
    end
  end

  describe "Redis connection genuinely absent (documents an architecture gap)" do
    test "get/1 exits instead of degrading gracefully when :multilayer_redis is not registered" do
      # Deliberately never `put/2` this key first: if it were already in L1
      # (ETS), `get/1` would return via the ETS hit branch without ever
      # attempting the Redis path at all, and there would be nothing to
      # catch. Using a key that was never stored forces a genuine L1 miss,
      # so `get/1` falls through to `get_from_redis/1`.
      key = "never-cached-#{System.unique_integer([:positive])}"

      :ok = apply(:gen_statem, :stop, [@redis_name])
      assert Process.whereis(@redis_name) == nil

      assert {:redix_exited_during_call, :noproc} =
               catch_exit(MultiLayer.get(key))

      # The next test's `setup` restores a live connection unconditionally
      # (it PING-verifies rather than trusting name registration alone), so
      # no manual restore is needed here regardless of ExUnit's randomized
      # test execution order.
    end
  end

  # ========== Test Support ==========

  # `MultiLayer.start_link/1` calls `GenServer.start_link/3`, which *links*
  # the calling process to the GenServer. Since this helper is invoked from
  # inside a `setup` block (running in whichever test process happens to run
  # first), that would make the shared, cross-test `MultiLayer` process
  # linked to one specific test's process. If that same test later crashes
  # the GenServer on purpose (see the `stats/0` describe block), the crash
  # would propagate straight into the test process via the link, killing it
  # outright instead of surfacing as a clean, catchable `GenServer.call`
  # exit. `GenServer.start/3` runs the same `init/1` callback without ever
  # linking, which is what a long-lived shared test fixture needs.
  defp ensure_multi_layer_started do
    case Process.whereis(MultiLayer) do
      nil ->
        start_multi_layer()

      pid ->
        if :ets.whereis(@ets_table) == :undefined do
          # Somehow alive without its expected ETS table -- replace it with
          # a known-good instance rather than let every cache operation fail.
          GenServer.stop(pid, :normal, 5_000)
          start_multi_layer()
        else
          :ok
        end
    end
  end

  defp start_multi_layer do
    {:ok, _pid} = GenServer.start(MultiLayer, [], name: MultiLayer)
    :ok
  end

  # Verifies the shared `:multilayer_redis` connection with a real PING
  # rather than trusting bare name registration, and force-restarts it if
  # unresponsive. This test suite is not the only thing that can kill that
  # connection (one test in this file deliberately stops it, and the shared
  # dev machine may be under heavy concurrent load from other test runs), so
  # every `setup` needs to be able to recover from a genuinely dead — not
  # just absent — connection.
  defp ensure_redis_connection_started do
    if Code.ensure_loaded?(Redix) do
      case Process.whereis(@redis_name) do
        nil -> start_redis_connection()
        pid -> if redis_responsive?(pid), do: :ok, else: restart_redis_connection(pid)
      end
    else
      :ok
    end
  end

  defp redis_responsive?(pid) do
    Process.alive?(pid) and match?({:ok, "PONG"}, apply(Redix, :command, [@redis_name, ["PING"]]))
  catch
    :exit, _ -> false
  end

  defp restart_redis_connection(pid) do
    if Process.alive?(pid) do
      apply(:gen_statem, :stop, [@redis_name])
    end

    start_redis_connection()
  catch
    :exit, _ -> start_redis_connection()
  end

  defp start_redis_connection do
    case apply(Redix, :start_link, [@redis_opts]) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end
  end
end
