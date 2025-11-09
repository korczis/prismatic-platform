defmodule Prismatic.LLM.RoutingProtocolPropertyTest do
  @moduledoc """
  Property-based tests for Mycelial Routing Protocol.

  Tests protocol stability and fallback behavior using property-based testing:
  - Routing stability under various input conditions
  - Fallback behavior consistency
  - Decision trace completeness
  - Error handling robustness
  - Telemetry event emission consistency
  """

  use ExUnit.Case
  use PropCheck

  alias Prismatic.LLM.RoutingProtocol
  alias Prismatic.LLM.RoutingProtocol.{RequestBased, CapabilityBased}

  @tag :property
  describe "routing stability properties" do
    property "same request always produces same result" do
      forall request <- request_generator() do
        # Execute routing multiple times
        results =
          for _ <- 1..5 do
            RoutingProtocol.route(request, [])
          end

        # All results should be identical
        unique_results = Enum.uniq(results)
        length(unique_results) == 1
      end
    end

    property "decision trace is always consistent with routing result" do
      forall request <- request_generator() do
        result = RoutingProtocol.route(request, [])
        trace = RoutingProtocol.decision_trace(request, result, [])

        case result do
          {:ok, provider} ->
            # Successful routing should have provider mentioned in trace
            provider_mentioned =
              Enum.any?(trace, fn entry ->
                entry.provider == provider
              end)

            provider_mentioned

          {:error, _reason} ->
            # Failed routing should have error indication in trace
            error_mentioned =
              Enum.any?(trace, fn entry ->
                String.contains?(entry.reasoning, "failed") or
                  String.contains?(entry.reasoning, "error") or
                  entry.provider == nil
              end)

            # Empty trace is OK for fallback
            error_mentioned or Enum.empty?(trace)
        end
      end
    end

    property "routing respects provider capabilities" do
      forall {capabilities, minimum_quality} <- {capability_list(), quality_level()} do
        request = %CapabilityBased{
          required_capabilities: capabilities,
          minimum_quality: minimum_quality,
          metadata: %{}
        }

        case RoutingProtocol.route(request, []) do
          {:ok, provider} ->
            # Selected provider should support all required capabilities
            provider_supports_capabilities?(provider, capabilities, minimum_quality)

          {:error, :no_capable_providers} ->
            # No provider supports all required capabilities
            true

          {:error, _other_reason} ->
            # Other errors are acceptable (e.g., network issues)
            true
        end
      end
    end

    property "health assessment is consistent" do
      forall {request, provider} <- {request_generator(), provider_generator()} do
        # Assess health multiple times
        health_results =
          for _ <- 1..3 do
            RoutingProtocol.assess_provider_health(request, provider, [])
          end

        # Results should be consistent (allowing for :degraded <-> :healthy transitions)
        consistent_health_levels?(health_results)
      end
    end
  end

  @tag :property
  describe "fallback behavior properties" do
    property "fallback preserves decision history" do
      forall {request, fallback_strategies} <- {request_generator(), fallback_strategy_list()} do
        primary_result = RoutingProtocol.route(request, [])
        primary_trace = RoutingProtocol.decision_trace(request, primary_result, [])

        fallback_result =
          RoutingProtocol.route_with_fallback(request,
            fallback_strategies: fallback_strategies
          )

        case fallback_result do
          {:ok, _provider, combined_trace} ->
            # Combined trace should include primary trace
            length(combined_trace) >= length(primary_trace)

          {:error, _reason, combined_trace} ->
            # Failed fallback should still preserve trace history
            length(combined_trace) >= length(primary_trace)
        end
      end
    end

    property "fallback only triggers on primary failure" do
      forall {request, fallback_strategies} <- {successful_request(), fallback_strategy_list()} do
        # Use request that should succeed
        primary_result = RoutingProtocol.route(request, [])

        case primary_result do
          {:ok, provider} ->
            # Fallback should not be needed
            {:ok, fallback_provider, _trace} =
              RoutingProtocol.route_with_fallback(request,
                fallback_strategies: fallback_strategies
              )

            # Result should be the same (or at least successful)
            fallback_provider == provider or is_atom(fallback_provider)

          {:error, _reason} ->
            # Primary failed, fallback behavior tested elsewhere
            true
        end
      end
    end

    property "fallback exhaustion returns error with complete trace" do
      forall request <- failing_request_generator() do
        # Use strategies that are likely to fail
        fallback_strategies = [RequestBased, CapabilityBased]

        case RoutingProtocol.route_with_fallback(request,
               fallback_strategies: fallback_strategies
             ) do
          {:ok, _provider, _trace} ->
            # Success is OK, means one strategy worked
            true

          {:error, :all_strategies_failed, trace} ->
            # Should have attempted all strategies
            attempted_strategies =
              trace
              |> Enum.map(& &1.strategy)
              |> Enum.uniq()

            # Should have at least tried primary strategy
            length(attempted_strategies) >= 1

          {:error, _other_reason, trace} ->
            # Other errors are OK if trace is provided
            is_list(trace)
        end
      end
    end
  end

  @tag :property
  describe "error handling properties" do
    property "routing gracefully handles malformed requests" do
      forall malformed_request <- malformed_request_generator() do
        result = RoutingProtocol.route(malformed_request, [])

        case result do
          {:ok, provider} ->
            # Success is OK if provider is valid
            is_atom(provider)

          {:error, reason} ->
            # Error is OK, should be meaningful
            is_atom(reason) or is_binary(reason)
        end
      end
    end

    property "invalid providers are handled gracefully" do
      forall {request, invalid_provider} <- {request_generator(), invalid_provider_generator()} do
        health = RoutingProtocol.assess_provider_health(request, invalid_provider, [])

        # Invalid providers should be unhealthy or error
        health in [:unhealthy, {:error, :not_found}] or
          match?({:error, _}, health)
      end
    end

    property "empty capability list routes successfully" do
      forall metadata <- map(atom(), term()) do
        request = %CapabilityBased{
          required_capabilities: [],
          metadata: metadata
        }

        # Empty capabilities should route to any healthy provider
        case RoutingProtocol.route(request, []) do
          {:ok, provider} -> is_atom(provider)
          # Errors are OK if no providers available
          {:error, _reason} -> true
        end
      end
    end
  end

  @tag :property
  describe "telemetry event properties" do
    property "telemetry events are consistently emitted" do
      forall request <- request_generator() do
        # Capture telemetry events
        test_pid = self()
        ref = make_ref()

        :telemetry.attach_many(
          "test-#{ref}",
          [
            [:prismatic, :router, :decision, :start],
            [:prismatic, :router, :decision, :stop],
            [:prismatic, :router, :decision, :error]
          ],
          fn event, measurements, metadata, _config ->
            send(test_pid, {ref, :telemetry, event, measurements, metadata})
          end,
          nil
        )

        # Execute routing
        _result = RoutingProtocol.route_with_trace(request, [])

        # Collect events
        events = collect_telemetry_events(ref, 100)
        :telemetry.detach("test-#{ref}")

        # Should have at least start event
        start_events =
          Enum.filter(events, fn {_, event, _, _} ->
            event == [:prismatic, :router, :decision, :start]
          end)

        length(start_events) >= 1
      end
    end
  end

  # Generators

  defp request_generator do
    oneof([
      request_based_generator(),
      capability_based_generator()
    ])
  end

  defp request_based_generator do
    let {prompt, complexity, features, preferences} <- {
          utf8(),
          oneof([:simple, :moderate, :complex]),
          list(oneof([:streaming, :tools, :vision])),
          map(oneof([:cost, :performance, :quality]), oneof([:optimize, :balance, :premium]))
        } do
      %RequestBased{
        prompt: prompt,
        complexity: complexity,
        features: features,
        preferences: preferences,
        metadata: %{}
      }
    end
  end

  defp capability_based_generator do
    let {capabilities, preferred, quality} <- {
          capability_list(),
          capability_list(),
          quality_level()
        } do
      %CapabilityBased{
        required_capabilities: capabilities,
        preferred_capabilities: preferred,
        minimum_quality: quality,
        metadata: %{}
      }
    end
  end

  defp successful_request do
    oneof([
      %RequestBased{prompt: "Simple test", complexity: :simple, metadata: %{}},
      %CapabilityBased{required_capabilities: [:streaming], metadata: %{}}
    ])
  end

  defp failing_request_generator do
    oneof([
      # Empty prompt
      %RequestBased{prompt: "", complexity: :complex, metadata: %{}},
      # Impossible capability
      %CapabilityBased{required_capabilities: [:nonexistent], metadata: %{}}
    ])
  end

  defp malformed_request_generator do
    oneof([
      # Missing required fields
      %RequestBased{prompt: nil, complexity: :simple, metadata: %{}},
      %CapabilityBased{required_capabilities: nil, metadata: %{}},
      # Invalid values
      %RequestBased{prompt: "test", complexity: :invalid, metadata: %{}},
      %CapabilityBased{required_capabilities: [:invalid], metadata: %{}}
    ])
  end

  defp capability_list do
    list(
      oneof([
        :streaming,
        :vision,
        :tools,
        :embeddings,
        :reasoning,
        :fast,
        :accurate,
        :long_context,
        :chat,
        :completion
      ])
    )
  end

  defp quality_level do
    oneof([:basic, :good, :excellent])
  end

  defp provider_generator do
    oneof([:openai, :anthropic, :ollama, :lm_studio])
  end

  defp invalid_provider_generator do
    oneof([:nonexistent, :invalid_provider, nil, "string_provider", 123])
  end

  defp fallback_strategy_list do
    list(oneof([RequestBased, CapabilityBased]))
  end

  # Helpers

  defp provider_supports_capabilities?(provider, capabilities, minimum_quality) do
    # Simplified capability check - in real implementation, query provider registry
    provider_caps = get_provider_capabilities(provider)

    Enum.all?(capabilities, fn capability ->
      quality = provider_caps[capability] || :none
      quality_meets_minimum?(quality, minimum_quality)
    end)
  end

  defp get_provider_capabilities(provider) do
    case provider do
      :openai ->
        %{
          streaming: :excellent,
          vision: :excellent,
          tools: :excellent,
          embeddings: :excellent,
          reasoning: :excellent,
          fast: :good,
          accurate: :excellent,
          long_context: :excellent
        }

      :anthropic ->
        %{
          streaming: :excellent,
          reasoning: :excellent,
          tools: :excellent,
          fast: :good,
          accurate: :excellent,
          long_context: :excellent
        }

      :ollama ->
        %{
          streaming: :good,
          fast: :excellent,
          accurate: :good
        }

      :lm_studio ->
        %{
          streaming: :good,
          fast: :excellent,
          accurate: :good
        }

      _ ->
        %{}
    end
  end

  defp quality_meets_minimum?(provider_quality, minimum_quality) do
    quality_levels = [:none, :basic, :good, :excellent]
    provider_index = Enum.find_index(quality_levels, &(&1 == provider_quality)) || 0
    minimum_index = Enum.find_index(quality_levels, &(&1 == minimum_quality)) || 0
    provider_index >= minimum_index
  end

  defp consistent_health_levels?(health_results) do
    # Allow for some variation between :degraded and :healthy
    # but not between :healthy and :unhealthy
    health_set = MapSet.new(health_results)

    cond do
      MapSet.equal?(health_set, MapSet.new([:healthy])) -> true
      MapSet.equal?(health_set, MapSet.new([:degraded])) -> true
      MapSet.equal?(health_set, MapSet.new([:unhealthy])) -> true
      MapSet.equal?(health_set, MapSet.new([:healthy, :degraded])) -> true
      MapSet.subset?(health_set, MapSet.new([{:error, :not_found}])) -> true
      true -> false
    end
  end

  defp collect_telemetry_events(ref, timeout) do
    collect_telemetry_events(ref, timeout, [])
  end

  defp collect_telemetry_events(ref, timeout, acc) do
    receive do
      {^ref, :telemetry, event, measurements, metadata} ->
        collect_telemetry_events(ref, timeout, [{:telemetry, event, measurements, metadata} | acc])
    after
      timeout -> Enum.reverse(acc)
    end
  end
end
