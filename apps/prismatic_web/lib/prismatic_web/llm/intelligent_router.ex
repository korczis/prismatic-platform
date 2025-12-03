defmodule PrismaticWeb.LLM.IntelligentRouter do
  @moduledoc """
  Intelligent LLM Model Router for Task-Optimized Model Selection.

  Automatically selects the best LLM model based on:
  - Task type (OSINT, coding, analysis, creative, etc.)
  - Cost efficiency requirements
  - Performance requirements (speed vs quality)
  - Model availability and account status

  ## Task Categories

  - `:osint` - OSINT investigations, entity extraction, source analysis
  - `:coding` - Code generation, debugging, refactoring
  - `:analysis` - Data analysis, reasoning, complex problem solving
  - `:creative` - Creative writing, brainstorming, ideation
  - `:chat` - General conversation, Q&A
  - `:summarization` - Text summarization, report generation
  - `:translation` - Language translation tasks

  ## Usage

      # Auto-select best model for OSINT task
      {:ok, model, provider} = IntelligentRouter.route(:osint, "Extract entities from this document")

      # With explicit preferences
      {:ok, model, provider} = IntelligentRouter.route(:analysis, query,
        prefer_speed: true,
        max_cost_per_1k: 0.01
      )

      # Get recommendations without routing
      recommendations = IntelligentRouter.recommend_models(:osint)
  """

  alias PrismaticWeb.LLM.TokenPool

  require Logger

  @type task_type ::
          :osint | :coding | :analysis | :creative | :chat | :summarization | :translation
  @type model_spec :: %{
          id: String.t(),
          provider: atom(),
          cost_per_1k_input: float(),
          cost_per_1k_output: float(),
          context_window: non_neg_integer(),
          strengths: [atom()],
          speed: :fast | :medium | :slow,
          quality: :premium | :standard | :economy
        }

  # Model specifications with capabilities and costs
  # Costs are per 1K tokens (approximate as of Dec 2025)
  @model_specs %{
    # Premium models - best quality
    "anthropic/claude-3-opus" => %{
      id: "anthropic/claude-3-opus",
      provider: :openrouter,
      cost_per_1k_input: 0.015,
      cost_per_1k_output: 0.075,
      context_window: 200_000,
      strengths: [:analysis, :coding, :osint, :creative],
      speed: :slow,
      quality: :premium
    },
    "anthropic/claude-3.5-sonnet" => %{
      id: "anthropic/claude-3.5-sonnet",
      provider: :openrouter,
      cost_per_1k_input: 0.003,
      cost_per_1k_output: 0.015,
      context_window: 200_000,
      strengths: [:coding, :analysis, :osint, :creative, :chat],
      speed: :medium,
      quality: :premium
    },
    "openai/gpt-4o" => %{
      id: "openai/gpt-4o",
      provider: :openrouter,
      cost_per_1k_input: 0.005,
      cost_per_1k_output: 0.015,
      context_window: 128_000,
      strengths: [:analysis, :coding, :creative, :chat],
      speed: :medium,
      quality: :premium
    },

    # Standard models - good balance
    "anthropic/claude-3-haiku" => %{
      id: "anthropic/claude-3-haiku",
      provider: :openrouter,
      cost_per_1k_input: 0.00025,
      cost_per_1k_output: 0.00125,
      context_window: 200_000,
      strengths: [:chat, :summarization, :translation],
      speed: :fast,
      quality: :standard
    },
    "openai/gpt-4o-mini" => %{
      id: "openai/gpt-4o-mini",
      provider: :openrouter,
      cost_per_1k_input: 0.00015,
      cost_per_1k_output: 0.0006,
      context_window: 128_000,
      strengths: [:chat, :summarization, :coding],
      speed: :fast,
      quality: :standard
    },
    "google/gemini-pro" => %{
      id: "google/gemini-pro",
      provider: :openrouter,
      cost_per_1k_input: 0.00025,
      cost_per_1k_output: 0.0005,
      context_window: 32_000,
      strengths: [:analysis, :chat, :translation],
      speed: :fast,
      quality: :standard
    },

    # Economy models - cost effective
    "meta-llama/llama-3.1-70b-instruct" => %{
      id: "meta-llama/llama-3.1-70b-instruct",
      provider: :openrouter,
      cost_per_1k_input: 0.0004,
      cost_per_1k_output: 0.0004,
      context_window: 131_000,
      strengths: [:chat, :coding, :analysis],
      speed: :medium,
      quality: :standard
    },
    "meta-llama/llama-3.1-8b-instruct" => %{
      id: "meta-llama/llama-3.1-8b-instruct",
      provider: :openrouter,
      cost_per_1k_input: 0.00006,
      cost_per_1k_output: 0.00006,
      context_window: 131_000,
      strengths: [:chat, :summarization],
      speed: :fast,
      quality: :economy
    },
    "mistralai/mistral-large" => %{
      id: "mistralai/mistral-large",
      provider: :openrouter,
      cost_per_1k_input: 0.002,
      cost_per_1k_output: 0.006,
      context_window: 128_000,
      strengths: [:coding, :analysis, :chat],
      speed: :medium,
      quality: :standard
    }
  }

  # Task-to-model priority mappings
  @task_model_priorities %{
    osint: [
      "anthropic/claude-3.5-sonnet",
      "anthropic/claude-3-opus",
      "openai/gpt-4o",
      "google/gemini-pro"
    ],
    coding: [
      "anthropic/claude-3.5-sonnet",
      "openai/gpt-4o",
      "anthropic/claude-3-opus",
      "mistralai/mistral-large"
    ],
    analysis: [
      "anthropic/claude-3-opus",
      "anthropic/claude-3.5-sonnet",
      "openai/gpt-4o",
      "google/gemini-pro"
    ],
    creative: [
      "anthropic/claude-3-opus",
      "anthropic/claude-3.5-sonnet",
      "openai/gpt-4o"
    ],
    chat: [
      "anthropic/claude-3-haiku",
      "openai/gpt-4o-mini",
      "meta-llama/llama-3.1-8b-instruct"
    ],
    summarization: [
      "anthropic/claude-3-haiku",
      "openai/gpt-4o-mini",
      "google/gemini-pro"
    ],
    translation: [
      "google/gemini-pro",
      "anthropic/claude-3-haiku",
      "openai/gpt-4o-mini"
    ]
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Routes a query to the optimal model based on task type and preferences.

  ## Options

  - `:prefer_speed` - Prefer faster models (default: false)
  - `:prefer_quality` - Prefer higher quality models (default: false)
  - `:max_cost_per_1k` - Maximum cost per 1K tokens (default: nil)
  - `:min_context` - Minimum context window required (default: nil)
  - `:fallback_enabled` - Enable fallback to alternative models (default: true)

  ## Examples

      {:ok, model, provider} = IntelligentRouter.route(:osint, "query")
      {:ok, model, provider} = IntelligentRouter.route(:coding, "query", prefer_speed: true)
  """
  @spec route(task_type(), String.t(), keyword()) ::
          {:ok, String.t(), atom()} | {:error, atom()}
  def route(task_type, _query, opts \\ []) do
    prefer_speed = Keyword.get(opts, :prefer_speed, false)
    prefer_quality = Keyword.get(opts, :prefer_quality, false)
    max_cost = Keyword.get(opts, :max_cost_per_1k)
    min_context = Keyword.get(opts, :min_context)
    fallback_enabled = Keyword.get(opts, :fallback_enabled, true)

    # Get priority list for task
    priority_models = Map.get(@task_model_priorities, task_type, @task_model_priorities.chat)

    # Filter by constraints
    candidates =
      priority_models
      |> Enum.map(&Map.get(@model_specs, &1))
      |> Enum.reject(&is_nil/1)
      |> filter_by_cost(max_cost)
      |> filter_by_context(min_context)
      |> sort_by_preferences(prefer_speed, prefer_quality)

    # Try to get a token and select model
    select_available_model(candidates, fallback_enabled)
  end

  @doc """
  Returns model recommendations for a task type without routing.
  """
  @spec recommend_models(task_type()) :: [model_spec()]
  def recommend_models(task_type) do
    priority_models = Map.get(@task_model_priorities, task_type, @task_model_priorities.chat)

    priority_models
    |> Enum.map(&Map.get(@model_specs, &1))
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Returns information about a specific model.
  """
  @spec model_info(String.t()) :: {:ok, model_spec()} | {:error, :not_found}
  def model_info(model_id) do
    case Map.get(@model_specs, model_id) do
      nil -> {:error, :not_found}
      spec -> {:ok, spec}
    end
  end

  @doc """
  Lists all available models.
  """
  @spec list_models() :: [model_spec()]
  def list_models do
    Map.values(@model_specs)
  end

  @doc """
  Returns the optimal model for OSINT tasks specifically.

  OSINT tasks require:
  - Strong entity extraction
  - Multi-language support
  - Large context window (for documents)
  - High accuracy (verification critical)
  """
  @spec osint_optimal() :: {:ok, String.t(), atom()} | {:error, atom()}
  def osint_optimal do
    route(:osint, "", prefer_quality: true)
  end

  @doc """
  Returns the fastest available model for quick tasks.
  """
  @spec fastest_available() :: {:ok, String.t(), atom()} | {:error, atom()}
  def fastest_available do
    route(:chat, "", prefer_speed: true)
  end

  @doc """
  Returns the most cost-effective model.
  """
  @spec cheapest_available() :: {:ok, String.t(), atom()} | {:error, atom()}
  def cheapest_available do
    route(:chat, "", max_cost_per_1k: 0.001)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp filter_by_cost(models, nil), do: models

  defp filter_by_cost(models, max_cost) do
    Enum.filter(models, fn model ->
      model.cost_per_1k_input <= max_cost
    end)
  end

  defp filter_by_context(models, nil), do: models

  defp filter_by_context(models, min_context) do
    Enum.filter(models, fn model ->
      model.context_window >= min_context
    end)
  end

  defp sort_by_preferences(models, prefer_speed, prefer_quality) do
    cond do
      prefer_speed ->
        Enum.sort_by(models, fn model ->
          case model.speed do
            :fast -> 0
            :medium -> 1
            :slow -> 2
          end
        end)

      prefer_quality ->
        Enum.sort_by(models, fn model ->
          case model.quality do
            :premium -> 0
            :standard -> 1
            :economy -> 2
          end
        end)

      true ->
        # Default: maintain priority order
        models
    end
  end

  defp select_available_model([], _fallback_enabled) do
    {:error, :no_models_available}
  end

  defp select_available_model([model | rest], fallback_enabled) do
    case TokenPool.get_token(model.provider) do
      {:ok, _token} ->
        Logger.debug("[IntelligentRouter] Selected model: #{model.id}")
        {:ok, model.id, model.provider}

      {:error, _reason} when fallback_enabled ->
        Logger.debug("[IntelligentRouter] Model #{model.id} unavailable, trying fallback")
        select_available_model(rest, fallback_enabled)

      {:error, reason} ->
        {:error, reason}
    end
  end
end
