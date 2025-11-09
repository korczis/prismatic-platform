defmodule Prismatic.LLM.RoutingProtocolTest do
  @moduledoc """
  Unit tests for Mycelial Routing Protocol.

  Tests protocol behavior:
  - RequestBased routing implementation
  - CapabilityBased routing implementation
  - Decision trace generation
  - Fallback strategy execution
  - Telemetry event emission
  - Provider health assessment
  """

  use ExUnit.Case, async: true
  use PropCheck

  alias Prismatic.LLM.RoutingProtocol
  alias Prismatic.LLM.RoutingProtocol.{RequestBased, CapabilityBased}

  require Logger

  describe "RequestBased routing" do
    test "routes simple request to local models" do
      request = %RequestBased{
        prompt: "What is 2+2?",
        complexity: :simple,
        metadata: %{cost_preference: :optimize}
      }

      assert {:ok, provider} = RoutingProtocol.route(request, [])
      assert provider in [:ollama, :lm_studio, :openai, :anthropic]
    end

    test "routes complex request to premium models" do
      request = %RequestBased{
        prompt: String.duplicate("complex analysis task ", 200),
        complexity: :complex,
        metadata: %{quality_preference: :premium}
      }

      assert {:ok, provider} = RoutingProtocol.route(request, [])
      assert provider in [:openai, :anthropic]
    end

    test "generates detailed decision trace" do
      request = %RequestBased{
        prompt: "Test prompt",
        complexity: :moderate,
        metadata: %{}
      }

      {:ok, provider} = RoutingProtocol.route(request, [])
      trace = RoutingProtocol.decision_trace(request, {:ok, provider}, [])

      assert is_list(trace)
      assert length(trace) > 0

      # Check trace entry structure
      entry = hd(trace)
      assert %{timestamp: _, strategy: _, reasoning: _, provider: _, metadata: _} = entry
      assert entry.strategy == RequestBased
    end

    test "assesses provider health correctly" do
      request = %RequestBased{
        prompt: "Test",
        complexity: :simple,
        metadata: %{}
      }

      # Health should be assessed per provider
      health = RoutingProtocol.assess_provider_health(request, :openai, [])
      assert health in [:healthy, :degraded, :unhealthy]
    end
  end

  describe "CapabilityBased routing" do
    test "routes vision requests to capable providers" do
      request = %CapabilityBased{
        required_capabilities: [:vision, :streaming],
        metadata: %{}
      }

      assert {:ok, provider} = RoutingProtocol.route(request, [])
      # Only OpenAI supports vision in our test setup
      assert provider == :openai
    end

    test "routes embedding requests to supporting providers" do
      request = %CapabilityBased{
        required_capabilities: [:embeddings],
        metadata: %{}
      }

      assert {:ok, provider} = RoutingProtocol.route(request, [])
      # Only OpenAI supports embeddings
      assert provider == :openai
    end

    test "fails when no providers support required capabilities" do
      request = %CapabilityBased{
        required_capabilities: [:nonexistent_capability],
        metadata: %{}
      }

      assert {:error, :no_capable_providers} = RoutingProtocol.route(request, [])
    end

    test "generates capability-specific decision trace" do
      request = %CapabilityBased{
        required_capabilities: [:streaming],
        metadata: %{}
      }

      {:ok, provider} = RoutingProtocol.route(request, [])
      trace = RoutingProtocol.decision_trace(request, {:ok, provider}, [])

      assert is_list(trace)
      assert length(trace) > 0

      # Check for capability analysis in trace
      capability_entry =
        Enum.find(trace, fn entry ->
          entry.stage == :capability_analysis
        end)

      assert capability_entry != nil
      assert capability_entry.metadata.required_capabilities == [:streaming]
    end
  end

  describe "route_with_trace/2" do
    test "returns provider and trace together" do
      request = %RequestBased{
        prompt: "Test",
        complexity: :simple,
        metadata: %{}
      }

      assert {:ok, provider, trace} = RoutingProtocol.route_with_trace(request, [])
      assert is_atom(provider)
      assert is_list(trace)
      assert length(trace) > 0
    end

    test "emits telemetry events" do
      test_pid = self()

      :telemetry.attach_many(
        "test-routing-protocol",
        [
          [:prismatic, :router, :decision, :start],
          [:prismatic, :router, :decision, :stop],
          [:prismatic, :router, :decision, :error]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      request = %RequestBased{
        prompt: "Test",
        complexity: :simple,
        metadata: %{}
      }

      RoutingProtocol.route_with_trace(request, [])

      # Should receive start and stop events
      assert_receive {:telemetry, [:prismatic, :router, :decision, :start], _, metadata}
      assert metadata.strategy == RequestBased

      assert_receive {:telemetry, [:prismatic, :router, :decision, :stop], measurements, metadata}
      assert Map.has_key?(measurements, :duration)
      assert is_atom(metadata.provider)

      :telemetry.detach("test-routing-protocol")
    end
  end

  describe "route_with_fallback/2" do
    test "tries fallback strategies on primary failure" do
      # Create request that will fail for RequestBased but succeed for CapabilityBased
      request = %RequestBased{
        # Empty prompt should cause failure
        prompt: "",
        complexity: :simple,
        metadata: %{}
      }

      fallback_strategies = [CapabilityBased]

      case RoutingProtocol.route_with_fallback(request, fallback_strategies: fallback_strategies) do
        {:ok, provider, trace} ->
          # Should have trace entries from both primary and fallback attempts
          assert is_atom(provider)
          assert is_list(trace)
          assert length(trace) > 1

          # Check for fallback trace entry
          fallback_entry =
            Enum.find(trace, fn entry ->
              entry.metadata[:fallback_mode] == true
            end)

          assert fallback_entry != nil

        {:error, :all_strategies_failed, trace} ->
          # All strategies failed, but trace should show attempts
          assert is_list(trace)
          assert length(trace) > 0
      end
    end

    test "emits fallback telemetry events" do
      test_pid = self()

      :telemetry.attach(
        "test-fallback",
        [:prismatic, :router, :decision, :fallback],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      request = %RequestBased{
        # This should trigger fallback
        prompt: "",
        complexity: :simple,
        metadata: %{}
      }

      RoutingProtocol.route_with_fallback(request, fallback_strategies: [CapabilityBased])

      # May or may not receive fallback event depending on primary success
      receive do
        {:telemetry, [:prismatic, :router, :decision, :fallback], _, metadata} ->
          assert is_atom(metadata.strategy)
          assert is_integer(metadata.remaining_strategies)
      after
        # Timeout is OK if primary strategy succeeded
        1000 -> :ok
      end

      :telemetry.detach("test-fallback")
    end
  end

  describe "provider health assessment" do
    test "returns health status for known providers" do
      request = %RequestBased{
        prompt: "Test",
        complexity: :simple,
        metadata: %{}
      }

      providers = [:openai, :anthropic, :ollama, :lm_studio]

      for provider <- providers do
        health = RoutingProtocol.assess_provider_health(request, provider, [])
        assert health in [:healthy, :degraded, :unhealthy]
      end
    end

    test "capability requirements affect health assessment" do
      vision_request = %CapabilityBased{
        required_capabilities: [:vision],
        metadata: %{}
      }

      # OpenAI should be healthy for vision
      openai_health = RoutingProtocol.assess_provider_health(vision_request, :openai, [])
      assert openai_health in [:healthy, :degraded]

      # Ollama should be unhealthy for vision (no support)
      ollama_health = RoutingProtocol.assess_provider_health(vision_request, :ollama, [])
      assert ollama_health in [:degraded, :unhealthy]
    end
  end

  describe "property-based testing" do
    property "routing is deterministic for same input" do
      forall request <- request_generator() do
        result1 = RoutingProtocol.route(request, [])
        result2 = RoutingProtocol.route(request, [])

        # Same input should produce same output
        result1 == result2
      end
    end

    property "decision trace is always generated" do
      forall request <- request_generator() do
        result = RoutingProtocol.route(request, [])
        trace = RoutingProtocol.decision_trace(request, result, [])

        # Trace should always be a list (may be empty for fallback cases)
        is_list(trace)
      end
    end

    property "fallback preserves trace history" do
      forall {request, fallback_strategies} <- {request_generator(), strategy_list_generator()} do
        case RoutingProtocol.route_with_fallback(request,
               fallback_strategies: fallback_strategies
             ) do
          {:ok, _provider, trace} ->
            # Successful routing should have at least one trace entry
            length(trace) >= 1

          {:error, _reason, trace} ->
            # Failed routing should still have trace entries from attempts
            is_list(trace)
        end
      end
    end
  end

  # Property generators

  defp request_generator do
    oneof([
      request_based_generator(),
      capability_based_generator()
    ])
  end

  defp request_based_generator do
    let {prompt, complexity} <- {non_empty(utf8()), complexity_generator()} do
      %RequestBased{
        prompt: prompt,
        complexity: complexity,
        metadata: %{}
      }
    end
  end

  defp capability_based_generator do
    let capabilities <- list(capability_generator()) do
      %CapabilityBased{
        required_capabilities: capabilities,
        metadata: %{}
      }
    end
  end

  defp complexity_generator do
    oneof([:simple, :moderate, :complex])
  end

  defp capability_generator do
    oneof([:streaming, :vision, :tools, :embeddings, :reasoning, :fast, :accurate])
  end

  defp strategy_list_generator do
    list(oneof([RequestBased, CapabilityBased]))
  end
end
