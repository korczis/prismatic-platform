defmodule Prismatic.LLM.Bridges.ChatGPT.CacheTest do
  @moduledoc """
  Test suite for ChatGPT Cache module.
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.ChatGPT.Cache

  setup do
    # Start a fresh cache for each test
    name = :"cache_#{:rand.uniform(1_000_000)}"
    ets_table = :"cache_ets_#{:rand.uniform(1_000_000)}"
    ets_stats = :"cache_stats_#{:rand.uniform(1_000_000)}"

    start_supervised!({Cache,
      name: name,
      ets_table: ets_table,
      ets_stats: ets_stats,
      ttl_seconds: 60,
      max_entries: 100
    })

    {:ok, name: name, ets_table: ets_table}
  end

  describe "get/2 and put/3" do
    test "returns :miss for uncached messages" do
      messages = [%{role: "user", content: "Hello"}]

      assert {:miss, cache_key} = Cache.get(messages, model: "gpt-4o")
      assert is_binary(cache_key)
    end

    test "stores and retrieves cached response" do
      messages = [%{role: "user", content: "Hello"}]

      {:miss, cache_key} = Cache.get(messages, model: "gpt-4o")

      :ok = Cache.put(cache_key, "Hello there!", model: "gpt-4o", tokens: 10, cost: 0.001)

      # Wait for async cast
      Process.sleep(10)

      {:ok, entry} = Cache.get(messages, model: "gpt-4o")

      assert entry.response == "Hello there!"
      assert entry.model == "gpt-4o"
      assert entry.tokens == 10
      assert entry.cost == 0.001
    end

    test "cache key includes model" do
      messages = [%{role: "user", content: "Hello"}]

      {:miss, key_gpt4} = Cache.get(messages, model: "gpt-4o")
      {:miss, key_mini} = Cache.get(messages, model: "gpt-4o-mini")

      assert key_gpt4 != key_mini
    end

    test "cache key includes temperature bucket" do
      messages = [%{role: "user", content: "Hello"}]

      {:miss, key_low} = Cache.get(messages, model: "gpt-4o", temperature: 0.1)
      {:miss, key_high} = Cache.get(messages, model: "gpt-4o", temperature: 0.9)

      assert key_low != key_high
    end

    test "same messages produce same cache key" do
      messages = [%{role: "user", content: "Hello"}]

      {:miss, key1} = Cache.get(messages, model: "gpt-4o", temperature: 0.7)
      {:miss, key2} = Cache.get(messages, model: "gpt-4o", temperature: 0.7)

      assert key1 == key2
    end

    test "tracks hit count" do
      messages = [%{role: "user", content: "Hello"}]

      {:miss, cache_key} = Cache.get(messages, model: "gpt-4o")
      :ok = Cache.put(cache_key, "Response", model: "gpt-4o")

      Process.sleep(10)

      # First hit
      {:ok, entry1} = Cache.get(messages, model: "gpt-4o")
      assert entry1.hit_count == 1

      # Second hit
      {:ok, entry2} = Cache.get(messages, model: "gpt-4o")
      assert entry2.hit_count == 2
    end
  end

  describe "exists?/1" do
    test "returns false for non-existent key" do
      refute Cache.exists?("nonexistent_key")
    end

    test "returns true for existing key" do
      messages = [%{role: "user", content: "Test"}]

      {:miss, cache_key} = Cache.get(messages, model: "gpt-4o")
      :ok = Cache.put(cache_key, "Response", model: "gpt-4o")

      Process.sleep(10)

      assert Cache.exists?(cache_key)
    end
  end

  describe "invalidate/1" do
    test "removes specific entry" do
      messages = [%{role: "user", content: "To invalidate"}]

      {:miss, cache_key} = Cache.get(messages, model: "gpt-4o")
      :ok = Cache.put(cache_key, "Response", model: "gpt-4o")

      Process.sleep(10)

      assert Cache.exists?(cache_key)

      :ok = Cache.invalidate(cache_key)

      Process.sleep(10)

      refute Cache.exists?(cache_key)
    end
  end

  describe "invalidate_model/1" do
    test "removes all entries for a model" do
      # Create entries for two models
      for content <- ["A", "B", "C"] do
        messages = [%{role: "user", content: content}]

        {:miss, key} = Cache.get(messages, model: "gpt-4o")
        :ok = Cache.put(key, "Response for #{content}", model: "gpt-4o")
      end

      for content <- ["D", "E"] do
        messages = [%{role: "user", content: content}]

        {:miss, key} = Cache.get(messages, model: "gpt-4o-mini")
        :ok = Cache.put(key, "Response for #{content}", model: "gpt-4o-mini")
      end

      Process.sleep(10)

      # Verify both models have entries
      stats = Cache.stats()
      assert stats.entries == 5

      # Invalidate gpt-4o
      :ok = Cache.invalidate_model("gpt-4o")

      Process.sleep(10)

      # Only gpt-4o-mini entries should remain
      stats = Cache.stats()
      assert stats.entries == 2
    end
  end

  describe "clear/0" do
    test "removes all entries" do
      for i <- 1..5 do
        messages = [%{role: "user", content: "Message #{i}"}]

        {:miss, key} = Cache.get(messages, model: "gpt-4o")
        :ok = Cache.put(key, "Response #{i}", model: "gpt-4o")
      end

      Process.sleep(10)

      stats = Cache.stats()
      assert stats.entries == 5

      :ok = Cache.clear()

      stats = Cache.stats()
      assert stats.entries == 0
      assert stats.hits == 0
      assert stats.misses == 0
    end
  end

  describe "stats/0" do
    test "returns correct statistics" do
      messages = [%{role: "user", content: "Stats test"}]

      # Generate some misses
      {:miss, key} = Cache.get(messages, model: "gpt-4o")
      {:miss, _} = Cache.get([%{role: "user", content: "Another"}], model: "gpt-4o")

      # Store and generate a hit
      :ok = Cache.put(key, "Response", model: "gpt-4o", cost: 0.01)
      Process.sleep(10)

      {:ok, _} = Cache.get(messages, model: "gpt-4o")

      stats = Cache.stats()

      assert stats.entries == 1
      assert stats.hits == 1
      assert stats.misses == 2
      assert stats.hit_rate == Float.round(1 / 3 * 100, 2)
      assert stats.cost_savings == 0.01
      assert is_integer(stats.memory_bytes)
    end
  end

  describe "warm/1" do
    test "pre-populates cache" do
      entries = [
        {[%{role: "user", content: "Hello"}], "Hi there!", model: "gpt-4o", tokens: 5, cost: 0.001},
        {[%{role: "user", content: "Help"}], "How can I help?", model: "gpt-4o", tokens: 10, cost: 0.002},
        {[%{role: "user", content: "Bye"}], "Goodbye!", model: "gpt-4o", tokens: 3, cost: 0.0005}
      ]

      :ok = Cache.warm(entries)

      Process.sleep(10)

      stats = Cache.stats()
      assert stats.entries == 3

      # Verify we can retrieve warmed entries
      {:ok, entry} = Cache.get([%{role: "user", content: "Hello"}], model: "gpt-4o")
      assert entry.response == "Hi there!"
    end
  end

  describe "TTL expiration" do
    test "returns :expired for expired entries" do
      # Start cache with very short TTL
      short_cache_name = :"short_cache_#{:rand.uniform(1_000_000)}"
      short_ets = :"short_ets_#{:rand.uniform(1_000_000)}"
      short_stats = :"short_stats_#{:rand.uniform(1_000_000)}"

      start_supervised!({Cache,
        name: short_cache_name,
        ets_table: short_ets,
        ets_stats: short_stats,
        ttl_seconds: 1
      }, id: short_cache_name)

      messages = [%{role: "user", content: "Expiring"}]

      {:miss, key} = Cache.get(messages, model: "gpt-4o")
      :ok = Cache.put(key, "Response", model: "gpt-4o")

      Process.sleep(10)

      # Should be cached
      {:ok, _} = Cache.get(messages, model: "gpt-4o")

      # Wait for expiration
      Process.sleep(1100)

      # Should be expired
      {:expired, _} = Cache.get(messages, model: "gpt-4o")
    end
  end

  describe "compute_cache_key/2" do
    test "produces deterministic keys" do
      messages = [
        %{role: "system", content: "You are helpful"},
        %{role: "user", content: "Hello"}
      ]

      key1 = Cache.compute_cache_key(messages, model: "gpt-4o", temperature: 0.7)
      key2 = Cache.compute_cache_key(messages, model: "gpt-4o", temperature: 0.7)

      assert key1 == key2
    end

    test "different messages produce different keys" do
      messages1 = [%{role: "user", content: "Hello"}]
      messages2 = [%{role: "user", content: "Hi"}]

      key1 = Cache.compute_cache_key(messages1, model: "gpt-4o")
      key2 = Cache.compute_cache_key(messages2, model: "gpt-4o")

      assert key1 != key2
    end

    test "handles string and atom keys in messages" do
      messages_atoms = [%{role: "user", content: "Test"}]
      messages_strings = [%{"role" => "user", "content" => "Test"}]

      key1 = Cache.compute_cache_key(messages_atoms, model: "gpt-4o")
      key2 = Cache.compute_cache_key(messages_strings, model: "gpt-4o")

      assert key1 == key2
    end
  end
end
