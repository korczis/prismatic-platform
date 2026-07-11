defmodule Prismatic.PromptLibrary.Cache.LookupCacheTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Cache.LookupCache

  setup do
    start_supervised!({LookupCache, max_entries: 5, default_ttl_ms: 60_000})
    :ok
  end

  describe "definitions" do
    test "put/get round-trip" do
      assert :miss = LookupCache.get_definition("def-1")
      assert :ok = LookupCache.put_definition("def-1", %{name: "Alpha"})
      assert {:hit, %{name: "Alpha"}} = LookupCache.get_definition("def-1")
    end

    test "miss on absent key" do
      assert :miss = LookupCache.get_definition("does-not-exist")
    end
  end

  describe "versions" do
    test "put/get round-trip" do
      assert :miss = LookupCache.get_version("def-1", "1.0.0")
      assert :ok = LookupCache.put_version("def-1", "1.0.0", %{body: "hi"})
      assert {:hit, %{body: "hi"}} = LookupCache.get_version("def-1", "1.0.0")
    end
  end

  describe "TTL expiry" do
    test "an entry past its TTL reads as a miss" do
      assert :ok = LookupCache.put_definition("def-ttl", %{v: 1}, ttl_ms: 20)
      assert {:hit, %{v: 1}} = LookupCache.get_definition("def-ttl")
      Process.sleep(40)
      assert :miss = LookupCache.get_definition("def-ttl")
    end
  end

  describe "invalidate_definition/1 (generation bump)" do
    test "invalidating a definition also misses all its cached versions" do
      assert :ok = LookupCache.put_definition("def-x", %{name: "X"})
      assert :ok = LookupCache.put_version("def-x", "1.0.0", %{body: "a"})
      assert :ok = LookupCache.put_version("def-x", "2.0.0", %{body: "b"})

      assert {:hit, _} = LookupCache.get_definition("def-x")
      assert {:hit, _} = LookupCache.get_version("def-x", "1.0.0")
      assert {:hit, _} = LookupCache.get_version("def-x", "2.0.0")

      assert :ok = LookupCache.invalidate_definition("def-x")

      # Definition AND every version under it are now unreachable — even though
      # we never touched the version keys directly (namespace-versioning proof).
      assert :miss = LookupCache.get_definition("def-x")
      assert :miss = LookupCache.get_version("def-x", "1.0.0")
      assert :miss = LookupCache.get_version("def-x", "2.0.0")
    end

    test "invalidation does not affect a different definition" do
      assert :ok = LookupCache.put_version("def-a", "1.0.0", %{body: "a"})
      assert :ok = LookupCache.put_version("def-b", "1.0.0", %{body: "b"})

      assert :ok = LookupCache.invalidate_definition("def-a")

      assert :miss = LookupCache.get_version("def-a", "1.0.0")
      assert {:hit, %{body: "b"}} = LookupCache.get_version("def-b", "1.0.0")
    end
  end

  describe "bounded size eviction" do
    test "eviction triggers at the configured max_entries bound" do
      # max_entries: 5 from setup. Insert 20 distinct definitions.
      for i <- 1..20 do
        assert :ok = LookupCache.put_definition("bound-#{i}", %{i: i})
      end

      size = :ets.info(:prompt_library_lookup_cache, :size)
      assert size <= 5, "expected table bounded to <= 5, got #{inspect(size)}"

      stats = LookupCache.stats()
      assert stats.evictions >= 15
    end
  end

  describe "telemetry" do
    test "hit/miss/write events fire with correct metadata" do
      handler_id = "lookup-cache-test-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :prompt_library, :cache, :hit],
          [:prismatic, :prompt_library, :cache, :miss],
          [:prismatic, :prompt_library, :cache, :write]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      assert :miss = LookupCache.get_definition("telemetry-1")

      assert_receive {:telemetry, [:prismatic, :prompt_library, :cache, :miss], %{count: 1},
                      %{layer: :lookup, key_type: :definition}}

      assert :ok = LookupCache.put_definition("telemetry-1", %{v: 1})

      assert_receive {:telemetry, [:prismatic, :prompt_library, :cache, :write], %{count: 1},
                      %{layer: :lookup, key_type: :definition}}

      assert {:hit, _} = LookupCache.get_definition("telemetry-1")

      assert_receive {:telemetry, [:prismatic, :prompt_library, :cache, :hit], %{count: 1},
                      %{layer: :lookup, key_type: :definition}}
    end

    test "version key_type is reported for version operations" do
      handler_id = "lookup-cache-version-test-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :prompt_library, :cache, :write],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      assert :ok = LookupCache.put_version("dv", "1.0.0", %{})

      assert_receive {:telemetry, [:prismatic, :prompt_library, :cache, :write], %{count: 1},
                      %{layer: :lookup, key_type: :version}}
    end
  end

  describe "stats/0" do
    test "counts hits, misses and writes" do
      assert :miss = LookupCache.get_definition("s-1")
      assert :ok = LookupCache.put_definition("s-1", %{})
      assert {:hit, _} = LookupCache.get_definition("s-1")

      stats = LookupCache.stats()
      assert stats.hits >= 1
      assert stats.misses >= 1
      assert stats.writes >= 1
      assert stats.size >= 1
    end
  end
end
