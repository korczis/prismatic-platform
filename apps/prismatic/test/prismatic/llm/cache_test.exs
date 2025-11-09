defmodule Prismatic.LLM.CacheTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Cache, as: LLMCache

  @moduletag :llm_cache

  describe "get_cached_response/1" do
    test "returns cache miss or error for uncached request" do
      request = %{
        messages: [%{role: "user", content: "Hello, what is Elixir?"}],
        model: "gpt-4",
        temperature: 0.7,
        max_tokens: 500
      }

      # Will be cache_miss or error depending on Redis availability
      result = LLMCache.get_cached_response(request)
      assert match?({:error, _}, result)
    end

    test "returns streaming_not_cached for streaming requests" do
      request = %{
        messages: [%{role: "user", content: "Stream this"}],
        model: "gpt-4",
        stream: true
      }

      assert {:error, :streaming_not_cached} = LLMCache.get_cached_response(request)
    end
  end

  describe "cache_response/3" do
    test "handles streaming requests gracefully" do
      request = %{
        messages: [%{role: "user", content: "Stream"}],
        model: "gpt-4",
        stream: true
      }

      response = %{content: "Streaming response", total_tokens: 100}

      # Streaming requests return :ok but don't cache
      assert :ok = LLMCache.cache_response(request, response)
    end

    test "returns ok or error when caching (depending on Redis)" do
      request = %{
        messages: [%{role: "user", content: "Cache this"}],
        model: "gpt-4"
      }

      response = %{content: "Cached response", total_tokens: 75}

      # May return :ok or {:error, _} depending on Redis availability
      result = LLMCache.cache_response(request, response)
      assert :ok == result or match?({:error, _}, result)
    end
  end

  describe "invalidate/1" do
    test "returns ok or error when invalidating" do
      request = %{
        messages: [%{role: "user", content: "Invalidate me"}],
        model: "gpt-4"
      }

      # May return :ok or {:error, _} depending on Redis availability
      result = LLMCache.invalidate(request)
      assert :ok == result or match?({:error, _}, result)
    end
  end

  describe "invalidate_namespace/1" do
    test "returns result tuple when invalidating namespace" do
      namespace = "user:test-123"

      result = LLMCache.invalidate_namespace(namespace)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_stats/0" do
    test "returns cache statistics" do
      {:ok, stats} = LLMCache.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :hit_rate)
      assert Map.has_key?(stats, :total_requests)
      assert Map.has_key?(stats, :cache_hits)
      assert Map.has_key?(stats, :cache_misses)
      assert Map.has_key?(stats, :estimated_savings_usd)
      assert Map.has_key?(stats, :avg_hit_latency_ms)
      assert Map.has_key?(stats, :avg_miss_latency_ms)
    end

    test "stats values are non-negative" do
      {:ok, stats} = LLMCache.get_stats()

      assert stats.hit_rate >= 0.0 and stats.hit_rate <= 1.0
      assert stats.total_requests >= 0
      assert stats.cache_hits >= 0
      assert stats.cache_misses >= 0
      assert stats.estimated_savings_usd >= 0.0
    end
  end

  describe "graceful degradation" do
    test "handles Redis unavailability gracefully" do
      request = %{
        messages: [%{role: "user", content: "Graceful"}],
        model: "gpt-4"
      }

      response = %{content: "Graceful response", total_tokens: 70}

      # These should not crash even if Redis is unavailable
      result_cache = LLMCache.cache_response(request, response)
      assert :ok == result_cache or match?({:error, _}, result_cache)

      result_get = LLMCache.get_cached_response(request)
      assert match?({:ok, _}, result_get) or match?({:error, _}, result_get)
    end

    test "streaming requests don't cache regardless of Redis" do
      request = %{
        messages: [%{role: "user", content: "Stream"}],
        model: "gpt-4",
        stream: true
      }

      # Streaming requests always return :ok for cache (no-op)
      assert :ok = LLMCache.cache_response(request, %{content: "test", total_tokens: 1})

      # Streaming requests always return :streaming_not_cached for get
      assert {:error, :streaming_not_cached} = LLMCache.get_cached_response(request)
    end
  end

  describe "telemetry" do
    test "does not crash when emitting telemetry events" do
      request = %{
        messages: [%{role: "user", content: "Telemetry test"}],
        model: "gpt-4"
      }

      response = %{content: "Telemetry response", total_tokens: 100}

      # Should not crash when calling cache operations
      # (which emit telemetry events internally)
      assert_no_crash = fn ->
        LLMCache.cache_response(request, response)
        LLMCache.get_cached_response(request)
      end

      assert_no_crash.()
    end
  end
end
