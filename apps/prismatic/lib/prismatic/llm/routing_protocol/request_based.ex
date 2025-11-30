defmodule Prismatic.LLM.RoutingProtocol.RequestBased do
  @moduledoc """
  Request-based routing implementation for Mycelial Routing Protocol.

  Routes requests based on request characteristics:
  - Content complexity (token count, conversation length)
  - Feature requirements (streaming, tools, temperature)
  - Performance preferences (cost vs speed)
  - Context window requirements

  ## Decision Logic

  1. **Analyze Request** - Extract complexity, features, preferences
  2. **Provider Matching** - Match request to optimal provider tier
  3. **Health Assessment** - Verify provider availability and performance
  4. **Decision Trace** - Log detailed reasoning for transparency

  ## Provider Tiers

  - **Tier 1 (Local)**: Ollama, LM Studio - Cost: Free, Speed: Fast, Capability: Basic
  - **Tier 2 (Cloud)**: OpenAI GPT-3.5, Claude Haiku - Cost: Low, Speed: Medium, Capability: Good
  - **Tier 3 (Premium)**: OpenAI GPT-4, Claude 3.5 Sonnet - Cost: High, Speed: Medium, Capability: Excellent

  ## Examples

      # Simple question -> Local model
      request = %RequestBased{
        prompt: "What is 2+2?",
        complexity: :simple,
        metadata: %{cost_preference: :optimize}
      }
      # Decision: Route to :ollama (free, sufficient capability)

      # Complex analysis -> Premium model
      request = %RequestBased{
        prompt: "Analyze this 5000-word document...",
        complexity: :complex,
        metadata: %{requires: [:reasoning, :analysis]}
      }
      # Decision: Route to :openai (GPT-4, advanced reasoning)
  """

  @enforce_keys [:prompt]
  defstruct [
    :prompt,
    complexity: :moderate,
    features: [],
    preferences: %{},
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          prompt: String.t(),
          complexity: :simple | :moderate | :complex,
          features: [atom()],
          preferences: map(),
          metadata: map()
        }

  alias Prismatic.LLM.{ProviderRegistry, RoutingProtocol}
  require Logger

  defimpl RoutingProtocol, for: __MODULE__ do
    @impl true
    @spec route(term(), term()) :: term()
    def route(request, options \\ []) do
      Logger.debug("[RequestBased] Starting routing for #{byte_size(request.prompt)} char prompt")

      with {:ok, provider_candidates} <- get_suitable_providers(request),
           {:ok, selected_provider} <-
             select_optimal_provider(provider_candidates, request, options) do
        Logger.info(
          "[RequestBased] Selected #{selected_provider} for #{request.complexity} request"
        )

        {:ok, selected_provider}
      else
        {:error, :no_suitable_providers} ->
          Logger.warning("[RequestBased] No suitable providers for request: #{inspect(request)}")
          {:error, :no_suitable_providers}

        {:error, reason} = error ->
          Logger.error("[RequestBased] Routing failed: #{inspect(reason)}")
          error
      end
    end

    @impl true
    @spec decision_trace(term(), term(), term()) :: term()
    def decision_trace(request, result, options \\ []) do
      # Functional pipeline approach - no variable shadowing
      []
      |> add_initial_analysis_trace(request)
      |> add_provider_selection_trace(request, result)
      |> add_health_assessment_trace(request, result)
      |> add_fallback_analysis_trace(options)
      |> Enum.reverse()
    end

    defp add_initial_analysis_trace(trace_entries, request) do
      [
        create_trace_entry(
          :analysis,
          "Analyzed request: #{String.slice(request.prompt, 0, 50)}...",
          nil,
          %{
            complexity: request.complexity,
            prompt_length: byte_size(request.prompt),
            features: request.features,
            preferences: request.preferences
          }
        )
        | trace_entries
      ]
    end

    defp add_provider_selection_trace(trace_entries, request, result) do
      case result do
        {:ok, provider} ->
          reasoning = generate_selection_reasoning(request, provider)

          [
            create_trace_entry(:selection, reasoning, provider, %{
              provider_tier: get_provider_tier(provider),
              selection_criteria: get_selection_criteria(request, provider)
            })
            | trace_entries
          ]

        {:error, reason} ->
          [
            create_trace_entry(:error, "Failed to find suitable provider: #{reason}", nil, %{
              attempted_providers: get_attempted_providers(),
              failure_reason: reason
            })
            | trace_entries
          ]
      end
    end

    defp add_health_assessment_trace(trace_entries, request, result) do
      case result do
        {:ok, provider} ->
          health_status = assess_provider_health_internal(request, provider)

          [
            create_trace_entry(:health_check, "Provider health: #{health_status}", provider, %{
              health_status: health_status,
              latency: get_provider_latency(provider),
              availability: get_provider_availability(provider)
            })
            | trace_entries
          ]

        _ ->
          trace_entries
      end
    end

    defp add_fallback_analysis_trace(trace_entries, options) do
      if Keyword.get(options, :fallback_mode, false) do
        [
          create_trace_entry(:fallback, "Using RequestBased as fallback strategy", nil, %{
            fallback_mode: true,
            original_strategy: Keyword.get(options, :original_strategy)
          })
          | trace_entries
        ]
      else
        trace_entries
      end
    end

    @impl true
    @spec assess_provider_health(term(), term(), term()) :: term()
    def assess_provider_health(request, provider, _options \\ []) do
      assess_provider_health_internal(request, provider)
    end

    # Private Implementation

    defp get_suitable_providers(request) do
      case request.complexity do
        :simple ->
          # Simple requests: prefer local models first, then cloud
          providers = [:ollama, :lm_studio, :openai, :anthropic]
          {:ok, filter_healthy_providers(providers)}

        :moderate ->
          # Moderate requests: prefer cloud models with good capability/cost ratio
          providers = [:anthropic, :openai, :ollama, :lm_studio]
          {:ok, filter_healthy_providers(providers)}

        :complex ->
          # Complex requests: premium models only
          providers = [:openai, :anthropic]
          {:ok, filter_healthy_providers(providers)}
      end
    end

    defp select_optimal_provider([], _request, _options) do
      {:error, :no_healthy_providers}
    end

    defp select_optimal_provider([provider | remaining], request, options) do
      case assess_provider_health_internal(request, provider) do
        :healthy ->
          {:ok, provider}

        :degraded ->
          if Keyword.get(options, :allow_degraded, true) do
            {:ok, provider}
          else
            select_optimal_provider(remaining, request, options)
          end

        :unhealthy ->
          select_optimal_provider(remaining, request, options)
      end
    end

    defp assess_provider_health_internal(request, provider) do
      case ProviderRegistry.health_check(provider) do
        :ok ->
          # Provider is healthy, check if suitable for request
          if provider_suitable_for_request?(provider, request) do
            :healthy
          else
            :degraded
          end

        {:error, :not_configured} ->
          :unhealthy

        {:error, :connection_failed} ->
          :unhealthy

        {:error, :high_latency} ->
          :degraded

        {:error, _other} ->
          :unhealthy
      end
    end

    defp provider_suitable_for_request?(provider, request) do
      provider_tier = get_provider_tier(provider)

      case {request.complexity, provider_tier} do
        # Simple requests: any tier works
        {:simple, _} -> true
        # Moderate requests: cloud or premium
        {:moderate, tier} when tier in [:cloud, :premium] -> true
        # Complex requests: premium only
        {:complex, :premium} -> true
        # Mismatched capability
        _ -> false
      end
    end

    defp filter_healthy_providers(providers) do
      Enum.filter(providers, fn provider ->
        case ProviderRegistry.health_check(provider) do
          :ok -> true
          # Still usable
          {:error, :high_latency} -> true
          _ -> false
        end
      end)
    end

    defp generate_selection_reasoning(request, provider) do
      tier = get_provider_tier(provider)
      complexity = request.complexity

      case {complexity, tier} do
        {:simple, :local} ->
          "Selected #{provider} (local) for simple request - cost-effective and sufficient capability"

        {:simple, :cloud} ->
          "Selected #{provider} (cloud) for simple request - local models unavailable"

        {:moderate, :cloud} ->
          "Selected #{provider} (cloud) for moderate request - optimal capability/cost balance"

        {:moderate, :premium} ->
          "Selected #{provider} (premium) for moderate request - cloud models degraded"

        {:complex, :premium} ->
          "Selected #{provider} (premium) for complex request - advanced reasoning required"

        {_, _} ->
          "Selected #{provider} - best available option for #{complexity} request"
      end
    end

    defp get_provider_tier(:ollama), do: :local
    defp get_provider_tier(:lm_studio), do: :local
    defp get_provider_tier(:openai), do: :premium
    defp get_provider_tier(:anthropic), do: :premium
    defp get_provider_tier(:gemini), do: :cloud
    defp get_provider_tier(:claude_haiku), do: :cloud
    defp get_provider_tier(_), do: :unknown

    defp get_selection_criteria(request, provider) do
      %{
        complexity_match: provider_suitable_for_request?(provider, request),
        cost_tier: get_provider_tier(provider),
        feature_support: check_feature_support(provider, request.features),
        performance_preference: Map.get(request.preferences, :performance, :balanced)
      }
    end

    defp check_feature_support(provider, features) do
      # Mock feature support - in real implementation, query provider capabilities
      supported_features =
        case provider do
          :openai -> [:streaming, :tools, :vision, :embeddings]
          :anthropic -> [:streaming, :tools, :reasoning]
          :ollama -> [:streaming, :basic]
          :lm_studio -> [:streaming, :basic]
          _ -> []
        end

      Enum.all?(features, fn feature -> feature in supported_features end)
    end

    defp get_attempted_providers do
      # Mock - in real implementation, track attempted providers
      [:ollama, :openai, :anthropic]
    end

    defp get_provider_latency(provider) do
      # Mock latency - in real implementation, query metrics
      case provider do
        :ollama -> "45ms"
        :lm_studio -> "50ms"
        :openai -> "180ms"
        :anthropic -> "220ms"
        _ -> "unknown"
      end
    end

    defp get_provider_availability(provider) do
      # Mock availability - in real implementation, query health status
      case ProviderRegistry.health_check(provider) do
        :ok -> "100%"
        {:error, :high_latency} -> "95%"
        {:error, _} -> "0%"
      end
    end

    defp create_trace_entry(stage, reasoning, provider, metadata) do
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        strategy: __MODULE__,
        stage: stage,
        reasoning: reasoning,
        provider: provider,
        metadata: metadata
      }
    end
  end
end
