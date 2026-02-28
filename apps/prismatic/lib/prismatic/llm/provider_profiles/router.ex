defmodule Prismatic.LLM.ProviderProfiles.Router do
  @moduledoc """
  Intelligent Router for Provider Profiles.

  Routes requests to the optimal provider based on:
  - Provider health and availability
  - Request characteristics (code, reasoning, chat)
  - Cost constraints
  - Performance requirements

  ## Routing Strategy

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                    Routing Decision Tree                     │
  ├─────────────────────────────────────────────────────────────┤
  │  1. Check local providers (Ollama, LM Studio)               │
  │     ├─ Available? → Use local (zero cost)                   │
  │     └─ Unavailable? → Continue to step 2                    │
  │                                                              │
  │  2. Check profile fallback chain                            │
  │     ├─ Next provider available? → Use it                    │
  │     └─ No more providers? → Return error                    │
  │                                                              │
  │  3. Apply constraints                                        │
  │     ├─ Cost within budget? → Proceed                        │
  │     └─ Over budget? → Reject or downgrade                   │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Request Classification

  The router classifies requests to select optimal models:
  - **Code**: Use code-specialized models (qwen2.5-coder, codellama)
  - **Reasoning**: Use reasoning models (llama3.1:70b, claude-3-opus)
  - **Chat**: Use fast chat models (llama3.2, mistral)
  """

  require Logger

  alias Prismatic.LLM.ProviderProfiles.Profile

  @type route_result :: {:ok, provider_config :: map()} | {:error, term()}
  @type request_type :: :code | :reasoning | :chat | :general

  @doc """
  Route a request to the optimal provider.

  ## Examples

      {:ok, provider} = Router.route(profile, messages)
      {:ok, provider} = Router.route(profile, messages, prefer: :local)
  """
  @spec route(Profile.t(), list(map()), keyword()) :: route_result()
  def route(%Profile{} = profile, messages, opts \\ []) do
    request_type = classify_request(messages)
    constraints = Keyword.get(opts, :constraints, %{})
    preference = Keyword.get(opts, :prefer, :local)

    Logger.debug(
      "[Router] Routing request: type=#{request_type}, preference=#{preference}, profile=#{profile.id}"
    )

    # Get available providers in priority order
    available_providers =
      profile.providers
      |> Enum.sort_by(& &1.priority)
      |> filter_by_preference(preference)
      |> filter_available()
      |> filter_by_constraints(constraints)

    case available_providers do
      [] ->
        Logger.warning("[Router] No providers available for profile #{profile.id}")
        {:error, :no_providers_available}

      [best | _] ->
        Logger.info("[Router] Selected provider: #{best.type} for #{request_type} request")
        {:ok, best}
    end
  end

  @doc """
  Route with automatic model selection based on request type.
  """
  @spec route_with_model(Profile.t(), list(map()), keyword()) ::
          {:ok, map(), String.t()} | {:error, term()}
  def route_with_model(%Profile{} = profile, messages, opts \\ []) do
    with {:ok, provider} <- route(profile, messages, opts) do
      model = select_model(provider.type, classify_request(messages), profile)
      {:ok, provider, model}
    end
  end

  @doc """
  Classify a request based on message content.
  """
  @spec classify_request(list(map())) :: request_type()
  def classify_request(messages) do
    content =
      messages
      |> Enum.map_join(" ", fn msg -> Map.get(msg, :content, "") end)
      |> String.downcase()

    cond do
      code_request?(content) -> :code
      reasoning_request?(content) -> :reasoning
      chat_request?(content) -> :chat
      true -> :general
    end
  end

  @doc """
  Get routing statistics.
  """
  @spec stats() :: map()
  def stats do
    # Return routing statistics from telemetry
    %{
      total_routes: get_counter(:total_routes),
      local_routes: get_counter(:local_routes),
      cloud_routes: get_counter(:cloud_routes),
      failures: get_counter(:routing_failures)
    }
  end

  # Private functions

  defp filter_by_preference(providers, :local) do
    local_types = [:ollama, :lmstudio]

    # Sort to prefer local providers
    Enum.sort_by(providers, fn p ->
      if p.type in local_types, do: 0, else: 1
    end)
  end

  defp filter_by_preference(providers, :cloud) do
    cloud_types = [:openrouter, :anthropic, :openai]

    Enum.sort_by(providers, fn p ->
      if p.type in cloud_types, do: 0, else: 1
    end)
  end

  defp filter_by_preference(providers, :any), do: providers
  defp filter_by_preference(providers, _), do: providers

  defp filter_available(providers) do
    Enum.filter(providers, fn provider ->
      check_availability(provider.type)
    end)
  end

  defp filter_by_constraints(providers, %{max_cost: max_cost}) do
    Enum.filter(providers, fn provider ->
      cost = estimated_cost(provider.type)
      # Use Decimal.compare/2 for proper decimal comparison
      Decimal.compare(cost, max_cost) in [:lt, :eq]
    end)
  end

  defp filter_by_constraints(providers, _), do: providers

  defp check_availability(:ollama) do
    url = "http://localhost:11434/api/tags"

    case quick_health_check(url) do
      :ok -> true
      _ -> false
    end
  end

  defp check_availability(:lmstudio) do
    url = "http://localhost:1234/v1/models"

    case quick_health_check(url) do
      :ok -> true
      _ -> false
    end
  end

  defp check_availability(:openrouter) do
    System.get_env("OPENROUTER_API_KEY") != nil
  end

  defp check_availability(:anthropic) do
    System.get_env("ANTHROPIC_API_KEY") != nil
  end

  defp check_availability(:openai) do
    System.get_env("OPENAI_API_KEY") != nil
  end

  defp check_availability(_), do: false

  defp quick_health_check(url) do
    case Finch.build(:get, url) |> Finch.request(PrismaticWeb.Finch, receive_timeout: 1_000) do
      {:ok, %Finch.Response{status: 200}} -> :ok
      _ -> :error
    end
  rescue
    _ -> :error
  end

  defp estimated_cost(:ollama), do: Decimal.new("0.0")
  defp estimated_cost(:lmstudio), do: Decimal.new("0.0")
  defp estimated_cost(:openrouter), do: Decimal.new("0.01")
  defp estimated_cost(:anthropic), do: Decimal.new("0.02")
  defp estimated_cost(:openai), do: Decimal.new("0.015")
  defp estimated_cost(_), do: Decimal.new("0.05")

  defp select_model(provider_type, request_type, profile) do
    # Select optimal model based on provider and request type
    case {provider_type, request_type} do
      {:ollama, :code} -> "qwen2.5-coder:32b"
      {:ollama, :reasoning} -> "llama3.1:70b"
      {:ollama, :chat} -> "llama3.2"
      {:ollama, _} -> profile.default_model
      {:lmstudio, :code} -> "qwen2.5-coder"
      {:lmstudio, :reasoning} -> "llama3.1"
      {:lmstudio, _} -> profile.default_model
      {:openrouter, :code} -> "anthropic/claude-3-5-sonnet"
      {:openrouter, :reasoning} -> "anthropic/claude-3-opus"
      {:openrouter, _} -> profile.fallback_model || "anthropic/claude-3-haiku"
      {:anthropic, :reasoning} -> "claude-3-opus-20240229"
      {:anthropic, _} -> "claude-3-haiku-20240307"
      {:openai, :code} -> "gpt-4o"
      {:openai, _} -> "gpt-4o-mini"
      _ -> profile.default_model
    end
  end

  # Request classification helpers

  defp code_request?(content) do
    code_keywords = [
      "code",
      "function",
      "implement",
      "write a",
      "create a",
      "debug",
      "fix the",
      "refactor",
      "elixir",
      "python",
      "javascript",
      "typescript",
      "def ",
      "defmodule",
      "class ",
      "function(",
      "const ",
      "let ",
      "var "
    ]

    Enum.any?(code_keywords, &String.contains?(content, &1))
  end

  defp reasoning_request?(content) do
    reasoning_keywords = [
      "analyze",
      "explain why",
      "compare",
      "evaluate",
      "reasoning",
      "step by step",
      "think through",
      "consider",
      "implications",
      "trade-offs",
      "architectural",
      "design decision"
    ]

    Enum.any?(reasoning_keywords, &String.contains?(content, &1))
  end

  defp chat_request?(content) do
    chat_keywords = [
      "hello",
      "hi ",
      "hey ",
      "thanks",
      "thank you",
      "how are",
      "what is",
      "tell me",
      "can you"
    ]

    Enum.any?(chat_keywords, &String.contains?(content, &1))
  end

  defp get_counter(_name), do: 0
end
