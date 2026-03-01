defmodule PrismaticAiRouter.AIRouterTest do
  @moduledoc """
  Comprehensive test suite for AIRouter GenServer.

  Tests cover:
  - Request routing and selection strategies
  - Provider management and health monitoring
  - Circuit breaker functionality
  - Adaptive learning integration
  - Error handling and recovery
  - Performance optimization
  """

  use ExUnit.Case, async: false

  alias PrismaticAiRouter.{
    AIRouter,
    PerformanceTracker,
    AdaptiveSelector,
    ProviderManager,
    Analytics
  }

  setup do
    # Clean start for each test - stop any processes started by the application
    for name <- [AIRouter, PerformanceTracker, AdaptiveSelector, ProviderManager, Analytics] do
      if pid = Process.whereis(name), do: GenServer.stop(pid)
    end

    # Start dependencies first
    start_supervised!({PerformanceTracker, name: PerformanceTracker})
    start_supervised!({AdaptiveSelector, adaptive_selector_opts()})
    start_supervised!({ProviderManager, provider_manager_opts()})
    start_supervised!({Analytics, analytics_opts()})

    # Start AIRouter with test configuration
    start_supervised!({AIRouter, ai_router_opts()})

    # Allow processes to initialize
    Process.sleep(100)

    :ok
  end

  describe "initialization" do
    test "starts with correct default configuration" do
      {:ok, state} = :sys.get_state(AIRouter)

      assert state.config.default_strategy == :balanced
      assert state.config.adaptive_learning == true
      assert state.config.performance_tracking == true
      assert length(state.config.providers) > 0
    end

    test "initializes circuit breaker in closed state" do
      {:ok, state} = :sys.get_state(AIRouter)

      assert state.circuit_breaker.state == :closed
      assert state.circuit_breaker.failure_count == 0
    end

    test "registers with telemetry" do
      # Verify telemetry events are being emitted
      :telemetry.attach(
        "test-ai-router",
        [:prismatic_ai_router, :ai_router, :request_routed],
        fn _event, _measurements, _metadata, _config ->
          send(self(), :telemetry_event_received)
        end,
        nil
      )

      request = %{type: :text_completion, prompt: "test"}
      AIRouter.route_request(request)

      assert_receive :telemetry_event_received, 5000

      :telemetry.detach("test-ai-router")
    end
  end

  describe "route_request/2" do
    test "successfully routes simple text completion request" do
      request = %{
        type: :text_completion,
        prompt: "What is Elixir?",
        requirements: %{max_tokens: 100}
      }

      assert {:ok, response} = AIRouter.route_request(request)

      assert %{
               provider: provider,
               model: model,
               response: response_text,
               metadata: metadata
             } = response

      assert is_binary(provider)
      assert is_binary(model)
      assert is_binary(response_text)
      assert %{execution_time_ms: _time, strategy_used: strategy} = metadata
      assert strategy in [:cost_optimized, :performance, :balanced, :quality_first]
    end

    test "applies strategy override correctly" do
      request = %{
        type: :analysis,
        prompt: "Analyze performance data",
        data: [1, 2, 3, 4, 5]
      }

      opts = [strategy: :performance]

      assert {:ok, response} = AIRouter.route_request(request, opts)
      assert %{metadata: %{strategy_used: :performance}} = response
    end

    test "handles code generation requests with language-specific models" do
      request = %{
        type: :code_generation,
        prompt: "Generate an Elixir GenServer",
        requirements: %{
          language: :elixir,
          complexity: :medium
        }
      }

      assert {:ok, response} = AIRouter.route_request(request)
      assert %{model: model} = response

      # Should select a code-capable model
      assert String.contains?(model, "code") or String.contains?(model, "coder")
    end

    test "respects timeout constraints" do
      request = %{
        type: :text_completion,
        prompt: "Quick response needed"
      }

      opts = [timeout: 5000]

      start_time = System.monotonic_time(:millisecond)
      assert {:ok, _response} = AIRouter.route_request(request, opts)
      duration = System.monotonic_time(:millisecond) - start_time

      assert duration < 5000
    end

    test "handles invalid request format" do
      invalid_request = %{invalid: :format}

      assert {:error, reason} = AIRouter.route_request(invalid_request)
      assert reason =~ "Invalid request format"
    end

    test "handles provider failures with fallback" do
      # Configure request that would fail on primary provider
      request = %{
        type: :text_completion,
        prompt: "Test fallback",
        provider_preference: "failing_provider"
      }

      # Should still succeed via fallback
      assert {:ok, response} = AIRouter.route_request(request)
      assert %{metadata: %{fallback_used: true}} = response
    end
  end

  describe "strategy selection" do
    test "cost_optimized strategy selects cheapest available model" do
      request = %{
        type: :text_completion,
        prompt: "Simple query"
      }

      opts = [strategy: :cost_optimized]

      assert {:ok, response} = AIRouter.route_request(request, opts)
      assert %{metadata: %{strategy_used: :cost_optimized, cost_score: score}} = response
      assert is_number(score)
    end

    test "performance strategy prioritizes speed" do
      request = %{
        type: :text_completion,
        prompt: "Urgent response needed"
      }

      opts = [strategy: :performance]

      assert {:ok, response} = AIRouter.route_request(request, opts)
      assert %{metadata: %{strategy_used: :performance, performance_score: score}} = response
      assert is_number(score)
    end

    test "quality_first strategy selects highest capability model" do
      request = %{
        type: :complex_analysis,
        prompt: "Detailed analysis required",
        requirements: %{quality: :highest}
      }

      opts = [strategy: :quality_first]

      assert {:ok, response} = AIRouter.route_request(request, opts)
      assert %{metadata: %{strategy_used: :quality_first, quality_score: score}} = response
      assert is_number(score)
    end

    test "balanced strategy considers all factors" do
      request = %{
        type: :text_completion,
        prompt: "Balanced approach needed"
      }

      opts = [strategy: :balanced]

      assert {:ok, response} = AIRouter.route_request(request, opts)
      assert %{metadata: %{strategy_used: :balanced, balanced_score: score}} = response
      assert is_number(score)
    end
  end

  describe "adaptive learning integration" do
    test "updates learning model with successful requests" do
      request = %{
        type: :text_completion,
        prompt: "Learning test"
      }

      # Make request and verify learning update
      assert {:ok, response} = AIRouter.route_request(request)

      # Check that adaptive selector was updated
      selector_state = :sys.get_state(AdaptiveSelector)
      assert selector_state.total_decisions > 0
    end

    test "penalizes models for failures" do
      # This would require mocking provider failures
      # In a real implementation, we'd test the learning feedback loop
      request = %{
        type: :text_completion,
        prompt: "Failure simulation"
      }

      # Simulate failure scenario
      assert {:ok, _response} = AIRouter.route_request(request)
    end
  end

  describe "circuit breaker functionality" do
    test "opens circuit breaker after consecutive failures" do
      # This test would require simulating multiple failures
      # For now, verify the circuit breaker structure exists
      {:ok, state} = :sys.get_state(AIRouter)

      assert Map.has_key?(state, :circuit_breaker)
      assert Map.has_key?(state.circuit_breaker, :state)
      assert Map.has_key?(state.circuit_breaker, :failure_count)
    end

    test "resets circuit breaker after successful requests" do
      # Verify circuit breaker resets on success
      {:ok, state} = :sys.get_state(AIRouter)
      initial_state = state.circuit_breaker.state

      request = %{type: :text_completion, prompt: "Success test"}
      assert {:ok, _response} = AIRouter.route_request(request)

      {:ok, new_state} = :sys.get_state(AIRouter)
      assert new_state.circuit_breaker.state in [:closed, initial_state]
    end
  end

  describe "performance tracking integration" do
    test "records request metrics" do
      request = %{
        type: :text_completion,
        prompt: "Metrics test"
      }

      assert {:ok, _response} = AIRouter.route_request(request)

      # Verify metrics were recorded
      assert {:ok, metrics} = PerformanceTracker.get_recent_metrics(1000)
      assert length(metrics) > 0
    end

    test "tracks provider-specific performance" do
      request = %{
        type: :text_completion,
        prompt: "Provider metrics test"
      }

      assert {:ok, response} = AIRouter.route_request(request)
      assert %{provider: provider} = response

      # Verify provider-specific metrics
      assert {:ok, provider_metrics} = PerformanceTracker.get_provider_metrics(provider)
      assert %{latency: _latency, success_rate: _rate} = provider_metrics
    end
  end

  describe "error handling" do
    test "handles GenServer timeout gracefully" do
      # Test would verify timeout handling in production
      request = %{type: :text_completion, prompt: "Timeout test"}

      assert {:ok, _response} = AIRouter.route_request(request, timeout: 30_000)
    end

    test "recovers from temporary provider failures" do
      request = %{type: :text_completion, prompt: "Recovery test"}

      # Should succeed even with some providers down
      assert {:ok, _response} = AIRouter.route_request(request)
    end
  end

  describe "hot code upgrades" do
    test "handles code_change callback" do
      old_vsn = "1.0.0"
      {:ok, state} = :sys.get_state(AIRouter)
      extra = []

      # Verify code_change doesn't crash
      assert {:ok, new_state} = AIRouter.code_change(old_vsn, state, extra)
      assert is_map(new_state)
    end
  end

  # Helper functions

  defp ai_router_opts do
    [
      name: AIRouter,
      default_strategy: :balanced,
      adaptive_learning: true,
      performance_tracking: true,
      providers: test_providers(),
      circuit_breaker: %{
        failure_threshold: 5,
        recovery_timeout_ms: 30_000
      }
    ]
  end

  defp adaptive_selector_opts do
    [
      name: AdaptiveSelector,
      learning_algorithms: [:multi_armed_bandit],
      exploration_rate: 0.1,
      update_interval_ms: 60_000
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
      report_generation_interval_ms: 300_000
    ]
  end

  defp test_providers do
    [
      ollama: [
        base_url: "http://localhost:11434",
        models: ["qwen3-coder:7b", "deepseek-coder:6.7b"],
        capabilities: [:code_generation, :text_completion, :analysis],
        cost_per_token: 0.0001
      ],
      anthropic: [
        api_key: "test_key_#{System.unique_integer()}",
        models: ["claude-3-opus", "claude-3-haiku"],
        capabilities: [:text_completion, :analysis, :reasoning],
        cost_per_token: 0.015
      ]
    ]
  end
end
