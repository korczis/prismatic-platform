defmodule PrismaticAiEvolution.Core.LanguageModel do
  @moduledoc """
  Core Language Model interface for AI-powered platform evolution.

  Provides a unified interface to multiple AI providers (Claude, Ollama, OpenAI)
  with intelligent routing, fallback strategies, and performance optimization.

  ## Features

  ### Multi-Provider Support
  - **Anthropic Claude**: Primary provider for code analysis and generation
  - **Local Ollama**: On-premises inference for sensitive operations
  - **OpenAI**: Alternative cloud provider with GPT models
  - **Custom Models**: Support for domain-specific fine-tuned models

  ### Intelligent Routing
  - **Task-Based Routing**: Routes requests to optimal provider based on task type
  - **Load Balancing**: Distributes load across available providers
  - **Fallback Strategy**: Automatic fallback when primary provider is unavailable
  - **Cost Optimization**: Routes to most cost-effective provider for task

  ### Performance Optimization
  - **Connection Pooling**: Maintains persistent connections to providers
  - **Request Batching**: Batches compatible requests for efficiency
  - **Response Caching**: Caches responses for repeated queries
  - **Streaming Support**: Supports streaming responses for real-time feedback

  ### Safety and Control
  - **Rate Limiting**: Respects provider rate limits with intelligent backoff
  - **Content Filtering**: Filters sensitive content from requests and responses
  - **Token Management**: Tracks and optimizes token usage across providers
  - **Error Recovery**: Robust error handling with automatic retry logic

  ## Architecture

  ```
  LanguageModel GenServer
  ├── Provider.Claude (API client)
  ├── Provider.Ollama (Local inference)
  ├── Provider.OpenAI (API client)
  ├── Router (Intelligent request routing)
  ├── Cache (Response caching)
  └── RateLimiter (Request throttling)
  ```

  ## Usage Examples

      # Code analysis request
      source_code = \"\"\"
        defmodule MyModule do
          def process(data) do
            # Complex logic here
          end
        end
      \"\"\"
      {:ok, analysis} = LanguageModel.analyze_code(source_code, task: :code_analysis)

      # Code generation request
      {:ok, code} = LanguageModel.generate_code(
        "Create a GenServer for user session management",
        context: %{pattern: :genserver, domain: :session_management}
      )

      # Type inference request
      {:ok, types} = LanguageModel.infer_types(
        function_source,
        context: %{module: MyModule, calling_patterns: [...]}
      )

  ## Configuration

      config :prismatic_ai_evolution, :language_model,
        # Provider Configuration
        providers: [:claude, :ollama],
        primary_provider: :claude,

        # Claude Configuration
        claude_api_key: System.get_env("CLAUDE_API_KEY"),
        claude_model: "claude-3-5-sonnet-20241022",
        claude_max_tokens: 8192,

        # Ollama Configuration
        ollama_base_url: "http://localhost:11434",
        ollama_model: "codellama:13b",
        ollama_timeout: 120_000,

        # OpenAI Configuration (optional)
        openai_api_key: System.get_env("OPENAI_API_KEY"),
        openai_model: "gpt-4-turbo",

        # Performance Settings
        connection_pool_size: 10,
        max_retries: 3,
        request_timeout: 60_000,
        enable_caching: true,
        cache_ttl: 3600
  """

  use GenServer

  alias PrismaticAiEvolution.Core.LanguageModel.Provider
  alias PrismaticAiEvolution.Core.LanguageModel.Router
  alias PrismaticAiEvolution.Core.LanguageModel.Cache
  alias PrismaticAiEvolution.Core.LanguageModel.RateLimiter

  require Logger

  @type provider :: :claude | :ollama | :openai | :custom
  @type task_type :: :code_analysis | :code_generation | :type_inference |
                     :quality_prediction | :test_generation | :optimization
  @type model_request :: %{
    prompt: String.t(),
    task: task_type(),
    context: map(),
    options: keyword()
  }
  @type model_response :: %{
    content: String.t(),
    provider: provider(),
    model: String.t(),
    tokens_used: non_neg_integer(),
    processing_time_ms: non_neg_integer(),
    confidence: float()
  }

  # Client API

  @doc """
  Starts the Language Model GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes code using AI to understand patterns, structure, and potential improvements.

  ## Options

  - `:focus` - Analysis focus (`:structure`, `:patterns`, `:quality`, `:performance`)
  - `:depth` - Analysis depth (`:shallow`, `:medium`, `:deep`)
  - `:include_suggestions` - Include improvement suggestions (default: true)
  - `:provider` - Preferred provider (overrides intelligent routing)

  ## Examples

      {:ok, analysis} = analyze_code(source_code,
        focus: :patterns,
        depth: :deep,
        include_suggestions: true
      )

      # Analysis response:
      %{
        patterns: ["GenServer pattern", "Pipeline pattern"],
        complexity: %{cyclomatic: 5, cognitive: 8},
        suggestions: ["Extract helper functions", "Add error handling"],
        quality_score: 8.5,
        confidence: 0.92
      }
  """
  @spec analyze_code(String.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def analyze_code(source_code, opts \\ []) do
    request = %{
      prompt: build_code_analysis_prompt(source_code, opts),
      task: :code_analysis,
      context: %{source_code: source_code, options: opts},
      options: opts
    }

    GenServer.call(__MODULE__, {:analyze_code, request}, 60_000)
  end

  @doc """
  Generates code from natural language descriptions with contextual awareness.

  ## Options

  - `:pattern` - Code pattern to follow (`:genserver`, `:phoenix`, `:ecto`, `:custom`)
  - `:style` - Code style preference (`:functional`, `:oop`, `:mixed`)
  - `:include_tests` - Generate corresponding tests (default: true)
  - `:include_docs` - Generate documentation (default: true)
  - `:context_module` - Provide context from existing module

  ## Examples

      {:ok, generated} = generate_code(
        "Create a user authentication service with JWT tokens",
        pattern: :genserver,
        include_tests: true,
        include_docs: true
      )

      # Generated response:
      %{
        modules: [
          %{name: "UserAuthService", code: "defmodule UserAuthService do...", path: "lib/user_auth_service.ex"},
          %{name: "UserAuthServiceTest", code: "defmodule UserAuthServiceTest do...", path: "test/user_auth_service_test.exs"}
        ],
        documentation: "## UserAuthService\\n\\nHandles user authentication...",
        confidence: 0.95
      }
  """
  @spec generate_code(String.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def generate_code(description, opts \\ []) do
    request = %{
      prompt: build_code_generation_prompt(description, opts),
      task: :code_generation,
      context: %{description: description, options: opts},
      options: opts
    }

    GenServer.call(__MODULE__, {:generate_code, request}, 120_000)
  end

  @doc """
  Infers optimal types for functions based on usage patterns and context.

  ## Options

  - `:analyze_callers` - Analyze calling contexts (default: true)
  - `:include_guards` - Include type guards in suggestions (default: true)
  - `:strictness` - Type strictness level (`:loose`, `:moderate`, `:strict`)
  - `:confidence_threshold` - Minimum confidence for suggestions (default: 0.8)

  ## Examples

      {:ok, types} = infer_types(function_source,
        module: MyModule,
        calling_patterns: calling_patterns,
        strictness: :strict
      )

      # Type inference response:
      %{
        suggested_specs: [
          %{function: :process_user, spec: "@spec process_user(User.t()) :: {:ok, ProcessedUser.t()} | {:error, atom()}", confidence: 0.95}
        ],
        improvements: [
          %{function: :validate_email, current: "binary()", suggested: "String.t()", reason: "More specific type"}
        ]
      }
  """
  @spec infer_types(String.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def infer_types(function_source, opts \\ []) do
    request = %{
      prompt: build_type_inference_prompt(function_source, opts),
      task: :type_inference,
      context: %{source: function_source, options: opts},
      options: opts
    }

    GenServer.call(__MODULE__, {:infer_types, request}, 60_000)
  end

  @doc """
  Predicts potential quality issues and suggests preventive measures.

  ## Options

  - `:prediction_horizon` - How far ahead to predict (`:short`, `:medium`, `:long`)
  - `:include_metrics` - Include quality metrics (default: true)
  - `:focus_areas` - Areas to focus on (`:performance`, `:maintainability`, `:security`)

  ## Examples

      {:ok, predictions} = predict_quality_issues(codebase_analysis,
        prediction_horizon: :medium,
        focus_areas: [:performance, :maintainability]
      )

      # Quality prediction response:
      %{
        predictions: [
          %{issue: "Performance degradation in user lookup", confidence: 0.87, timeline: "2-3 weeks"},
          %{issue: "Test coverage gap in payment module", confidence: 0.73, timeline: "1-2 weeks"}
        ],
        preventive_measures: [
          %{action: "Add database index", effort: :low, impact: :high},
          %{action: "Implement property tests", effort: :medium, impact: :medium}
        ]
      }
  """
  @spec predict_quality_issues(map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def predict_quality_issues(analysis_data, opts \\ []) do
    request = %{
      prompt: build_quality_prediction_prompt(analysis_data, opts),
      task: :quality_prediction,
      context: %{analysis: analysis_data, options: opts},
      options: opts
    }

    GenServer.call(__MODULE__, {:predict_quality, request}, 60_000)
  end

  @doc """
  Performs health check on the Language Model system.
  """
  @spec health_check() :: :ok | {:error, String.t()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 10_000)
  end

  @doc """
  Initializes Claude API connection.
  """
  @spec initialize_claude() :: :ok | {:error, String.t()}
  def initialize_claude do
    GenServer.call(__MODULE__, :initialize_claude, 10_000)
  end

  @doc """
  Initializes Ollama connection.
  """
  @spec initialize_ollama() :: :ok | {:error, String.t()}
  def initialize_ollama do
    GenServer.call(__MODULE__, :initialize_ollama, 10_000)
  end

  # Server Implementation

  @impl true
  def init(opts) do
    # Initialize state with configuration
    config = load_configuration(opts)

    state = %{
      config: config,
      providers: %{},
      router: nil,
      cache: nil,
      rate_limiter: nil,
      stats: %{requests: 0, errors: 0, cache_hits: 0}
    }

    # Initialize components asynchronously
    {:ok, state, {:continue, :initialize_components}}
  end

  @impl true
  def handle_continue(:initialize_components, state) do
    Logger.info("Initializing Language Model components")

    # Initialize router
    {:ok, router_pid} = Router.start_link(state.config.providers)

    # Initialize cache if enabled
    cache_pid = if state.config.enable_caching do
      {:ok, pid} = Cache.start_link(ttl: state.config.cache_ttl)
      pid
    else
      nil
    end

    # Initialize rate limiter
    {:ok, rate_limiter_pid} = RateLimiter.start_link(state.config.rate_limits)

    # Initialize providers
    providers = initialize_providers(state.config)

    updated_state = %{
      state |
      router: router_pid,
      cache: cache_pid,
      rate_limiter: rate_limiter_pid,
      providers: providers
    }

    Logger.info("Language Model components initialized successfully")
    {:noreply, updated_state}
  end

  @impl true
  def handle_call({:analyze_code, request}, _from, state) do
    result = process_request(request, state)
    updated_state = update_stats(state, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:generate_code, request}, _from, state) do
    result = process_request(request, state)
    updated_state = update_stats(state, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:infer_types, request}, _from, state) do
    result = process_request(request, state)
    updated_state = update_stats(state, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:predict_quality, request}, _from, state) do
    result = process_request(request, state)
    updated_state = update_stats(state, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    result = perform_health_check(state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:initialize_claude, _from, state) do
    result = initialize_claude_provider(state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:initialize_ollama, _from, state) do
    result = initialize_ollama_provider(state)
    {:reply, result, state}
  end

  # Private Functions - Request Processing

  defp process_request(request, state) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, _} <- RateLimiter.check_rate_limit(state.rate_limiter, request.task),
         {:ok, cached_or_nil} <- check_cache(request, state),
         {:ok, response} <- handle_request_or_cache(request, cached_or_nil, state) do

      processing_time = System.monotonic_time(:millisecond) - start_time

      # Emit telemetry
      :telemetry.execute(
        [:prismatic_ai_evolution, :language_model, :request],
        %{processing_time_ms: processing_time, tokens_used: response.tokens_used},
        %{task: request.task, provider: response.provider, cached: is_map(cached_or_nil)}
      )

      {:ok, response}
    else
      {:error, :rate_limited} ->
        {:error, "Rate limit exceeded"}
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp check_cache(request, state) do
    if state.cache do
      cache_key = generate_cache_key(request)
      case Cache.get(state.cache, cache_key) do
        {:ok, cached_response} -> {:ok, cached_response}
        {:error, :not_found} -> {:ok, nil}
      end
    else
      {:ok, nil}
    end
  end

  defp handle_request_or_cache(_request, cached_response, _state) when is_map(cached_response) do
    # Return cached response
    {:ok, cached_response}
  end

  defp handle_request_or_cache(request, nil, state) do
    # Process new request
    with {:ok, provider} <- Router.select_provider(state.router, request),
         {:ok, response} <- send_to_provider(provider, request, state),
         :ok <- cache_response(request, response, state) do
      {:ok, response}
    end
  end

  defp send_to_provider(provider_name, request, state) do
    provider = Map.get(state.providers, provider_name)

    if provider do
      Provider.process_request(provider, request)
    else
      {:error, "Provider not available: #{provider_name}"}
    end
  end

  defp cache_response(request, response, state) do
    if state.cache do
      cache_key = generate_cache_key(request)
      Cache.put(state.cache, cache_key, response)
    else
      :ok
    end
  end

  # Private Functions - Initialization

  defp load_configuration(opts) do
    defaults = %{
      providers: [:claude],
      primary_provider: :claude,
      enable_caching: true,
      cache_ttl: 3600,
      max_retries: 3,
      request_timeout: 60_000,
      rate_limits: %{
        code_analysis: {10, :per_minute},
        code_generation: {5, :per_minute},
        type_inference: {20, :per_minute},
        quality_prediction: {5, :per_minute}
      }
    }

    config = Application.get_env(:prismatic_ai_evolution, :language_model, %{})

    defaults
    |> Map.merge(config)
    |> Map.merge(Map.new(opts))
  end

  defp initialize_providers(config) do
    Enum.reduce(config.providers, %{}, fn provider_name, acc ->
      case initialize_provider(provider_name, config) do
        {:ok, provider} ->
          Map.put(acc, provider_name, provider)
        {:error, reason} ->
          Logger.warning("Failed to initialize provider #{provider_name}: #{reason}")
          acc
      end
    end)
  end

  defp initialize_provider(:claude, config) do
    if config[:claude_api_key] do
      Provider.Claude.start_link(
        api_key: config.claude_api_key,
        model: config[:claude_model] || "claude-3-5-sonnet-20241022",
        max_tokens: config[:claude_max_tokens] || 8192
      )
    else
      {:error, "Claude API key not configured"}
    end
  end

  defp initialize_provider(:ollama, config) do
    Provider.Ollama.start_link(
      base_url: config[:ollama_base_url] || "http://localhost:11434",
      model: config[:ollama_model] || "codellama:13b",
      timeout: config[:ollama_timeout] || 120_000
    )
  end

  defp initialize_provider(:openai, config) do
    if config[:openai_api_key] do
      Provider.OpenAI.start_link(
        api_key: config.openai_api_key,
        model: config[:openai_model] || "gpt-4-turbo"
      )
    else
      {:error, "OpenAI API key not configured"}
    end
  end

  defp initialize_provider(unknown_provider, _config) do
    {:error, "Unknown provider: #{unknown_provider}"}
  end

  defp initialize_claude_provider(state) do
    case initialize_provider(:claude, state.config) do
      {:ok, provider} ->
        updated_providers = Map.put(state.providers, :claude, provider)
        {:ok, %{state | providers: updated_providers}}
      error ->
        error
    end
  end

  defp initialize_ollama_provider(state) do
    case initialize_provider(:ollama, state.config) do
      {:ok, provider} ->
        updated_providers = Map.put(state.providers, :ollama, provider)
        {:ok, %{state | providers: updated_providers}}
      error ->
        error
    end
  end

  # Private Functions - Health Check

  defp perform_health_check(state) do
    checks = [
      {:router_alive, Process.alive?(state.router)},
      {:cache_alive, !state.cache || Process.alive?(state.cache)},
      {:rate_limiter_alive, Process.alive?(state.rate_limiter)},
      {:providers_healthy, check_providers_health(state.providers)}
    ]

    failed_checks = Enum.filter(checks, fn {_name, result} -> !result end)

    if Enum.empty?(failed_checks) do
      :ok
    else
      {:error, "Health check failed: #{inspect(failed_checks)}"}
    end
  end

  defp check_providers_health(providers) do
    Enum.all?(providers, fn {_name, provider} ->
      Provider.health_check(provider) == :ok
    end)
  end

  # Private Functions - Utilities

  defp update_stats(state, {:ok, _response}) do
    %{state | stats: %{state.stats | requests: state.stats.requests + 1}}
  end

  defp update_stats(state, {:error, _reason}) do
    %{
      state |
      stats: %{
        state.stats |
        requests: state.stats.requests + 1,
        errors: state.stats.errors + 1
      }
    }
  end

  defp generate_cache_key(request) do
    content = "#{request.prompt}#{inspect(request.context)}#{inspect(request.options)}"
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  # Private Functions - Prompt Building

  defp build_code_analysis_prompt(source_code, opts) do
    focus = Keyword.get(opts, :focus, :patterns)
    depth = Keyword.get(opts, :depth, :medium)
    include_suggestions = Keyword.get(opts, :include_suggestions, true)

    """
    Analyze the following Elixir code with focus on #{focus} and #{depth} analysis depth.
    #{if include_suggestions, do: "Include improvement suggestions.", else: ""}

    Code to analyze:
    ```elixir
    #{source_code}
    ```

    Please provide analysis in the following JSON format:
    {
      "patterns": ["list of identified patterns"],
      "complexity": {
        "cyclomatic": number,
        "cognitive": number
      },
      "quality_score": number (0-10),
      #{if include_suggestions, do: ~s("suggestions": ["list of suggestions"],), else: ""}
      "confidence": number (0-1)
    }
    """
  end

  defp build_code_generation_prompt(description, opts) do
    pattern = Keyword.get(opts, :pattern, :custom)
    include_tests = Keyword.get(opts, :include_tests, true)
    include_docs = Keyword.get(opts, :include_docs, true)

    """
    Generate Elixir code based on the following description:
    #{description}

    Requirements:
    - Follow #{pattern} pattern
    #{if include_tests, do: "- Include comprehensive tests", else: ""}
    #{if include_docs, do: "- Include documentation with @moduledoc and @doc", else: ""}
    - Follow Elixir best practices and conventions
    - Include proper error handling and type specs

    Please provide the generated code in the following JSON format:
    {
      "modules": [
        {
          "name": "ModuleName",
          "code": "module source code",
          "path": "suggested file path",
          "description": "module description"
        }
      ],
      #{if include_tests, do: ~s("tests": "test module source code",), else: ""}
      #{if include_docs, do: ~s("documentation": "markdown documentation",), else: ""}
      "confidence": number (0-1)
    }
    """
  end

  defp build_type_inference_prompt(function_source, opts) do
    strictness = Keyword.get(opts, :strictness, :moderate)
    include_guards = Keyword.get(opts, :include_guards, true)

    """
    Analyze the following Elixir function and infer optimal type specifications:

    ```elixir
    #{function_source}
    ```

    Requirements:
    - Use #{strictness} type strictness
    #{if include_guards, do: "- Include type guards where appropriate", else: ""}
    - Consider calling patterns and return values
    - Suggest the most specific types possible

    Please provide type inference in the following JSON format:
    {
      "suggested_specs": [
        {
          "function": "function_name",
          "arity": number,
          "spec": "@spec function_name(params) :: return_type",
          "confidence": number (0-1),
          "reasoning": "explanation"
        }
      ],
      "improvements": [
        {
          "function": "function_name",
          "current": "current type",
          "suggested": "suggested type",
          "reason": "improvement reason"
        }
      ]
    }
    """
  end

  defp build_quality_prediction_prompt(analysis_data, opts) do
    horizon = Keyword.get(opts, :prediction_horizon, :medium)
    focus_areas = Keyword.get(opts, :focus_areas, [:performance, :maintainability])

    """
    Based on the following codebase analysis data, predict potential quality issues:

    Analysis Data:
    #{Jason.encode!(analysis_data, pretty: true)}

    Prediction Parameters:
    - Prediction horizon: #{horizon}
    - Focus areas: #{inspect(focus_areas)}

    Please provide quality predictions in the following JSON format:
    {
      "predictions": [
        {
          "issue": "description of predicted issue",
          "confidence": number (0-1),
          "timeline": "time estimate",
          "severity": "low|medium|high|critical",
          "category": "performance|maintainability|security|reliability"
        }
      ],
      "preventive_measures": [
        {
          "action": "recommended action",
          "effort": "low|medium|high",
          "impact": "low|medium|high",
          "priority": number (1-10)"
        }
      ],
      "overall_trajectory": "improving|stable|declining",
      "confidence": number (0-1)
    }
    """
  end
end