defmodule Prismatic.LLM.ProviderProfiles do
  @moduledoc """
  Unified Provider Profile System for Local LLM Independence.

  This module provides a unified abstraction layer for LLM providers,
  enabling seamless switching between local providers (Ollama, LM Studio)
  and cloud providers (OpenRouter, Anthropic) with zero code changes.

  ## Architecture

  Provider Profiles follow the AIAD standard and integrate with IR/PVM
  for orchestrated execution with full observability.

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    Provider Profile System                       │
  ├─────────────────────────────────────────────────────────────────┤
  │  AIAD Workflows (.aiad/)  ←→  Provider Profiles  ←→  IR/PVM     │
  │         ↓                           ↓                   ↓       │
  │  .claude/ (alias)          ETS Registry        Run Envelope     │
  │         ↓                           ↓                   ↓       │
  │  Command Routing           Provider Selection   Telemetry       │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Provider Types

  - **Local Providers**: Ollama, LM Studio (zero cost, full privacy)
  - **Cloud Providers**: OpenRouter, Anthropic, OpenAI (API cost)
  - **Hybrid**: Automatic fallback from local to cloud

  ## Profile Structure

  Each profile defines:
  - Provider endpoint and authentication
  - Model selection and parameters
  - Fallback chain for resilience
  - Cost tracking (zero for local)
  - Capabilities and constraints

  ## Usage

      # Load default profile (prefers local)
      {:ok, profile} = ProviderProfiles.load_profile(:default)

      # Execute with profile
      {:ok, response} = ProviderProfiles.chat(profile, messages, opts)

      # Get active provider status
      status = ProviderProfiles.provider_status()

  ## Integration with IR/PVM

  Provider profiles are automatically wrapped in IR/PVM run envelopes
  for full observability, cost tracking, and workflow integration.
  """

  use GenServer

  require Logger

  alias Prismatic.LLM.ProviderProfiles.Profile

  @type profile_id :: atom()
  @type provider_type :: :ollama | :lmstudio | :openrouter | :anthropic | :openai
  @type chat_result :: {:ok, map()} | {:error, term()}

  # Default profiles with local-first strategy
  @default_profiles %{
    default: %Profile{
      id: :default,
      name: "Default (Local-First)",
      description: "Prefers local providers, falls back to cloud",
      providers: [
        %{type: :ollama, priority: 1, config: %{base_url: "http://localhost:11434"}},
        %{type: :lmstudio, priority: 2, config: %{base_url: "http://localhost:1234"}},
        %{type: :openrouter, priority: 3, config: %{}}
      ],
      default_model: "llama3.2",
      fallback_model: "anthropic/claude-3-haiku",
      params: %{temperature: 0.7, max_tokens: 4096}
    },
    local_only: %Profile{
      id: :local_only,
      name: "Local Only",
      description: "Only use local providers (Ollama, LM Studio)",
      providers: [
        %{type: :ollama, priority: 1, config: %{base_url: "http://localhost:11434"}},
        %{type: :lmstudio, priority: 2, config: %{base_url: "http://localhost:1234"}}
      ],
      default_model: "llama3.2",
      fallback_model: "mistral",
      params: %{temperature: 0.7, max_tokens: 4096}
    },
    cloud_only: %Profile{
      id: :cloud_only,
      name: "Cloud Only",
      description: "Only use cloud providers",
      providers: [
        %{type: :openrouter, priority: 1, config: %{}},
        %{type: :anthropic, priority: 2, config: %{}},
        %{type: :openai, priority: 3, config: %{}}
      ],
      default_model: "anthropic/claude-3-5-sonnet",
      fallback_model: "gpt-4o",
      params: %{temperature: 0.7, max_tokens: 4096}
    },
    openai_first: %Profile{
      id: :openai_first,
      name: "OpenAI First",
      description: "Prefers OpenAI models, falls back to others",
      providers: [
        %{type: :openai, priority: 1, config: %{}},
        %{type: :anthropic, priority: 2, config: %{}},
        %{type: :openrouter, priority: 3, config: %{}}
      ],
      default_model: "gpt-4o",
      fallback_model: "gpt-4o-mini",
      params: %{temperature: 0.7, max_tokens: 4096}
    },
    code_generation: %Profile{
      id: :code_generation,
      name: "Code Generation",
      description: "Optimized for code generation tasks",
      providers: [
        %{type: :ollama, priority: 1, config: %{base_url: "http://localhost:11434"}},
        %{type: :lmstudio, priority: 2, config: %{base_url: "http://localhost:1234"}},
        %{type: :openrouter, priority: 3, config: %{}}
      ],
      default_model: "qwen2.5-coder:32b",
      fallback_model: "anthropic/claude-3-5-sonnet",
      params: %{temperature: 0.2, max_tokens: 8192}
    },
    reasoning: %Profile{
      id: :reasoning,
      name: "Reasoning",
      description: "Optimized for complex reasoning tasks",
      providers: [
        %{type: :ollama, priority: 1, config: %{base_url: "http://localhost:11434"}},
        %{type: :openrouter, priority: 2, config: %{}}
      ],
      default_model: "llama3.1:70b",
      fallback_model: "anthropic/claude-3-opus",
      params: %{temperature: 0.3, max_tokens: 16_384}
    }
  }

  # Client API

  @doc """
  Start the provider profiles server.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Load a profile by ID.

  ## Examples

      {:ok, profile} = ProviderProfiles.load_profile(:default)
      {:ok, profile} = ProviderProfiles.load_profile(:local_only)
  """
  @spec load_profile(profile_id()) :: {:ok, Profile.t()} | {:error, :not_found}
  def load_profile(profile_id) do
    GenServer.call(__MODULE__, {:load_profile, profile_id}, 5_000)
  end

  @doc """
  Get all available profiles.
  """
  @spec list_profiles() :: [Profile.t()]
  def list_profiles do
    GenServer.call(__MODULE__, :list_profiles, 5_000)
  end

  @doc """
  Register a custom profile.

  ## Examples

      profile = %Profile{id: :custom, name: "Custom", ...}
      :ok = ProviderProfiles.register_profile(profile)
  """
  @spec register_profile(Profile.t()) :: :ok | {:error, term()}
  def register_profile(%Profile{} = profile) do
    GenServer.call(__MODULE__, {:register_profile, profile}, 5_000)
  end

  @doc """
  Execute a chat request using the specified profile.

  This wraps the request in an IR/PVM run envelope for full observability.

  ## Examples

      {:ok, profile} = ProviderProfiles.load_profile(:default)
      messages = [%{role: :user, content: "Hello!"}]
      {:ok, response} = ProviderProfiles.chat(profile, messages)
  """
  @spec chat(Profile.t(), list(map()), keyword()) :: chat_result()
  def chat(%Profile{} = profile, messages, opts \\ []) do
    GenServer.call(__MODULE__, {:chat, profile, messages, opts}, 120_000)
  end

  @doc """
  Execute a streaming chat request.
  """
  @spec chat_stream(Profile.t(), list(map()), keyword()) ::
          {:ok, Enumerable.t()} | {:error, term()}
  def chat_stream(%Profile{} = profile, messages, opts \\ []) do
    GenServer.call(__MODULE__, {:chat_stream, profile, messages, opts}, 5_000)
  end

  @doc """
  Get the status of all providers in the active profile.
  """
  @spec provider_status() :: map()
  def provider_status do
    GenServer.call(__MODULE__, :provider_status, 10_000)
  end

  @doc """
  Check if a specific provider is available.
  """
  @spec provider_available?(provider_type()) :: boolean()
  def provider_available?(provider_type) do
    GenServer.call(__MODULE__, {:provider_available?, provider_type}, 5_000)
  end

  @doc """
  Get cost estimate for a request (zero for local providers).
  """
  @spec estimate_cost(Profile.t(), list(map())) :: {:ok, Decimal.t()}
  def estimate_cost(%Profile{} = profile, messages) do
    GenServer.call(__MODULE__, {:estimate_cost, profile, messages}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("[ProviderProfiles] Starting provider profiles server")

    state = %{
      profiles: @default_profiles,
      active_profile: :default,
      provider_cache: %{},
      health_check_interval: :timer.seconds(30)
    }

    # Schedule initial health check
    Process.send_after(self(), :health_check, 1_000)

    {:ok, state}
  end

  @impl true
  def handle_call({:load_profile, profile_id}, _from, state) do
    case Map.get(state.profiles, profile_id) do
      nil -> {:reply, {:error, :not_found}, state}
      profile -> {:reply, {:ok, profile}, %{state | active_profile: profile_id}}
    end
  end

  @impl true
  def handle_call(:list_profiles, _from, state) do
    profiles = Map.values(state.profiles)
    {:reply, profiles, state}
  end

  @impl true
  def handle_call({:register_profile, profile}, _from, state) do
    new_profiles = Map.put(state.profiles, profile.id, profile)
    {:reply, :ok, %{state | profiles: new_profiles}}
  end

  @impl true
  def handle_call({:chat, profile, messages, opts}, _from, state) do
    result = execute_chat(profile, messages, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:chat_stream, profile, messages, opts}, _from, state) do
    result = execute_chat_stream(profile, messages, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:provider_status, _from, state) do
    status = check_all_providers(state)
    {:reply, status, %{state | provider_cache: status}}
  end

  @impl true
  def handle_call({:provider_available?, provider_type}, _from, state) do
    {:reply, provider_healthy?(provider_type), state}
  end

  @impl true
  def handle_call({:estimate_cost, profile, messages}, _from, state) do
    cost = calculate_cost_estimate(profile, messages)
    {:reply, {:ok, cost}, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform health checks in background
    # credo:disable-for-next-line Credo.Check.Warning.SpawnWithoutLink
    # Why: LLM provider health probe; fire-and-forget periodic monitoring
    spawn(fn -> check_all_providers(state) end)

    # Schedule next health check
    Process.send_after(self(), :health_check, state.health_check_interval)

    {:noreply, state}
  end

  # Private Functions

  defp execute_chat(profile, messages, opts, _state) do
    # Create run envelope for observability
    run_id = generate_run_id()
    start_time = System.monotonic_time(:millisecond)

    # Emit telemetry: request start
    :telemetry.execute(
      [:prismatic, :llm, :provider_profiles, :request, :start],
      %{system_time: System.system_time()},
      %{profile: profile.id, run_id: run_id}
    )

    # Try providers in priority order
    result = try_providers(profile.providers, messages, opts, profile)

    # Emit telemetry: request complete
    duration = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :llm, :provider_profiles, :request, :complete],
      %{duration_ms: duration},
      %{
        profile: profile.id,
        run_id: run_id,
        success: match?({:ok, _}, result)
      }
    )

    # Log to blackboard for human evidence
    log_to_blackboard(run_id, profile, messages, result, duration)

    result
  end

  defp execute_chat_stream(profile, messages, opts, _state) do
    # Find first available provider that supports streaming
    case find_available_provider(profile.providers) do
      {:ok, provider} ->
        execute_provider_stream(provider, messages, opts, profile)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp try_providers([], _messages, _opts, _profile) do
    {:error, :no_providers_available}
  end

  defp try_providers([provider | rest], messages, opts, profile) do
    case execute_provider(provider, messages, opts, profile) do
      {:ok, response} ->
        {:ok, response}

      {:error, reason} ->
        Logger.warning(
          "[ProviderProfiles] Provider #{provider.type} failed: #{inspect(reason)}, trying next"
        )

        try_providers(rest, messages, opts, profile)
    end
  end

  defp execute_provider(provider, messages, opts, profile) do
    model = Keyword.get(opts, :model, profile.default_model)
    params = Map.merge(profile.params, Keyword.get(opts, :params, %{}))

    adapter = get_adapter(provider.type)

    chat_opts = %{
      model: model,
      params: params,
      stream?: false,
      metadata: %{
        profile_id: profile.id,
        provider_type: provider.type
      }
    }

    adapter.chat(messages, chat_opts)
  end

  defp execute_provider_stream(provider, messages, opts, profile) do
    model = Keyword.get(opts, :model, profile.default_model)
    params = Map.merge(profile.params, Keyword.get(opts, :params, %{}))

    adapter = get_adapter(provider.type)

    stream_opts = [
      model: model,
      params: params,
      metadata: %{profile_id: profile.id}
    ]

    adapter.chat_stream(messages, stream_opts)
  end

  defp find_available_provider([]), do: {:error, :no_providers_available}

  defp find_available_provider([provider | rest]) do
    if provider_healthy?(provider.type) do
      {:ok, provider}
    else
      find_available_provider(rest)
    end
  end

  defp provider_healthy?(provider_type) do
    case provider_type do
      :ollama -> check_ollama_health()
      :lmstudio -> check_lmstudio_health()
      :openrouter -> check_openrouter_health()
      :anthropic -> check_anthropic_health()
      :openai -> check_openai_health()
      _ -> false
    end
  end

  defp check_ollama_health, do: check_http_health("http://localhost:11434/api/tags")
  defp check_lmstudio_health, do: check_http_health("http://localhost:1234/v1/models")
  defp check_openrouter_health, do: has_env_key?("OPENROUTER_API_KEY")
  defp check_anthropic_health, do: has_env_key?("ANTHROPIC_API_KEY")
  defp check_openai_health, do: has_env_key?("OPENAI_API_KEY")

  @spec check_http_health(String.t()) :: boolean()
  defp check_http_health(url) do
    case Finch.build(:get, url) |> Finch.request(PrismaticWeb.Finch, receive_timeout: 2_000) do
      {:ok, %Finch.Response{status: 200}} -> true
      _ -> false
    end
  rescue
    _ -> false
  end

  @spec has_env_key?(String.t()) :: boolean()
  defp has_env_key?(key), do: System.get_env(key) != nil

  # Dynamic module references to avoid cross-app compile dependency
  defp get_adapter(:ollama), do: Module.concat([PrismaticWeb, LLM, Providers, OllamaAdapter])
  defp get_adapter(:lmstudio), do: Module.concat([PrismaticWeb, LLM, Providers, LMStudioAdapter])

  defp get_adapter(:openrouter),
    do: Module.concat([PrismaticWeb, LLM, Providers, OpenRouterAdapter])

  defp get_adapter(:anthropic),
    do: Module.concat([PrismaticWeb, LLM, Providers, AnthropicAdapter])

  defp get_adapter(:openai), do: Module.concat([PrismaticWeb, LLM, Providers, OpenAIAdapter])

  defp check_all_providers(_state) do
    %{
      ollama: check_ollama_health(),
      lmstudio: check_lmstudio_health(),
      openrouter: check_openrouter_health(),
      anthropic: check_anthropic_health(),
      openai: check_openai_health()
    }
  end

  defp calculate_cost_estimate(profile, messages) do
    # Check if using local provider (zero cost)
    first_provider = List.first(profile.providers)

    if first_provider && first_provider.type in [:ollama, :lmstudio] do
      Decimal.new("0.0")
    else
      # Estimate based on token count
      token_count = estimate_tokens(messages)
      # Rough estimate: $0.01 per 1000 tokens
      Decimal.div(Decimal.new(token_count), Decimal.new(100_000))
    end
  end

  defp estimate_tokens(messages) do
    messages
    |> Enum.map_join(" ", fn msg -> Map.get(msg, :content, "") end)
    |> String.split()
    |> length()
    |> Kernel.*(1.3)
    |> round()
  end

  defp generate_run_id do
    "profile_run_#{:rand.uniform(1_000_000)}_#{System.system_time(:millisecond)}"
  end

  defp log_to_blackboard(run_id, profile, messages, result, duration) do
    # Log to blackboard for human evidence trail
    entry = %{
      run_id: run_id,
      profile_id: profile.id,
      profile_name: profile.name,
      message_count: length(messages),
      duration_ms: duration,
      success: match?({:ok, _}, result),
      timestamp: DateTime.utc_now(),
      error: if(match?({:error, _}, result), do: elem(result, 1), else: nil)
    }

    case PrismaticKernel.MCPSafe.blackboard_put("llm_runs", run_id, entry) do
      {:ok, _} ->
        :ok

      {:error, :mcp_disabled} ->
        :ok

      {:error, :blackboard_not_running} ->
        :ok

      {:error, reason} ->
        Logger.debug("[ProviderProfiles] Blackboard logging failed: #{inspect(reason)}")
        :ok
    end
  rescue
    e ->
      Logger.debug("[ProviderProfiles] Blackboard logging error: #{inspect(e)}")
      :ok
  end
end
