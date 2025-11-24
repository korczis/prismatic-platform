defmodule PrismaticWeb.Redis.LLMCacheTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.Redis.LLMCache

  @moduletag :redis

  setup do
    # Clear LLM cache and stats before each test
    LLMCache.clear_all()
    LLMCache.reset_stats()
    :ok
  end

  describe "get_or_compute/1" do
    test "cache miss calls compute function" do
      compute_called = ref = make_ref()

      {:ok, result} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "What is Elixir?",
          compute_fn: fn ->
            send(self(), {compute_called, :called})
            "Elixir is a functional programming language"
          end
        )

      assert result == "Elixir is a functional programming language"
      assert_received {^compute_called, :called}
    end

    test "cache hit does not call compute function" do
      prompt = "What is Elixir? #{:rand.uniform(10_000)}"
      response = "Elixir is a functional programming language"

      # First call - cache miss
      {:ok, ^response} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: prompt,
          compute_fn: fn -> response end
        )

      # Second call - cache hit (should not call compute_fn)
      compute_called = ref = make_ref()

      {:ok, result} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: prompt,
          compute_fn: fn ->
            send(self(), {compute_called, :should_not_be_called})
            "different response"
          end
        )

      assert result == response
      refute_received {^compute_called, :should_not_be_called}
    end

    test "different prompts generate different cache keys" do
      response1 = "Response 1"
      response2 = "Response 2"

      {:ok, ^response1} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 1",
          compute_fn: fn -> response1 end
        )

      {:ok, ^response2} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 2",
          compute_fn: fn -> response2 end
        )
    end

    test "different models generate different cache keys" do
      response1 = "Response from Sonnet"
      response2 = "Response from Opus"

      {:ok, ^response1} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Same prompt",
          compute_fn: fn -> response1 end
        )

      {:ok, ^response2} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-opus-20240229",
          prompt: "Same prompt",
          compute_fn: fn -> response2 end
        )
    end

    test "different providers generate different cache keys" do
      response1 = "Response from Anthropic"
      response2 = "Response from OpenAI"

      {:ok, ^response1} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Same prompt",
          compute_fn: fn -> response1 end
        )

      {:ok, ^response2} =
        LLMCache.get_or_compute(
          provider: "openai",
          model: "gpt-4",
          prompt: "Same prompt",
          compute_fn: fn -> response2 end
        )
    end

    test "system_prompt affects cache key" do
      response1 = "Friendly response"
      response2 = "Professional response"

      {:ok, ^response1} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Hello",
          system_prompt: "You are a friendly assistant",
          compute_fn: fn -> response1 end
        )

      {:ok, ^response2} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Hello",
          system_prompt: "You are a professional assistant",
          compute_fn: fn -> response2 end
        )
    end

    test "temperature affects cache key" do
      response1 = "Creative response"
      response2 = "Deterministic response"

      {:ok, ^response1} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Tell me a story",
          temperature: 1.0,
          compute_fn: fn -> response1 end
        )

      {:ok, ^response2} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Tell me a story",
          temperature: 0.0,
          compute_fn: fn -> response2 end
        )
    end

    test "caching can be disabled" do
      compute_count = :counters.new(1, [])

      compute_fn = fn ->
        :counters.add(compute_count, 1, 1)
        "Response"
      end

      # Call 3 times with caching disabled
      {:ok, "Response"} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test prompt",
          compute_fn: compute_fn,
          cache_enabled: false
        )

      {:ok, "Response"} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test prompt",
          compute_fn: compute_fn,
          cache_enabled: false
        )

      {:ok, "Response"} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test prompt",
          compute_fn: compute_fn,
          cache_enabled: false
        )

      # Should have called compute 3 times
      assert :counters.get(compute_count, 1) == 3
    end

    test "stores complex response structures" do
      complex_response = %{
        content: "This is the response",
        metadata: %{
          model: "claude-3-5-sonnet-20241022",
          tokens: %{input: 100, output: 200},
          finish_reason: "stop"
        },
        usage: {:ok, 300}
      }

      {:ok, ^complex_response} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Complex test",
          compute_fn: fn -> complex_response end
        )

      # Verify cached correctly
      {:ok, cached} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Complex test",
          compute_fn: fn -> %{should: "not be called"} end
        )

      assert cached == complex_response
    end
  end

  describe "invalidate/1" do
    test "invalidates specific cached entry" do
      response = "This will be invalidated"

      {:ok, ^response} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test prompt",
          compute_fn: fn -> response end
        )

      # Invalidate
      :ok =
        LLMCache.invalidate(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test prompt"
        )

      # Should compute again
      compute_called = ref = make_ref()

      {:ok, _result} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test prompt",
          compute_fn: fn ->
            send(self(), {compute_called, :called})
            "New response"
          end
        )

      assert_received {^compute_called, :called}
    end

    test "invalidate handles non-existent keys gracefully" do
      assert :ok =
               LLMCache.invalidate(
                 provider: "anthropic",
                 model: "claude-3-5-sonnet-20241022",
                 prompt: "Never cached"
               )
    end
  end

  describe "invalidate_model/2" do
    test "invalidates all entries for a model" do
      # Cache multiple entries for same model
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 1",
          compute_fn: fn -> "Response 1" end
        )

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 2",
          compute_fn: fn -> "Response 2" end
        )

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-opus-20240229",
          prompt: "Prompt 3",
          compute_fn: fn -> "Response 3" end
        )

      # Invalidate Sonnet model
      :ok = LLMCache.invalidate_model("anthropic", "claude-3-5-sonnet-20241022")

      # Sonnet entries should be invalidated
      compute_count = :counters.new(1, [])

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 1",
          compute_fn: fn ->
            :counters.add(compute_count, 1, 1)
            "Response 1"
          end
        )

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 2",
          compute_fn: fn ->
            :counters.add(compute_count, 1, 1)
            "Response 2"
          end
        )

      # Both should recompute
      assert :counters.get(compute_count, 1) == 2

      # Opus entry should still be cached
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-opus-20240229",
          prompt: "Prompt 3",
          compute_fn: fn ->
            :counters.add(compute_count, 1, 1)
            "Response 3"
          end
        )

      # Should not increment (cached)
      assert :counters.get(compute_count, 1) == 2
    end
  end

  describe "invalidate_provider/1" do
    test "invalidates all entries for a provider" do
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Anthropic prompt",
          compute_fn: fn -> "Anthropic response" end
        )

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "openai",
          model: "gpt-4",
          prompt: "OpenAI prompt",
          compute_fn: fn -> "OpenAI response" end
        )

      # Invalidate Anthropic
      :ok = LLMCache.invalidate_provider("anthropic")

      # Anthropic should recompute
      compute_called = ref = make_ref()

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Anthropic prompt",
          compute_fn: fn ->
            send(self(), {compute_called, :anthropic})
            "New response"
          end
        )

      assert_received {^compute_called, :anthropic}

      # OpenAI should still be cached
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "openai",
          model: "gpt-4",
          prompt: "OpenAI prompt",
          compute_fn: fn ->
            send(self(), {compute_called, :openai})
            "Different response"
          end
        )

      refute_received {^compute_called, :openai}
    end
  end

  describe "clear_all/0" do
    test "clears all LLM cache entries" do
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 1",
          compute_fn: fn -> "Response 1" end
        )

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "openai",
          model: "gpt-4",
          prompt: "Prompt 2",
          compute_fn: fn -> "Response 2" end
        )

      :ok = LLMCache.clear_all()

      # Both should recompute
      compute_count = :counters.new(1, [])

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Prompt 1",
          compute_fn: fn ->
            :counters.add(compute_count, 1, 1)
            "Response 1"
          end
        )

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "openai",
          model: "gpt-4",
          prompt: "Prompt 2",
          compute_fn: fn ->
            :counters.add(compute_count, 1, 1)
            "Response 2"
          end
        )

      assert :counters.get(compute_count, 1) == 2
    end
  end

  describe "stats/0" do
    test "tracks cache hits and misses" do
      # Initial stats
      stats = LLMCache.stats()
      assert stats.total_requests == 0
      assert stats.cache_hits == 0
      assert stats.cache_misses == 0

      # Cache miss
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "First call",
          compute_fn: fn -> "Response" end
        )

      stats = LLMCache.stats()
      assert stats.total_requests == 1
      assert stats.cache_hits == 0
      assert stats.cache_misses == 1
      assert stats.hit_rate == 0.0

      # Cache hit
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "First call",
          compute_fn: fn -> "Response" end
        )

      stats = LLMCache.stats()
      assert stats.total_requests == 2
      assert stats.cache_hits == 1
      assert stats.cache_misses == 1
      assert stats.hit_rate == 0.5

      # Another cache hit
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "First call",
          compute_fn: fn -> "Response" end
        )

      stats = LLMCache.stats()
      assert stats.total_requests == 3
      assert stats.cache_hits == 2
      assert stats.cache_misses == 1
      assert_in_delta stats.hit_rate, 0.667, 0.01
    end

    test "estimates cost savings" do
      # 10 cache misses
      for i <- 1..10 do
        {:ok, _} =
          LLMCache.get_or_compute(
            provider: "anthropic",
            model: "claude-3-5-sonnet-20241022",
            prompt: "Prompt #{i}",
            compute_fn: fn -> "Response #{i}" end
          )
      end

      # 90 cache hits (same prompts)
      for i <- 1..10 do
        for _ <- 1..9 do
          {:ok, _} =
            LLMCache.get_or_compute(
              provider: "anthropic",
              model: "claude-3-5-sonnet-20241022",
              prompt: "Prompt #{i}",
              compute_fn: fn -> "Response #{i}" end
            )
        end
      end

      stats = LLMCache.stats()
      assert stats.total_requests == 100
      assert stats.cache_hits == 90
      assert stats.cache_misses == 10
      assert stats.hit_rate == 0.9

      # 90 hits × $0.015 per hit = $1.35 savings
      assert_in_delta stats.estimated_savings_usd, 1.35, 0.01
    end
  end

  describe "reset_stats/0" do
    test "resets all statistics" do
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test",
          compute_fn: fn -> "Response" end
        )

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Test",
          compute_fn: fn -> "Response" end
        )

      stats = LLMCache.stats()
      assert stats.total_requests > 0

      :ok = LLMCache.reset_stats()

      stats = LLMCache.stats()
      assert stats.total_requests == 0
      assert stats.cache_hits == 0
      assert stats.cache_misses == 0
      assert stats.hit_rate == 0.0
    end
  end

  describe "TTL and expiration" do
    test "cached entries expire after TTL" do
      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Expires soon",
          compute_fn: fn -> "Original response" end,
          ttl: 1
        )

      # Wait for expiration
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Should recompute
      compute_called = ref = make_ref()

      {:ok, _} =
        LLMCache.get_or_compute(
          provider: "anthropic",
          model: "claude-3-5-sonnet-20241022",
          prompt: "Expires soon",
          compute_fn: fn ->
            send(self(), {compute_called, :recomputed})
            "New response"
          end,
          ttl: 1
        )

      assert_received {^compute_called, :recomputed}
    end
  end
end
