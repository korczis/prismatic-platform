defmodule PrismaticAiRouter.CapabilityMatcher do
  @moduledoc """
  Intelligent capability matching system that maps task requirements to AI model capabilities.

  This module analyzes task characteristics and requirements to find AI models that can
  successfully handle the request. It supports both explicit capability matching
  (when requirements are specified) and intelligent capability inference
  (when requirements are derived from task analysis).

  ## Capability Types

  ### Core Capabilities
  - `:chat` - Basic conversational abilities
  - `:code` - Code generation and programming assistance
  - `:analysis` - Deep analytical reasoning
  - `:reasoning` - Logical reasoning and inference
  - `:embeddings` - Vector embedding generation
  - `:function_calling` - Function/tool calling capabilities

  ### Advanced Capabilities
  - `:vision` - Image understanding and analysis
  - `:multilingual` - Multiple language support
  - `:mathematical` - Mathematical reasoning and calculation
  - `:creative` - Creative writing and content generation
  - `:summarization` - Text summarization abilities
  - `:translation` - Language translation

  ### Domain-Specific Capabilities
  - `:osint` - OSINT analysis and intelligence gathering
  - `:legal` - Legal document analysis
  - `:medical` - Medical text understanding
  - `:financial` - Financial analysis
  - `:scientific` - Scientific reasoning and analysis

  ## Architecture

  The CapabilityMatcher uses a multi-stage approach:

  1. **Requirement Analysis** - Extract explicit and implicit requirements
  2. **Capability Inference** - Derive required capabilities from task context
  3. **Model Database Query** - Find models with matching capabilities
  4. **Compatibility Scoring** - Score matches based on capability strength
  5. **Constraint Filtering** - Apply performance and cost constraints

  ## Example Usage

  ```elixir
  # Find models for code generation
  {:ok, models} = CapabilityMatcher.find_matching_models(
    performance_tracker,
    [:code, :reasoning],
    %{task: "Generate REST API endpoint", complexity: :moderate}
  )

  # Find models with domain-specific capabilities
  {:ok, models} = CapabilityMatcher.find_matching_models(
    performance_tracker,
    [:osint, :analysis, :reasoning],
    %{
      task: "OSINT investigation analysis",
      domain: :intelligence,
      constraints: %{quality_requirement: :excellent}
    }
  )
  ```
  """

  require Logger
  alias PrismaticAiRouter.PerformanceTracker

  @type capability :: atom()
  @type model_info :: %{
          provider: atom(),
          name: String.t(),
          capabilities: [capability()],
          performance_tier: :basic | :standard | :premium | :elite,
          cost_tier: :free | :low | :medium | :premium,
          specialty_domains: [atom()]
        }
  @type matching_result :: {:ok, [model_info()]} | {:error, term()}

  # Model capability database
  @model_capabilities %{
    # Ollama Models (Local)
    ollama: %{
      "qwen3-coder" => %{
        capabilities: [:chat, :code, :reasoning, :analysis],
        performance_tier: :standard,
        cost_tier: :free,
        specialty_domains: [:programming, :technical_writing],
        strength_scores: %{
          code: 0.92,
          reasoning: 0.85,
          analysis: 0.80,
          chat: 0.88
        }
      },
      "deepseek-coder" => %{
        capabilities: [:chat, :code, :reasoning, :mathematical],
        performance_tier: :standard,
        cost_tier: :free,
        specialty_domains: [:programming, :algorithms],
        strength_scores: %{
          code: 0.94,
          reasoning: 0.88,
          mathematical: 0.86,
          chat: 0.82
        }
      },
      "llama3" => %{
        capabilities: [:chat, :reasoning, :analysis, :creative, :multilingual],
        performance_tier: :standard,
        cost_tier: :free,
        specialty_domains: [:general, :creative_writing],
        strength_scores: %{
          chat: 0.90,
          reasoning: 0.82,
          analysis: 0.78,
          creative: 0.88,
          multilingual: 0.75
        }
      },
      "gpt-oss:20b" => %{
        capabilities: [:chat, :reasoning, :analysis, :code, :mathematical],
        performance_tier: :premium,
        cost_tier: :free,
        specialty_domains: [:general, :research],
        strength_scores: %{
          reasoning: 0.91,
          analysis: 0.89,
          code: 0.86,
          mathematical: 0.88,
          chat: 0.90
        }
      }
    },

    # Anthropic Models (Cloud)
    anthropic: %{
      "claude-3-haiku" => %{
        capabilities: [:chat, :reasoning, :analysis, :function_calling, :multilingual],
        performance_tier: :standard,
        cost_tier: :low,
        specialty_domains: [:general, :customer_service],
        strength_scores: %{
          chat: 0.88,
          reasoning: 0.85,
          analysis: 0.82,
          function_calling: 0.90,
          multilingual: 0.85
        }
      },
      "claude-3-sonnet" => %{
        capabilities: [
          :chat,
          :reasoning,
          :analysis,
          :code,
          :vision,
          :function_calling,
          :creative,
          :multilingual
        ],
        performance_tier: :premium,
        cost_tier: :medium,
        specialty_domains: [:general, :research, :creative_writing],
        strength_scores: %{
          reasoning: 0.94,
          analysis: 0.93,
          code: 0.88,
          vision: 0.92,
          function_calling: 0.94,
          creative: 0.92,
          chat: 0.94,
          multilingual: 0.90
        }
      },
      "claude-3-opus" => %{
        capabilities: [
          :chat,
          :reasoning,
          :analysis,
          :code,
          :vision,
          :function_calling,
          :creative,
          :multilingual,
          :mathematical,
          :scientific
        ],
        performance_tier: :elite,
        cost_tier: :premium,
        specialty_domains: [:research, :scientific_analysis, :complex_reasoning],
        strength_scores: %{
          reasoning: 0.97,
          analysis: 0.96,
          code: 0.92,
          vision: 0.94,
          function_calling: 0.96,
          creative: 0.95,
          mathematical: 0.94,
          scientific: 0.96,
          chat: 0.96,
          multilingual: 0.93
        }
      }
    },

    # OpenAI Models (Cloud)
    openai: %{
      "gpt-3.5-turbo" => %{
        capabilities: [:chat, :reasoning, :analysis, :code, :function_calling],
        performance_tier: :standard,
        cost_tier: :low,
        specialty_domains: [:general, :customer_service],
        strength_scores: %{
          chat: 0.88,
          reasoning: 0.82,
          analysis: 0.80,
          code: 0.85,
          function_calling: 0.88
        }
      },
      "gpt-4" => %{
        capabilities: [
          :chat,
          :reasoning,
          :analysis,
          :code,
          :vision,
          :function_calling,
          :mathematical,
          :creative
        ],
        performance_tier: :premium,
        cost_tier: :premium,
        specialty_domains: [:general, :research, :programming],
        strength_scores: %{
          reasoning: 0.93,
          analysis: 0.91,
          code: 0.90,
          vision: 0.89,
          function_calling: 0.92,
          mathematical: 0.91,
          creative: 0.88,
          chat: 0.92
        }
      },
      "gpt-4-turbo" => %{
        capabilities: [
          :chat,
          :reasoning,
          :analysis,
          :code,
          :vision,
          :function_calling,
          :mathematical,
          :creative,
          :multilingual
        ],
        performance_tier: :premium,
        cost_tier: :medium,
        specialty_domains: [:general, :research, :programming, :multimodal],
        strength_scores: %{
          reasoning: 0.94,
          analysis: 0.92,
          code: 0.91,
          vision: 0.91,
          function_calling: 0.93,
          mathematical: 0.92,
          creative: 0.90,
          chat: 0.93,
          multilingual: 0.88
        }
      }
    }
  }

  # Domain-specific capability requirements
  @domain_capabilities %{
    osint: [:analysis, :reasoning, :function_calling],
    academy: [:chat, :reasoning, :creative, :multilingual],
    aiad: [:reasoning, :analysis, :function_calling],
    intelligence: [:analysis, :reasoning, :osint],
    programming: [:code, :reasoning, :analysis],
    research: [:analysis, :reasoning, :mathematical, :scientific],
    creative: [:creative, :chat, :reasoning],
    multilingual: [:multilingual, :chat, :translation]
  }

  @doc """
  Find AI models that match the specified capabilities and request requirements.

  ## Parameters

  - `performance_tracker` - PID of the performance tracker process
  - `required_capabilities` - List of required capabilities
  - `request` - Request map with additional context

  ## Returns

  - `{:ok, models}` - List of matching model info maps
  - `{:error, reason}` - No models found or error occurred

  ## Examples

      # Basic capability matching
      {:ok, models} = CapabilityMatcher.find_matching_models(
        tracker_pid,
        [:code, :reasoning],
        %{task: "Generate function"}
      )

      # With domain context
      {:ok, models} = CapabilityMatcher.find_matching_models(
        tracker_pid,
        [:analysis],
        %{
          task: "OSINT analysis",
          domain: :intelligence,
          complexity: :high
        }
      )
  """
  @spec find_matching_models(pid(), [capability()], map()) :: matching_result()
  def find_matching_models(performance_tracker, required_capabilities, request) do
    try do
      # Enhance capabilities with domain-specific requirements
      enhanced_capabilities = enhance_capabilities_from_context(required_capabilities, request)

      # Find all models with matching capabilities
      candidate_models = find_candidate_models(enhanced_capabilities)

      if Enum.empty?(candidate_models) do
        {:error, :no_models_with_capabilities}
      else
        # Filter by constraints
        filtered_models = apply_constraints(candidate_models, request)

        # Score models based on capability strength and performance
        scored_models =
          score_models(filtered_models, enhanced_capabilities, performance_tracker, request)

        # Sort by score (highest first) and return
        sorted_models = Enum.sort_by(scored_models, & &1.match_score, :desc)

        Logger.debug(
          "[CapabilityMatcher] Found #{length(sorted_models)} matching models for capabilities: #{inspect(enhanced_capabilities)}"
        )

        {:ok, sorted_models}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("[CapabilityMatcher] Error finding models: #{inspect(error)}")
        {:error, {:matching_error, error}}
    end
  end

  @doc """
  Get capability information for a specific model.

  ## Parameters

  - `provider` - Provider atom (:ollama, :anthropic, :openai)
  - `model_name` - Model name string

  ## Returns

  - `{:ok, capabilities}` - Model capability information
  - `{:error, :not_found}` - Model not found

  ## Example

      {:ok, info} = CapabilityMatcher.get_model_capabilities(:ollama, "qwen3-coder")
      # => {:ok, %{capabilities: [:chat, :code, :reasoning, :analysis], ...}}
  """
  @spec get_model_capabilities(atom(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_model_capabilities(provider, model_name) do
    case get_in(@model_capabilities, [provider, model_name]) do
      nil -> {:error, :not_found}
      capabilities -> {:ok, capabilities}
    end
  end

  @doc """
  List all available capabilities across all models.

  ## Returns

  List of all capability atoms supported by at least one model.

  ## Example

      capabilities = CapabilityMatcher.list_all_capabilities()
      # => [:chat, :code, :reasoning, :analysis, :vision, ...]
  """
  @spec list_all_capabilities() :: [capability()]
  def list_all_capabilities do
    @model_capabilities
    |> Enum.flat_map(fn {_provider, models} ->
      Enum.flat_map(models, fn {_name, info} ->
        Map.get(info, :capabilities, [])
      end)
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @doc """
  Find models by performance tier.

  ## Parameters

  - `tier` - Performance tier (:basic, :standard, :premium, :elite)

  ## Returns

  List of models in the specified performance tier.

  ## Example

      premium_models = CapabilityMatcher.find_models_by_tier(:premium)
      # => [%{provider: :anthropic, name: "claude-3-sonnet", ...}, ...]
  """
  @spec find_models_by_tier(:basic | :standard | :premium | :elite) :: [model_info()]
  def find_models_by_tier(tier) do
    @model_capabilities
    |> Enum.flat_map(fn {provider, models} ->
      Enum.filter(models, fn {_name, info} ->
        Map.get(info, :performance_tier) == tier
      end)
      |> Enum.map(fn {name, info} ->
        Map.merge(info, %{provider: provider, name: name})
      end)
    end)
  end

  @doc """
  Get domain-specific capability requirements.

  ## Parameters

  - `domain` - Domain atom (:osint, :academy, :aiad, etc.)

  ## Returns

  List of capabilities typically required for the domain.

  ## Example

      caps = CapabilityMatcher.get_domain_capabilities(:osint)
      # => [:analysis, :reasoning, :function_calling]
  """
  @spec get_domain_capabilities(atom()) :: [capability()]
  def get_domain_capabilities(domain) do
    Map.get(@domain_capabilities, domain, [])
  end

  # Private Implementation

  defp enhance_capabilities_from_context(base_capabilities, request) do
    # Add domain-specific capabilities
    domain_caps =
      case Map.get(request, :domain) do
        nil -> []
        domain -> get_domain_capabilities(domain)
      end

    # Add capabilities based on task analysis
    task_caps = infer_capabilities_from_task(request)

    # Add capabilities based on complexity
    complexity_caps = infer_capabilities_from_complexity(request)

    # Combine and deduplicate
    (base_capabilities ++ domain_caps ++ task_caps ++ complexity_caps)
    |> Enum.uniq()
  end

  defp infer_capabilities_from_task(request) do
    task = Map.get(request, :task, "")
    task_type = Map.get(request, :task_type, :general)

    # Infer from task type
    type_capabilities =
      case task_type do
        :code -> [:code, :reasoning]
        :analysis -> [:analysis, :reasoning]
        :translation -> [:multilingual, :translation]
        :intelligence -> [:analysis, :reasoning, :osint]
        :education -> [:chat, :creative, :reasoning]
        :mathematical -> [:mathematical, :reasoning]
        _ -> []
      end

    # Infer from task content keywords
    keyword_capabilities =
      cond do
        String.contains?(String.downcase(task), ["vision", "image", "visual"]) ->
          [:vision]

        String.contains?(String.downcase(task), ["function", "tool", "api"]) ->
          [:function_calling]

        String.contains?(String.downcase(task), ["embed", "vector", "similarity"]) ->
          [:embeddings]

        String.contains?(String.downcase(task), ["creative", "story", "write"]) ->
          [:creative]

        String.contains?(String.downcase(task), ["math", "calculate", "formula"]) ->
          [:mathematical]

        true ->
          []
      end

    type_capabilities ++ keyword_capabilities
  end

  defp infer_capabilities_from_complexity(request) do
    complexity = Map.get(request, :complexity, :simple)

    case complexity do
      :simple -> [:chat]
      :moderate -> [:chat, :reasoning]
      :complex -> [:reasoning, :analysis]
    end
  end

  defp find_candidate_models(required_capabilities) do
    @model_capabilities
    |> Enum.flat_map(fn {provider, models} ->
      Enum.filter(models, fn {_name, info} ->
        model_capabilities = Map.get(info, :capabilities, [])

        Enum.all?(required_capabilities, fn cap ->
          cap in model_capabilities
        end)
      end)
      |> Enum.map(fn {name, info} ->
        Map.merge(info, %{provider: provider, name: name})
      end)
    end)
  end

  defp apply_constraints(models, request) do
    constraints = Map.get(request, :constraints, %{})

    models
    |> apply_cost_constraints(constraints)
    |> apply_performance_constraints(constraints)
    |> apply_quality_constraints(constraints)
  end

  defp apply_cost_constraints(models, constraints) do
    case Map.get(constraints, :max_cost_usd) do
      nil ->
        models

      max_cost when max_cost <= 0.001 ->
        # Very low cost - only free models
        Enum.filter(models, fn model ->
          Map.get(model, :cost_tier) == :free
        end)

      max_cost when max_cost <= 0.01 ->
        # Low cost - free and low-cost models
        Enum.filter(models, fn model ->
          Map.get(model, :cost_tier) in [:free, :low]
        end)

      _max_cost ->
        # Higher budget - all models acceptable
        models
    end
  end

  defp apply_performance_constraints(models, constraints) do
    case Map.get(constraints, :max_latency_ms) do
      nil ->
        models

      max_latency when max_latency < 2000 ->
        # Very low latency - prefer local models
        Enum.filter(models, fn model ->
          Map.get(model, :provider) == :ollama or
            Map.get(model, :performance_tier) in [:premium, :elite]
        end)

      _max_latency ->
        # Normal latency requirements
        models
    end
  end

  defp apply_quality_constraints(models, constraints) do
    case Map.get(constraints, :quality_requirement) do
      nil ->
        models

      # All models acceptable
      :good ->
        models

      :excellent ->
        # Filter for premium and elite models
        Enum.filter(models, fn model ->
          Map.get(model, :performance_tier) in [:premium, :elite]
        end)

      :exceptional ->
        # Only elite models
        Enum.filter(models, fn model ->
          Map.get(model, :performance_tier) == :elite
        end)

      _ ->
        models
    end
  end

  defp score_models(models, required_capabilities, performance_tracker, request) do
    Enum.map(models, fn model ->
      # Calculate capability match score
      capability_score = calculate_capability_score(model, required_capabilities)

      # Get performance metrics from performance tracker
      performance_score = get_performance_score(model, performance_tracker)

      # Calculate context bonus
      context_score = calculate_context_score(model, request)

      # Calculate final match score
      match_score = capability_score * 0.5 + performance_score * 0.3 + context_score * 0.2

      Map.put(model, :match_score, match_score)
    end)
  end

  defp calculate_capability_score(model, required_capabilities) do
    model_capabilities = Map.get(model, :capabilities, [])
    strength_scores = Map.get(model, :strength_scores, %{})

    # Calculate weighted capability score
    capability_scores =
      Enum.map(required_capabilities, fn cap ->
        if cap in model_capabilities do
          # Default strength if not specified
          Map.get(strength_scores, cap, 0.8)
        else
          # Should not happen due to pre-filtering
          0.0
        end
      end)

    if Enum.empty?(capability_scores) do
      0.0
    else
      Enum.sum(capability_scores) / length(capability_scores)
    end
  end

  defp get_performance_score(model, performance_tracker) do
    # Get historical performance metrics
    case PerformanceTracker.get_model_metrics(
           performance_tracker,
           "#{model.provider}/#{model.name}",
           time_range: :last_week
         ) do
      {:ok, metrics} ->
        # Calculate composite performance score
        latency_score = calculate_latency_score(Map.get(metrics, :avg_latency_ms, 2000))
        accuracy_score = Map.get(metrics, :accuracy_score, 0.85)
        reliability_score = Map.get(metrics, :success_rate, 0.95)

        (latency_score + accuracy_score + reliability_score) / 3

      {:error, _} ->
        # No historical data - use tier-based score
        case Map.get(model, :performance_tier) do
          :elite -> 0.95
          :premium -> 0.85
          :standard -> 0.75
          :basic -> 0.65
          _ -> 0.70
        end
    end
  end

  defp calculate_latency_score(latency_ms) do
    # Higher score for lower latency
    cond do
      latency_ms < 500 -> 1.0
      latency_ms < 1000 -> 0.9
      latency_ms < 2000 -> 0.8
      latency_ms < 5000 -> 0.6
      true -> 0.4
    end
  end

  defp calculate_context_score(model, request) do
    base_score = 0.5

    # Bonus for domain specialization
    domain_bonus =
      case Map.get(request, :domain) do
        nil ->
          0.0

        domain ->
          specialty_domains = Map.get(model, :specialty_domains, [])

          if domain in specialty_domains do
            0.2
          else
            0.0
          end
      end

    # Bonus for task type match
    task_bonus =
      case Map.get(request, :task_type) do
        nil ->
          0.0

        :code ->
          if :programming in Map.get(model, :specialty_domains, []) do
            0.15
          else
            0.0
          end

        :analysis ->
          if :research in Map.get(model, :specialty_domains, []) do
            0.15
          else
            0.0
          end

        _ ->
          0.0
      end

    # Complexity alignment bonus
    complexity_bonus =
      case Map.get(request, :complexity) do
        # All models handle simple tasks well
        :simple ->
          0.1

        :moderate ->
          case Map.get(model, :performance_tier) do
            tier when tier in [:standard, :premium, :elite] -> 0.1
            _ -> 0.0
          end

        :complex ->
          case Map.get(model, :performance_tier) do
            tier when tier in [:premium, :elite] -> 0.15
            # Penalty for using basic models on complex tasks
            _ -> -0.1
          end

        _ ->
          0.0
      end

    base_score + domain_bonus + task_bonus + complexity_bonus
  end
end
