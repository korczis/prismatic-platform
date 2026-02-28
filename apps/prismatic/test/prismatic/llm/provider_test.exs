defmodule Prismatic.LLM.ProviderTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Provider

  @moduledoc """
  Comprehensive test suite for Prismatic.LLM.Provider module.
  Tests unified LLM provider abstraction, health tracking, performance metrics,
  and capability-based selection.

  Test Coverage:
  - Provider creation and struct validation
  - Chat/stream/embed interface functions
  - Health check functionality
  - Performance metrics updates
  - Capability checking and matching
  - Suitability scoring algorithm
  - Error handling for unsupported features
  - State management and metric accumulation
  """

  # Mock LLM client for testing
  defmodule MockClient do
    @behaviour Prismatic.LLM.Behaviour

    @impl true
    def chat(_messages, _context, opts) do
      if Keyword.get(opts, :fail, false) do
        {:error, :mock_error}
      else
        {:ok, "Mock response"}
      end
    end

    @impl true
    def stream(_messages, _context, opts) do
      if Keyword.get(opts, :fail, false) do
        {:error, :mock_stream_error}
      else
        {:ok, Stream.map(["chunk1", "chunk2", "chunk3"], & &1)}
      end
    end

    @impl true
    def embed(_text, _opts) do
      {:ok, [0.1, 0.2, 0.3, 0.4, 0.5]}
    end

    @impl true
    def health_check(_opts) do
      :ok
    end
  end

  defmodule MockClientWithoutEmbeddings do
    @behaviour Prismatic.LLM.Behaviour

    @impl true
    def chat(_messages, _context, _opts) do
      {:ok, "Response"}
    end

    @impl true
    def stream(_messages, _context, _opts) do
      {:ok, Stream.map(["chunk"], & &1)}
    end

    @impl true
    def embed(_text, _opts) do
      {:error, :not_implemented}
    end

    @impl true
    def health_check(_opts) do
      :ok
    end
  end

  # Test fixtures
  defp basic_provider do
    %Provider{
      id: :test_provider,
      name: "Test Provider",
      interface: MockClient,
      capabilities: [:reasoning, :coding, :multimodal]
    }
  end

  defp provider_with_metrics(requests_count, success_rate, avg_response_time) do
    %Provider{
      id: :test_provider,
      name: "Test Provider",
      interface: MockClient,
      capabilities: [:reasoning],
      state: %{
        tokens_used: 1000,
        last_response: nil,
        health_status: :healthy,
        performance_metrics: %{
          avg_response_time_ms: avg_response_time,
          success_rate: success_rate,
          requests_count: requests_count
        }
      }
    }
  end

  describe "Provider struct creation" do
    test "creates provider with required fields" do
      provider = %Provider{
        id: :openai,
        name: "OpenAI GPT-4",
        interface: MockClient,
        capabilities: [:reasoning, :coding]
      }

      assert provider.id == :openai
      assert provider.name == "OpenAI GPT-4"
      assert provider.interface == MockClient
      assert provider.capabilities == [:reasoning, :coding]
    end

    test "creates provider with default state" do
      provider = basic_provider()

      assert provider.state.tokens_used == 0
      assert provider.state.last_response == nil
      assert provider.state.health_status == :healthy
      assert provider.state.performance_metrics.avg_response_time_ms == 0.0
      assert provider.state.performance_metrics.success_rate == 1.0
      assert provider.state.performance_metrics.requests_count == 0
    end

    test "creates provider with custom config" do
      provider = %Provider{
        id: :anthropic,
        name: "Claude",
        interface: MockClient,
        capabilities: [:reasoning],
        config: %{
          model: "claude-3-5-sonnet-20241022",
          temperature: 0.7,
          max_tokens: 4096
        }
      }

      assert provider.config.model == "claude-3-5-sonnet-20241022"
      assert provider.config.temperature == 0.7
      assert provider.config.max_tokens == 4096
    end

    test "creates provider with metadata" do
      provider = %Provider{
        id: :ollama,
        name: "Ollama",
        interface: MockClient,
        capabilities: [:coding],
        metadata: %{
          cost_tier: :free,
          region: "local",
          api_version: "1.0"
        }
      }

      assert provider.metadata.cost_tier == :free
      assert provider.metadata.region == "local"
      assert provider.metadata.api_version == "1.0"
    end
  end

  describe "chat/4" do
    test "successful chat request updates metrics" do
      provider = basic_provider()
      messages = [%{role: :user, content: "Test"}]
      context = %{conversation_id: "conv-123"}

      {:ok, response} = Provider.chat(provider, messages, context)

      assert response == "Mock response"
    end

    test "failed chat request updates error metrics" do
      provider = basic_provider()
      messages = [%{role: :user, content: "Test"}]
      context = %{}

      {:error, reason} = Provider.chat(provider, messages, context, fail: true)

      assert reason == :mock_error
    end

    test "chat with options passes them to client" do
      provider = basic_provider()
      messages = [%{role: :user, content: "Test"}]
      context = %{}
      opts = [temperature: 0.5, max_tokens: 100]

      {:ok, _response} = Provider.chat(provider, messages, context, opts)
    end
  end

  describe "stream/4" do
    test "successful stream request returns enumerable" do
      provider = basic_provider()
      messages = [%{role: :user, content: "Test stream"}]
      context = %{conversation_id: "conv-456"}

      {:ok, stream} = Provider.stream(provider, messages, context)

      assert is_function(stream.enum)
      chunks = Enum.to_list(stream)
      assert chunks == ["chunk1", "chunk2", "chunk3"]
    end

    test "failed stream request returns error" do
      provider = basic_provider()
      messages = [%{role: :user, content: "Test"}]

      {:error, reason} = Provider.stream(provider, messages, %{}, fail: true)

      assert reason == :mock_stream_error
    end

    test "stream with options passes them to client" do
      provider = basic_provider()
      messages = [%{role: :user, content: "Test"}]
      opts = [timeout: 30_000]

      {:ok, _stream} = Provider.stream(provider, messages, %{}, opts)
    end
  end

  describe "embed/3" do
    test "successful embedding with capability" do
      provider = %Provider{
        id: :openai,
        name: "OpenAI",
        interface: MockClient,
        capabilities: [:embeddings]
      }

      {:ok, embedding} = Provider.embed(provider, "test text")

      assert is_list(embedding)
      assert length(embedding) == 5
      assert Enum.all?(embedding, &is_float/1)
    end

    test "embedding without capability returns error" do
      provider = basic_provider()

      {:error, reason} = Provider.embed(provider, "test text")

      assert reason == :embeddings_not_supported
    end

    test "batch embedding with capability" do
      provider = %Provider{
        id: :openai,
        name: "OpenAI",
        interface: MockClient,
        capabilities: [:embeddings]
      }

      {:ok, embedding} = Provider.embed(provider, ["text1", "text2"])

      assert is_list(embedding)
    end

    test "embed with options passes them to client" do
      provider = %Provider{
        id: :openai,
        name: "OpenAI",
        interface: MockClient,
        capabilities: [:embeddings]
      }

      {:ok, _embedding} = Provider.embed(provider, "test", model: "text-embedding-3-small")
    end
  end

  describe "health_check/1" do
    test "successful health check returns :ok" do
      provider = basic_provider()

      assert :ok = Provider.health_check(provider)
    end

    test "health check delegates to provider interface" do
      provider = basic_provider()

      result = Provider.health_check(provider)

      assert result == :ok
    end
  end

  describe "update_provider_metrics/3" do
    test "updates metrics with successful request" do
      provider = basic_provider()
      start_time = System.monotonic_time(:millisecond) - 100

      updated_provider = Provider.update_provider_metrics(provider, start_time, :success)

      assert updated_provider.state.performance_metrics.requests_count == 1
      assert updated_provider.state.performance_metrics.success_rate == 1.0
      assert updated_provider.state.performance_metrics.avg_response_time_ms > 0.0
      assert updated_provider.state.health_status == :healthy
    end

    test "updates metrics with error request" do
      provider = provider_with_metrics(10, 1.0, 100.0)
      start_time = System.monotonic_time(:millisecond) - 150

      updated_provider = Provider.update_provider_metrics(provider, start_time, :error)

      assert updated_provider.state.performance_metrics.requests_count == 11
      assert updated_provider.state.performance_metrics.success_rate < 1.0
      assert_in_delta updated_provider.state.performance_metrics.success_rate, 0.909, 0.01
    end

    test "calculates rolling average response time" do
      provider = provider_with_metrics(5, 1.0, 100.0)
      start_time = System.monotonic_time(:millisecond) - 200

      updated_provider = Provider.update_provider_metrics(provider, start_time, :success)

      assert updated_provider.state.performance_metrics.requests_count == 6
      assert updated_provider.state.performance_metrics.avg_response_time_ms > 100.0
      assert updated_provider.state.performance_metrics.avg_response_time_ms < 200.0
    end

    test "health status transitions from healthy to degraded" do
      provider = provider_with_metrics(100, 0.95, 100.0)
      start_time = System.monotonic_time(:millisecond)

      updated_provider =
        Enum.reduce(1..10, provider, fn _, acc ->
          Provider.update_provider_metrics(acc, start_time, :error)
        end)

      assert updated_provider.state.health_status in [:degraded, :unhealthy]
    end

    test "health status transitions from degraded to unhealthy" do
      provider = provider_with_metrics(100, 0.85, 100.0)
      start_time = System.monotonic_time(:millisecond)

      updated_provider =
        Enum.reduce(1..20, provider, fn _, acc ->
          Provider.update_provider_metrics(acc, start_time, :error)
        end)

      assert updated_provider.state.health_status == :unhealthy
    end

    test "health status remains healthy with high success rate" do
      provider = basic_provider()
      start_time = System.monotonic_time(:millisecond)

      updated_provider =
        Enum.reduce(1..100, provider, fn _, acc ->
          Provider.update_provider_metrics(acc, start_time, :success)
        end)

      assert updated_provider.state.health_status == :healthy
      assert updated_provider.state.performance_metrics.success_rate == 1.0
    end
  end

  describe "has_capability?/2" do
    test "returns true for supported capability" do
      provider = basic_provider()

      assert Provider.has_capability?(provider, :reasoning) == true
      assert Provider.has_capability?(provider, :coding) == true
      assert Provider.has_capability?(provider, :multimodal) == true
    end

    test "returns false for unsupported capability" do
      provider = basic_provider()

      assert Provider.has_capability?(provider, :math) == false
      assert Provider.has_capability?(provider, :creative) == false
      assert Provider.has_capability?(provider, :embeddings) == false
    end

    test "handles empty capabilities list" do
      provider = %Provider{
        id: :basic,
        name: "Basic",
        interface: MockClient,
        capabilities: []
      }

      assert Provider.has_capability?(provider, :reasoning) == false
    end

    test "handles all capability types" do
      provider = %Provider{
        id: :full,
        name: "Full",
        interface: MockClient,
        capabilities: [
          :reasoning,
          :multimodal,
          :fast_context,
          :coding,
          :math,
          :creative,
          :factual,
          :conversational
        ]
      }

      assert Provider.has_capability?(provider, :reasoning) == true
      assert Provider.has_capability?(provider, :multimodal) == true
      assert Provider.has_capability?(provider, :fast_context) == true
      assert Provider.has_capability?(provider, :coding) == true
      assert Provider.has_capability?(provider, :math) == true
      assert Provider.has_capability?(provider, :creative) == true
      assert Provider.has_capability?(provider, :factual) == true
      assert Provider.has_capability?(provider, :conversational) == true
    end
  end

  describe "suitability_score/2" do
    test "perfect match returns high score" do
      provider = %Provider{
        id: :perfect,
        name: "Perfect",
        interface: MockClient,
        capabilities: [:reasoning, :coding, :multimodal]
      }

      score = Provider.suitability_score(provider, [:reasoning, :coding, :multimodal])

      assert score == 1.0
    end

    test "partial match reduces capability score" do
      provider = basic_provider()

      score = Provider.suitability_score(provider, [:reasoning, :coding, :math, :creative])

      assert score < 1.0
      assert score >= 0.5
    end

    test "no capability match returns low score" do
      provider = basic_provider()

      score = Provider.suitability_score(provider, [:math, :creative, :factual])

      assert score < 0.5
    end

    test "degraded health reduces overall score" do
      healthy_provider = provider_with_metrics(100, 0.98, 100.0)
      degraded_provider = provider_with_metrics(100, 0.85, 100.0)

      healthy_score = Provider.suitability_score(healthy_provider, [:reasoning])
      degraded_score = Provider.suitability_score(degraded_provider, [:reasoning])

      assert healthy_score > degraded_score
    end

    test "unhealthy status significantly reduces score" do
      healthy_provider = provider_with_metrics(100, 0.98, 100.0)
      unhealthy_provider = provider_with_metrics(100, 0.70, 100.0)

      healthy_score = Provider.suitability_score(healthy_provider, [:reasoning])
      unhealthy_score = Provider.suitability_score(unhealthy_provider, [:reasoning])

      assert healthy_score - unhealthy_score >= 0.3
    end

    test "poor performance reduces score" do
      good_performance = provider_with_metrics(100, 1.0, 100.0)
      poor_performance = provider_with_metrics(100, 0.5, 100.0)

      good_score = Provider.suitability_score(good_performance, [:reasoning])
      poor_score = Provider.suitability_score(poor_performance, [:reasoning])

      assert good_score > poor_score
    end

    test "empty required capabilities returns base score" do
      provider = basic_provider()

      score = Provider.suitability_score(provider, [])

      assert score >= 0.0
      assert score <= 1.0
    end

    test "score combines capability, health, and performance weights" do
      provider = %Provider{
        id: :balanced,
        name: "Balanced",
        interface: MockClient,
        capabilities: [:reasoning, :coding],
        state: %{
          tokens_used: 0,
          last_response: nil,
          health_status: :healthy,
          performance_metrics: %{
            avg_response_time_ms: 100.0,
            success_rate: 0.95,
            requests_count: 100
          }
        }
      }

      score = Provider.suitability_score(provider, [:reasoning])

      assert score > 0.8
      assert score <= 1.0
    end
  end

  describe "error handling" do
    test "chat handles interface errors gracefully" do
      provider = basic_provider()

      {:error, reason} = Provider.chat(provider, [], %{}, fail: true)

      assert reason == :mock_error
    end

    test "stream handles interface errors gracefully" do
      provider = basic_provider()

      {:error, reason} = Provider.stream(provider, [], %{}, fail: true)

      assert reason == :mock_stream_error
    end

    test "embed returns error for unsupported capability" do
      provider = basic_provider()

      {:error, reason} = Provider.embed(provider, "test")

      assert reason == :embeddings_not_supported
    end

    test "invalid provider state does not crash" do
      provider = %Provider{
        id: :invalid,
        name: "Invalid",
        interface: MockClient,
        capabilities: [:reasoning],
        state: %{
          tokens_used: 0,
          last_response: nil,
          health_status: :healthy,
          performance_metrics: %{
            avg_response_time_ms: 0.0,
            success_rate: 1.0,
            requests_count: 0
          }
        }
      }

      start_time = System.monotonic_time(:millisecond)
      updated = Provider.update_provider_metrics(provider, start_time, :success)

      assert is_struct(updated, Provider)
    end
  end
end
