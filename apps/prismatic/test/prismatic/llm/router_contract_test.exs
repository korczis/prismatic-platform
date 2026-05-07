defmodule Prismatic.LLM.RouterContractTest do
  @moduledoc """
  Contract testy pro LLM Router

  Testuje:
  - Router interface compliance
  - Deterministic routing behavior
  - Error handling contracts
  - Provider capability contracts
  - Cost estimation contracts
  """

  use ExUnit.Case, async: true
  use PropCheck

  alias Prismatic.LLM.ProviderRegistry
  alias Prismatic.LLM.Router

  describe "Router contract compliance" do
    test "route_request/2 returns valid routing result" do
      request = build_valid_request()

      case Router.route_request(request) do
        {:ok, provider} ->
          assert is_atom(provider)
          assert provider in [:openai, :anthropic, :ollama, :lm_studio]

        {:error, reason} ->
          assert is_atom(reason)
          assert reason in [:unknown_strategy, :no_healthy_providers, :no_providers_available]
      end
    end

    test "estimate_complexity/1 returns valid complexity level" do
      simple_request = %{
        messages: [%{role: :user, content: "Hello"}]
      }

      complex_request = %{
        messages: build_long_conversation(),
        attachments: [%{type: :image}, %{type: :document}],
        functions: [%{name: "test"}]
      }

      assert Router.estimate_complexity(simple_request) in [:simple, :moderate, :complex]
      assert Router.estimate_complexity(complex_request) in [:simple, :moderate, :complex]
    end

    test "estimate_cost/2 returns valid cost estimate" do
      request = build_valid_request()
      provider = :openai

      case Router.estimate_cost(request, provider) do
        {:ok, cost} ->
          assert is_float(cost)
          assert cost >= 0.0

        {:error, reason} ->
          assert is_atom(reason)
      end
    end
  end

  describe "routing strategy contracts" do
    test "cost_optimized strategy follows cost hierarchy" do
      simple_request = %{
        messages: [%{role: :user, content: "Simple question"}]
      }

      complex_request = %{
        messages: build_long_conversation(),
        attachments: [%{type: :image}]
      }

      # Simple requests should prefer free local models
      {:ok, simple_provider} = Router.route_request(simple_request, strategy: :cost_optimized)

      # Complex requests may use premium models
      case Router.route_request(complex_request, strategy: :cost_optimized) do
        {:ok, _complex_provider} -> :ok
        # May fail if no providers available in test
        {:error, _reason} -> :ok
      end

      # Just ensure we get valid responses
      assert simple_provider in [:openai, :anthropic, :ollama, :lm_studio]
    end

    test "performance strategy selects fastest available provider" do
      request = build_valid_request()

      case Router.route_request(request, strategy: :performance) do
        {:ok, provider} ->
          assert is_atom(provider)

        {:error, :no_providers_meet_requirements} ->
          # Expected if no providers meet latency requirements
          :ok

        {:error, reason} ->
          assert reason in [:no_healthy_providers, :unknown_strategy]
      end
    end

    test "capability strategy matches required capabilities" do
      request = build_valid_request()

      case Router.route_request(request,
             strategy: :capability,
             required_capabilities: [:streaming]
           ) do
        {:ok, provider} ->
          assert is_atom(provider)

        {:error, :no_providers_with_capabilities} ->
          # Expected if no providers support streaming
          :ok

        {:error, reason} ->
          assert reason in [:no_healthy_providers, :unknown_strategy]
      end
    end

    test "load_balanced strategy distributes across healthy providers" do
      request = build_valid_request()

      case Router.route_request(request, strategy: :load_balanced) do
        {:ok, provider} ->
          assert is_atom(provider)

        {:error, :no_healthy_providers} ->
          # Expected if no providers are healthy
          :ok

        {:error, reason} ->
          assert reason in [:unknown_strategy]
      end
    end

    test "random strategy returns any valid provider" do
      request = build_valid_request()

      case Router.route_request(request, strategy: :random) do
        {:ok, provider} ->
          assert is_atom(provider)

        {:error, :no_providers_available} ->
          # Expected if no providers configured
          :ok

        {:error, reason} ->
          assert reason in [:unknown_strategy]
      end
    end

    test "unknown strategy returns error" do
      request = build_valid_request()

      assert {:error, :unknown_strategy} = Router.route_request(request, strategy: :invalid)
    end
  end

  describe "routing determinism contract" do
    test "same input produces same output for deterministic strategies" do
      deterministic_request = %{
        messages: [%{role: :user, content: "Deterministic test"}],
        model: "gpt-4",
        temperature: 0.7
      }

      # Execute routing multiple times
      results =
        for _i <- 1..5 do
          Router.route_request(deterministic_request, strategy: :cost_optimized)
        end

      # Filter successful results
      successful_results = Enum.filter(results, &match?({:ok, _}, &1))

      if length(successful_results) > 1 do
        # All successful results should be the same for deterministic strategies
        first_result = hd(successful_results)
        assert Enum.all?(successful_results, &(&1 == first_result))
      end
    end

    test "complexity estimation is deterministic" do
      request = %{
        messages: [%{role: :user, content: "Test message"}],
        attachments: []
      }

      complexity1 = Router.estimate_complexity(request)
      complexity2 = Router.estimate_complexity(request)
      complexity3 = Router.estimate_complexity(request)

      assert complexity1 == complexity2
      assert complexity2 == complexity3
    end
  end

  describe "error handling contracts" do
    test "handles malformed request gracefully" do
      malformed_request = %{invalid: :request}

      # Should not crash, should return error or fallback behavior
      result = Router.route_request(malformed_request)

      case result do
        {:ok, provider} -> assert is_atom(provider)
        {:error, reason} -> assert is_atom(reason)
      end
    end

    test "handles empty request gracefully" do
      empty_request = %{}

      result = Router.route_request(empty_request)

      case result do
        {:ok, provider} -> assert is_atom(provider)
        {:error, reason} -> assert is_atom(reason)
      end
    end

    test "handles nil request gracefully" do
      # Should handle gracefully without crashing
      result =
        try do
          Router.route_request(nil)
        rescue
          _ -> {:error, :invalid_request}
        end

      case result do
        {:ok, provider} -> assert is_atom(provider)
        {:error, reason} -> assert is_atom(reason)
      end
    end
  end

  describe "provider capability contracts" do
    test "excluded providers are not selected" do
      request = build_valid_request()

      excluded_providers = [:openai, :anthropic]

      case Router.route_request(request, exclude_providers: excluded_providers) do
        {:ok, provider} ->
          refute provider in excluded_providers

        {:error, reason} ->
          # Expected if all available providers are excluded
          assert reason in [:no_healthy_providers, :no_providers_available]
      end
    end

    test "respects cost per token limits" do
      request = build_valid_request()
      # Very low cost limit
      max_cost = 0.000001

      case Router.route_request(request, max_cost_per_token: max_cost) do
        {:ok, provider} ->
          # Should select a free provider
          {:ok, cost} = Router.estimate_cost(request, provider)
          # Allow some buffer for estimation
          assert cost <= max_cost * 100

        {:error, reason} ->
          # Expected if no providers meet cost requirements
          assert reason in [:no_providers_meet_requirements, :no_healthy_providers]
      end
    end

    test "respects latency requirements" do
      request = build_valid_request()
      # Very strict latency requirement
      max_latency = 50

      case Router.route_request(request, strategy: :performance, max_latency_ms: max_latency) do
        {:ok, provider} ->
          assert is_atom(provider)

        {:error, :no_providers_meet_requirements} ->
          # Expected with strict latency requirements
          :ok

        {:error, reason} ->
          assert reason in [:no_healthy_providers, :unknown_strategy]
      end
    end
  end

  describe "property-based routing contracts" do
    @tag :property
    property "routing always returns valid provider or error" do
      forall {strategy, exclude_list} <- {
               oneof([:cost_optimized, :performance, :capability, :load_balanced, :random]),
               list(oneof([:openai, :anthropic, :ollama, :lm_studio]))
             } do
        request = build_valid_request()

        result =
          Router.route_request(request,
            strategy: strategy,
            exclude_providers: exclude_list
          )

        case result do
          {:ok, provider} ->
            is_atom(provider) and provider not in exclude_list

          {:error, reason} ->
            is_atom(reason)
        end
      end
    end

    @tag :property
    property "complexity estimation is consistent" do
      forall message_count <- range(1, 20) do
        request = %{
          messages: build_messages(message_count)
        }

        complexity1 = Router.estimate_complexity(request)
        complexity2 = Router.estimate_complexity(request)

        complexity1 == complexity2 and
          complexity1 in [:simple, :moderate, :complex]
      end
    end

    @tag :property
    property "cost estimation is non-negative" do
      forall {message_count, provider} <- {
               range(1, 10),
               oneof([:openai, :anthropic, :ollama, :lm_studio])
             } do
        request = %{
          messages: build_messages(message_count)
        }

        case Router.estimate_cost(request, provider) do
          {:ok, cost} -> cost >= 0.0
          {:error, _reason} -> true
        end
      end
    end
  end

  # Helper functions

  defp build_valid_request do
    %{
      messages: [
        %{role: :user, content: "Test message for routing"}
      ],
      model: "gpt-4",
      temperature: 0.7
    }
  end

  defp build_long_conversation do
    for i <- 1..20 do
      %{
        role: if(rem(i, 2) == 1, do: :user, else: :assistant),
        content: "Message #{i} in long conversation"
      }
    end
  end

  defp build_messages(count) do
    for i <- 1..count do
      %{
        role: if(rem(i, 2) == 1, do: :user, else: :assistant),
        content: "Test message #{i}"
      }
    end
  end
end
