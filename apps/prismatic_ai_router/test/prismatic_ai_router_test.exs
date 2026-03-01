defmodule PrismaticAiRouterTest do
  @moduledoc """
  Comprehensive test suite for PrismaticAiRouter facade module.

  Tests cover:
  - Core API functions
  - Request routing
  - Status reporting
  - Analytics generation
  - Error handling
  - Integration scenarios
  """

  use ExUnit.Case, async: true

  alias PrismaticAiRouter

  alias PrismaticAiRouter.{
    AIRouter,
    PerformanceTracker,
    AdaptiveSelector,
    ProviderManager,
    Analytics
  }

  setup do
    # Stop any processes started by the application
    for name <- [AIRouter, PerformanceTracker, AdaptiveSelector, ProviderManager, Analytics] do
      if pid = Process.whereis(name), do: GenServer.stop(pid)
    end

    # Start the application components for testing
    start_supervised!({PerformanceTracker, name: PerformanceTracker})
    start_supervised!({AdaptiveSelector, adaptive_selector_opts()})
    start_supervised!({ProviderManager, provider_manager_opts()})
    start_supervised!({Analytics, analytics_opts()})
    start_supervised!({AIRouter, ai_router_opts()})

    :ok
  end

  describe "route_request/2" do
    test "successfully routes a simple text completion request" do
      request = %{
        type: :text_completion,
        prompt: "Explain quantum computing",
        requirements: %{
          max_tokens: 500,
          complexity: :medium
        }
      }

      assert {:ok, result} = PrismaticAiRouter.route_request(request)
      assert %{provider: _provider, model: _model, response: response} = result
      assert is_binary(response)
    end

    test "routes code generation requests to appropriate models" do
      request = %{
        type: :code_generation,
        prompt: "Generate Elixir GenServer",
        requirements: %{
          language: :elixir,
          complexity: :high
        }
      }

      assert {:ok, result} = PrismaticAiRouter.route_request(request)
      assert %{provider: _provider, model: model} = result

      # Should select a model with strong code capabilities
      assert String.contains?(model, "code") or String.contains?(model, "coder")
    end

    test "applies custom strategy when specified" do
      request = %{
        type: :analysis,
        prompt: "Analyze this data",
        data: [1, 2, 3, 4, 5]
      }

      opts = [strategy: :cost_optimized]

      assert {:ok, result} = PrismaticAiRouter.route_request(request, opts)
      assert %{strategy_used: :cost_optimized} = result
    end

    test "handles invalid request format gracefully" do
      invalid_request = %{invalid: :format}

      assert {:error, reason} = PrismaticAiRouter.route_request(invalid_request)
      assert reason =~ "Invalid request format"
    end

    test "respects timeout constraints" do
      request = %{
        type: :text_completion,
        prompt: "Short response"
      }

      opts = [timeout: 1000]

      assert {:ok, _result} = PrismaticAiRouter.route_request(request, opts)
    end
  end

  describe "get_status/0" do
    test "returns comprehensive system status" do
      assert {:ok, status} = PrismaticAiRouter.get_status()

      assert %{
               providers: providers,
               performance: performance,
               adaptive_selector: selector,
               system_health: health
             } = status

      assert is_list(providers)
      assert is_map(performance)
      assert is_map(selector)
      assert health in [:healthy, :degraded, :unhealthy]
    end

    test "includes provider health information" do
      {:ok, status} = PrismaticAiRouter.get_status()

      assert %{providers: providers} = status

      for provider <- providers do
        assert %{
                 name: _name,
                 status: _status,
                 latency: _latency,
                 success_rate: _rate
               } = provider
      end
    end
  end

  describe "get_analytics/1" do
    test "generates analytics for specified time range" do
      time_range = %{
        start_time: System.system_time(:millisecond) - 3600_000,
        end_time: System.system_time(:millisecond)
      }

      assert {:ok, analytics} = PrismaticAiRouter.get_analytics(time_range: time_range)

      assert %{
               summary: summary,
               performance: performance,
               cost_analysis: cost
             } = analytics

      assert is_map(summary)
      assert is_map(performance)
      assert is_map(cost)
    end

    test "supports filtering by provider" do
      filters = %{providers: ["ollama"]}

      assert {:ok, analytics} = PrismaticAiRouter.get_analytics(filters: filters)
      assert %{summary: %{providers_analyzed: providers}} = analytics
      assert "ollama" in providers
    end

    test "handles empty time range gracefully" do
      time_range = %{
        start_time: System.system_time(:millisecond),
        end_time: System.system_time(:millisecond) - 1000
      }

      assert {:ok, analytics} = PrismaticAiRouter.get_analytics(time_range: time_range)
      assert %{summary: %{total_requests: 0}} = analytics
    end
  end

  describe "get_recommendations/1" do
    test "provides model recommendations for task type" do
      task = %{
        type: :code_generation,
        language: :elixir,
        complexity: :medium
      }

      assert {:ok, recommendations} = PrismaticAiRouter.get_recommendations(task)

      assert %{
               primary: primary,
               alternatives: alternatives,
               reasoning: reasoning
             } = recommendations

      assert is_map(primary)
      assert is_list(alternatives)
      assert is_binary(reasoning)
    end

    test "considers current system load in recommendations" do
      high_load_task = %{
        type: :analysis,
        priority: :low
      }

      assert {:ok, recommendations} = PrismaticAiRouter.get_recommendations(high_load_task)
      assert %{load_considered: true} = recommendations
    end
  end

  describe "integration scenarios" do
    test "handles concurrent requests efficiently" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            request = %{
              type: :text_completion,
              prompt: "Request #{i}",
              id: i
            }

            PrismaticAiRouter.route_request(request)
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All requests should succeed
      for result <- results do
        assert {:ok, _response} = result
      end

      # Verify performance tracking recorded all requests
      {:ok, status} = PrismaticAiRouter.get_status()
      assert %{performance: %{total_requests: total}} = status
      assert total >= 10
    end

    test "gracefully handles provider failures" do
      # Simulate provider failure by configuring invalid provider
      request = %{
        type: :text_completion,
        prompt: "Test request",
        provider_override: "invalid_provider"
      }

      # Should fallback to working provider
      assert {:ok, result} = PrismaticAiRouter.route_request(request)
      assert %{fallback_used: true} = result
    end
  end

  # Helper functions for test setup

  defp ai_router_opts do
    [
      name: AIRouter,
      default_strategy: :balanced,
      adaptive_learning: true,
      performance_tracking: true,
      providers: test_providers()
    ]
  end

  defp adaptive_selector_opts do
    [
      name: AdaptiveSelector,
      learning_algorithms: [:multi_armed_bandit],
      exploration_rate: 0.1
    ]
  end

  defp provider_manager_opts do
    [
      name: ProviderManager,
      providers: test_providers(),
      health_check_interval_ms: 30_000
    ]
  end

  defp analytics_opts do
    [
      name: Analytics,
      report_generation_interval_ms: 60_000
    ]
  end

  defp test_providers do
    [
      ollama: [
        base_url: "http://localhost:11434",
        models: ["qwen3-coder", "deepseek-coder"]
      ],
      anthropic: [
        api_key: "test_key",
        models: ["claude-3-opus", "claude-3-haiku"]
      ]
    ]
  end
end
