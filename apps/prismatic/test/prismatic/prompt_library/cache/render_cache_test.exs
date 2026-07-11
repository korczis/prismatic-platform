defmodule Prismatic.PromptLibrary.Cache.RenderCacheTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Cache.RenderCache

  setup do
    start_supervised!({RenderCache, max_entries: 100, default_ttl_ms: 60_000})
    :ok
  end

  describe "put/get round-trip" do
    test "stores and retrieves a rendered result by key" do
      key = "render-key-1"
      rendered = [%{role: "user", content: "hello"}]

      assert :miss = RenderCache.get(key)
      assert :ok = RenderCache.put(key, rendered)
      assert {:hit, ^rendered} = RenderCache.get(key)
    end

    test "invalidate/1 removes a single entry" do
      assert :ok = RenderCache.put("k", [1, 2, 3])
      assert {:hit, _} = RenderCache.get("k")
      assert :ok = RenderCache.invalidate("k")
      assert :miss = RenderCache.get("k")
    end
  end

  describe "cacheable?/1" do
    test "returns true for a schema with no sensitive variables" do
      schema = %{
        "topic" => %{"type" => "string"},
        "count" => %{"type" => "integer"}
      }

      assert RenderCache.cacheable?(schema)
    end

    test "returns false when any variable is sensitive (string key)" do
      schema = %{
        "topic" => %{"type" => "string"},
        "api_key" => %{"type" => "string", "sensitive" => true}
      }

      refute RenderCache.cacheable?(schema)
    end

    test "returns false when any variable is sensitive (atom key)" do
      schema = %{"secret" => %{sensitive: true}}
      refute RenderCache.cacheable?(schema)
    end

    test "returns true for a non-map schema" do
      assert RenderCache.cacheable?(nil)
    end
  end

  describe "sensitive-prompt guard on put/3" do
    test "put/3 is a silent no-op when opts[:variable_schema] is sensitive-flagged" do
      key = "sensitive-render"
      schema = %{"password" => %{"sensitive" => true}}

      assert :ok =
               RenderCache.put(key, [%{role: "user", content: "secret"}], variable_schema: schema)

      # Nothing was written.
      assert :miss = RenderCache.get(key)
    end

    test "put/3 writes normally when variable_schema is not sensitive" do
      key = "safe-render"
      schema = %{"topic" => %{"type" => "string"}}

      assert :ok = RenderCache.put(key, [%{role: "user", content: "hi"}], variable_schema: schema)
      assert {:hit, _} = RenderCache.get(key)
    end
  end

  describe "invalidate_by_content_hash_prefix/1" do
    test "removes all renders derived from a given content hash" do
      hash = String.duplicate("a", 64)

      assert :ok = RenderCache.put("rk-1", [1], content_hash: hash)
      assert :ok = RenderCache.put("rk-2", [2], content_hash: hash)
      assert :ok = RenderCache.put("rk-other", [3], content_hash: String.duplicate("b", 64))

      assert {:hit, _} = RenderCache.get("rk-1")
      assert {:hit, _} = RenderCache.get("rk-2")

      assert :ok = RenderCache.invalidate_by_content_hash_prefix(hash)

      assert :miss = RenderCache.get("rk-1")
      assert :miss = RenderCache.get("rk-2")
      # A render from a different content hash is untouched.
      assert {:hit, _} = RenderCache.get("rk-other")
    end

    test "supports a genuine prefix match" do
      full_hash = String.duplicate("c", 64)
      assert :ok = RenderCache.put("rk-p", [1], content_hash: full_hash)

      assert :ok = RenderCache.invalidate_by_content_hash_prefix(String.slice(full_hash, 0, 8))
      assert :miss = RenderCache.get("rk-p")
    end
  end

  describe "TTL expiry" do
    test "an entry past its TTL reads as a miss" do
      assert :ok = RenderCache.put("ttl-render", [1], ttl_ms: 20)
      assert {:hit, _} = RenderCache.get("ttl-render")
      Process.sleep(40)
      assert :miss = RenderCache.get("ttl-render")
    end
  end

  describe "telemetry" do
    test "emits render-layer events" do
      handler_id = "render-cache-test-#{System.unique_integer([:positive])}"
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

      assert :ok = RenderCache.put("t", [1])

      assert_receive {:telemetry, [:prismatic, :prompt_library, :cache, :write], %{count: 1},
                      %{layer: :render, key_type: :render}}
    end
  end
end
