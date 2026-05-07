# credo:disable-for-this-file Credo.Check.Refactor.UnlessWithElse
# Why: Test stylistic — unless+else preserves original test logic structure.
defmodule Prismatic.Embeddings.ClientTest do
  use ExUnit.Case, async: true

  alias Prismatic.Embeddings.Cache
  alias Prismatic.Embeddings.Client

  setup do
    # Start required services
    case GenServer.whereis(Cache) do
      nil -> start_supervised!(Cache)
      _pid -> :ok
    end

    case GenServer.whereis(Client) do
      nil -> start_supervised!(Client)
      _pid -> :ok
    end

    # Clear cache before each test
    Cache.clear()

    :ok
  end

  describe "embed/2 - single text embedding" do
    @tag :integration
    @tag timeout: 30_000
    test "generates embedding for simple text with OpenAI" do
      # Skip if OpenAI API key not configured
      unless api_key_configured?(:openai) do
        IO.puts("Skipping OpenAI test - API key not configured")
        :ok
      else
        text = "semantic search query"

        assert {:ok, embedding} = Client.embed(text, provider: :openai)
        assert is_list(embedding)
        assert embedding != []
        assert Enum.all?(embedding, &is_float/1)

        # OpenAI text-embedding-3-small should return 384 dimensions (or configured)
        expected_dim = get_embedding_dim(:openai)
        assert length(embedding) == expected_dim
      end
    end

    @tag :integration
    @tag timeout: 30_000
    test "generates embedding for complex text" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = """
        This is a complex multi-line text with various
        characteristics: numbers (123, 456), symbols (!@#$%),
        and Unicode characters (Čeština, 日本語).
        """

        assert {:ok, embedding} = Client.embed(text, provider: :openai)
        assert is_list(embedding)
        assert embedding != []
      end
    end

    test "uses cache on second call" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = "cacheable query"

        # First call - cache miss
        assert {:ok, embedding1} = Client.embed(text, provider: :openai)

        # Get initial stats
        stats_before = Cache.stats()

        # Second call - should hit cache
        assert {:ok, embedding2} = Client.embed(text, provider: :openai)

        # Get stats after
        stats_after = Cache.stats()

        # Embeddings should be identical
        assert embedding1 == embedding2

        # Cache hits should increase
        assert stats_after.hits > stats_before.hits
      end
    end

    test "bypasses cache when cache: false" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = "no cache query"

        # Pre-populate cache
        assert {:ok, cached_embedding} = Client.embed(text, provider: :openai)

        # Now generate with different provider/config bypassing cache
        # This should call API again, not use cache
        assert {:ok, _fresh_embedding} = Client.embed(text, provider: :openai, cache: false)

        # Verify cache wasn't used by checking it still has the old value
        assert {:ok, retrieved} = Cache.get(text)
        assert retrieved == cached_embedding
      end
    end

    test "handles timeout gracefully" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = "timeout test"

        # Set very short timeout to force timeout
        result = Client.embed(text, provider: :openai, timeout: 1)

        # Should return error
        assert {:error, _reason} = result
      end
    end

    @tag :integration
    test "handles REST embedder provider" do
      # Only run if REST embedder is available
      unless rest_embedder_available?() do
        IO.puts("Skipping REST embedder test - service not available")
        :ok
      else
        text = "rest embedder test"

        assert {:ok, embedding} = Client.embed(text, provider: :rest_embedder)
        assert is_list(embedding)
        assert embedding != []
      end
    end
  end

  describe "embed_batch/2 - batch embedding generation" do
    @tag :integration
    @tag timeout: 30_000
    test "generates embeddings for multiple texts" do
      unless api_key_configured?(:openai) do
        :ok
      else
        texts = [
          "First query about databases",
          "Second query about machine learning",
          "Third query about web development"
        ]

        assert {:ok, embeddings} = Client.embed_batch(texts, provider: :openai)
        assert is_list(embeddings)
        assert length(embeddings) == 3

        # Each embedding should be a list of floats
        Enum.each(embeddings, fn embedding ->
          assert is_list(embedding)
          assert embedding != []
          assert Enum.all?(embedding, &is_float/1)
        end)

        # All embeddings should have same dimensions
        dimensions = embeddings |> Enum.map(&length/1) |> Enum.uniq()
        assert length(dimensions) == 1
      end
    end

    @tag :integration
    @tag timeout: 30_000
    test "uses cache for previously seen texts in batch" do
      unless api_key_configured?(:openai) do
        :ok
      else
        texts = [
          "cached text 1",
          "cached text 2",
          "new text 3"
        ]

        # Pre-cache first two texts
        {:ok, _} = Client.embed(Enum.at(texts, 0), provider: :openai)
        {:ok, _} = Client.embed(Enum.at(texts, 1), provider: :openai)

        stats_before = Cache.stats()

        # Batch process all three
        assert {:ok, embeddings} = Client.embed_batch(texts, provider: :openai)

        stats_after = Cache.stats()

        # Should have 3 embeddings
        assert length(embeddings) == 3

        # Cache hits should increase (at least 2 for cached texts)
        assert stats_after.hits >= stats_before.hits + 2
      end
    end

    @tag :integration
    @tag timeout: 30_000
    test "handles empty batch" do
      unless api_key_configured?(:openai) do
        :ok
      else
        assert {:ok, embeddings} = Client.embed_batch([], provider: :openai)
        assert embeddings == []
      end
    end

    @tag :integration
    @tag timeout: 30_000
    test "handles single-element batch" do
      unless api_key_configured?(:openai) do
        :ok
      else
        texts = ["single query"]

        assert {:ok, embeddings} = Client.embed_batch(texts, provider: :openai)
        assert length(embeddings) == 1
        assert is_list(hd(embeddings))
      end
    end

    @tag :integration
    @tag timeout: 60_000
    test "handles large batch efficiently" do
      unless api_key_configured?(:openai) do
        :ok
      else
        # Generate 20 unique texts
        texts = for i <- 1..20, do: "Batch query number #{i} with unique content"

        start_time = System.monotonic_time(:millisecond)
        assert {:ok, embeddings} = Client.embed_batch(texts, provider: :openai)
        duration = System.monotonic_time(:millisecond) - start_time

        assert length(embeddings) == 20

        # Batch should be faster than individual calls
        # (though this is hard to test without actual comparison)
        IO.puts("Batch of 20 completed in #{duration}ms")

        # All embeddings should be valid
        Enum.each(embeddings, fn embedding ->
          assert is_list(embedding)
          assert embedding != []
        end)
      end
    end

    @tag :integration
    test "bypasses cache when cache: false in batch" do
      unless api_key_configured?(:openai) do
        :ok
      else
        texts = ["batch no cache 1", "batch no cache 2"]

        # Generate with cache disabled
        assert {:ok, embeddings} = Client.embed_batch(texts, provider: :openai, cache: false)
        assert length(embeddings) == 2

        # Verify nothing was cached
        stats = Cache.stats()
        # Stats might have writes from other tests, but these specific texts shouldn't be cached
        assert {:error, :not_found} = Cache.get("batch no cache 1")
        assert {:error, :not_found} = Cache.get("batch no cache 2")
      end
    end
  end

  describe "circuit_breaker_state/0" do
    test "returns circuit breaker state" do
      state = Client.circuit_breaker_state()
      assert state in [:closed, :open, :half_open]
    end

    test "initial state is closed" do
      # After fresh start, circuit should be closed
      Client.reset_circuit_breaker()
      assert Client.circuit_breaker_state() == :closed
    end
  end

  describe "reset_circuit_breaker/0" do
    test "resets circuit breaker successfully" do
      assert :ok = Client.reset_circuit_breaker()
      assert Client.circuit_breaker_state() == :closed
    end
  end

  describe "error handling" do
    test "handles invalid provider" do
      text = "error test"

      assert {:error, :unsupported_provider} = Client.embed(text, provider: :invalid_provider)
    end

    test "handles empty string" do
      unless api_key_configured?(:openai) do
        :ok
      else
        assert {:ok, embedding} = Client.embed("", provider: :openai)
        assert is_list(embedding)
      end
    end

    test "handles very long text" do
      unless api_key_configured?(:openai) do
        :ok
      else
        # ~2500 chars
        long_text = String.duplicate("word ", 500)

        assert {:ok, embedding} = Client.embed(long_text, provider: :openai)
        assert is_list(embedding)
        assert embedding != []
      end
    end

    test "handles unicode text correctly" do
      unless api_key_configured?(:openai) do
        :ok
      else
        unicode_text = "Čeština 日本語 العربية Русский"

        assert {:ok, embedding} = Client.embed(unicode_text, provider: :openai)
        assert is_list(embedding)
        assert embedding != []
      end
    end

    test "handles special characters" do
      unless api_key_configured?(:openai) do
        :ok
      else
        special_text = "Test with symbols: !@#$%^&*(){}[]<>?/\\|"

        assert {:ok, embedding} = Client.embed(special_text, provider: :openai)
        assert is_list(embedding)
      end
    end
  end

  describe "telemetry events" do
    test "emits telemetry on successful generation" do
      unless api_key_configured?(:openai) do
        :ok
      else
        # Attach telemetry handler
        ref = make_ref()
        test_pid = self()

        :telemetry.attach(
          "test-embeddings-success-#{inspect(ref)}",
          [:prismatic, :embeddings, :generation_success],
          fn _event, measurements, _metadata, _config ->
            send(test_pid, {:telemetry, :generation_success, measurements})
          end,
          nil
        )

        text = "telemetry test"
        assert {:ok, _embedding} = Client.embed(text, provider: :openai, cache: false)

        # Wait for telemetry event
        assert_receive {:telemetry, :generation_success, measurements}, 5_000

        assert is_integer(measurements.duration_ms)
        assert measurements.duration_ms > 0
        assert is_integer(measurements.text_length)
        assert measurements.text_length == String.length(text)

        :telemetry.detach("test-embeddings-success-#{inspect(ref)}")
      end
    end

    test "emits telemetry on cache hit" do
      unless api_key_configured?(:openai) do
        :ok
      else
        ref = make_ref()
        test_pid = self()

        :telemetry.attach(
          "test-cache-hit-#{inspect(ref)}",
          [:prismatic, :embeddings, :cache, :cache_hit],
          fn _event, measurements, _metadata, _config ->
            send(test_pid, {:telemetry, :cache_hit, measurements})
          end,
          nil
        )

        text = "cache telemetry test"

        # Generate once (cache miss)
        {:ok, _} = Client.embed(text, provider: :openai)

        # Second call should hit cache
        {:ok, _} = Client.embed(text, provider: :openai)

        # Wait for cache hit telemetry
        assert_receive {:telemetry, :cache_hit, _measurements}, 1_000

        :telemetry.detach("test-cache-hit-#{inspect(ref)}")
      end
    end
  end

  describe "integration with different text types" do
    @tag :integration
    @tag timeout: 30_000
    test "handles technical documentation text" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = """
        The GenServer behavior provides a standardized way to implement
        server processes in Elixir. It handles synchronous and asynchronous
        calls, maintains state, and provides robust error handling through
        supervision trees.
        """

        assert {:ok, embedding} = Client.embed(text, provider: :openai)
        assert is_list(embedding)
        assert embedding != []
      end
    end

    @tag :integration
    @tag timeout: 30_000
    test "handles code snippet text" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = """
        defmodule Example do
          def hello(name) do
            "Hello, \#{name}!"
          end
        end
        """

        assert {:ok, embedding} = Client.embed(text, provider: :openai)
        assert is_list(embedding)
      end
    end

    @tag :integration
    @tag timeout: 30_000
    test "handles natural language query" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = "How do I optimize database queries in Phoenix applications?"

        assert {:ok, embedding} = Client.embed(text, provider: :openai)
        assert is_list(embedding)
        assert embedding != []
      end
    end

    @tag :integration
    @tag timeout: 30_000
    test "handles mixed content" do
      unless api_key_configured?(:openai) do
        :ok
      else
        text = "User query: What is 2+2? Answer: 4. Code: `def add(a, b), do: a + b`"

        assert {:ok, embedding} = Client.embed(text, provider: :openai)
        assert is_list(embedding)
      end
    end
  end

  # Helper Functions

  defp api_key_configured?(provider) do
    config = Application.get_env(:prismatic, Prismatic.Embeddings, %{})
    providers = config[:providers] || %{}

    case Map.get(providers, provider) do
      nil ->
        false

      provider_config ->
        api_key = provider_config[:api_key]
        api_key != nil && api_key != "" && !String.starts_with?(api_key, "your_")
    end
  end

  defp rest_embedder_available? do
    config = Application.get_env(:prismatic, Prismatic.Embeddings, %{})
    providers = config[:providers] || %{}
    rest_config = Map.get(providers, :rest_embedder, %{})
    base_url = rest_config[:base_url] || "http://localhost:8080"

    case Req.get("#{base_url}/health", receive_timeout: 2_000) do
      {:ok, %{status: 200}} -> true
      _ -> false
    end
  end

  defp get_embedding_dim(provider) do
    config = Application.get_env(:prismatic, Prismatic.Embeddings, %{})
    providers = config[:providers] || %{}
    provider_config = Map.get(providers, provider, %{})
    provider_config[:dimensions] || 384
  end
end
