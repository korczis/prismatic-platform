defmodule Prismatic.LLM do
  @moduledoc """
  Main entry point for all LLM operations in the Prismatic Platform.

  This module provides a unified, high-level API for interacting with multiple
  LLM providers (OpenAI, Anthropic, Ollama, LM Studio) through a single interface.
  It handles provider selection, routing, configuration, and automatic failover.

  ## Features

  - **Unified API** - Single interface for all LLM operations
  - **Multiple Providers** - OpenAI, Anthropic, Ollama, LM Studio support
  - **Automatic Provider Selection** - Configure default provider
  - **Failover Support** - Automatic fallback to backup providers
  - **Configuration Management** - Centralized provider configuration
  - **Context Management** - Conversation history and context tracking
  - **Error Handling** - Comprehensive error normalization
  - **Telemetry Ready** - Built-in metrics and monitoring hooks

  ## Configuration

  Configure providers in `config/config.exs`:

  ```elixir
  config :prismatic, Prismatic.LLM,
    default_provider: :openai,
    fallback_providers: [:ollama, :lm_studio],
    providers: %{
      openai: %{
        enabled: true,
        default_model: "gpt-4-turbo",
        priority: 1
      },
      anthropic: %{
        enabled: true,
        default_model: "claude-3-sonnet-20240229",
        priority: 2
      },
      ollama: %{
        enabled: true,
        default_model: "llama2",
        priority: 3,
        base_url: "http://localhost:11434"
      },
      lm_studio: %{
        enabled: true,
        default_model: "local-model",
        priority: 4,
        base_url: "http://localhost:1234"
      }
    }
  ```

  ## Environment Variables

  - `LLM_DEFAULT_PROVIDER` - Override default provider (:openai, :anthropic, :ollama, :lm_studio)
  - `OPENAI_API_KEY` - OpenAI API key (required for OpenAI)
  - `ANTHROPIC_API_KEY` - Anthropic API key (required for Claude)
  - `OLLAMA_BASE_URL` - Ollama service URL (default: http://localhost:11434)
  - `LMSTUDIO_BASE_URL` - LM Studio server URL (default: http://localhost:1234)

  ## Usage Examples

  ### Simple Chat

  ```elixir
  # Uses default provider from config
  {:ok, response} = Prismatic.LLM.chat("What is Elixir?", %{}, [])
  IO.puts(response)
  # => "Elixir is a functional programming language..."
  ```

  ### Chat with Specific Provider

  ```elixir
  # Use Claude instead of default
  {:ok, response} = Prismatic.LLM.chat(
    "Explain functional programming",
    %{},
    provider: :anthropic,
    model: "claude-3-opus-20240229"
  )
  ```

  ### Chat with Conversation Context

  ```elixir
  context = %{
    conversation_id: "conv-123",
    history: [
      %{role: :user, content: "Hello"},
      %{role: :assistant, content: "Hi! How can I help?"}
    ]
  }

  {:ok, response} = Prismatic.LLM.chat("What's the weather?", context, [])
  ```

  ### Streaming Chat

  ```elixir
  {:ok, stream} = Prismatic.LLM.stream("Write a story", %{}, provider: :openai)

  stream
  |> Enum.each(fn chunk ->
    IO.write(chunk)
  end)
  ```

  ### Generate Embeddings

  ```elixir
  {:ok, embedding} = Prismatic.LLM.embed("semantic search query", provider: :openai)
  # => [0.123, -0.456, 0.789, ...]  (1536-dimensional vector)
  ```

  ### Automatic Failover

  ```elixir
  # If OpenAI fails, automatically tries Ollama, then LM Studio
  {:ok, response} = Prismatic.LLM.chat(
    "Explain AI",
    %{},
    enable_failover: true
  )
  ```

  ## Provider Selection

  Provider can be specified in order of precedence:

  1. **Options parameter**: `provider: :anthropic`
  2. **Environment variable**: `LLM_DEFAULT_PROVIDER=anthropic`
  3. **Application config**: `config :prismatic, Prismatic.LLM, default_provider: :openai`
  4. **System default**: `:openai`

  ## Error Handling

  All errors are normalized to standard format:

  ```elixir
  {:error, :provider_unavailable}  # Provider not configured/enabled
  {:error, :all_providers_failed}  # All failover attempts failed
  {:error, {:provider_error, provider, reason}}  # Specific provider error
  ```

  ## Telemetry Events

  Emits telemetry events for monitoring:

  - `[:prismatic, :llm, :chat, :start]` - Chat request started
  - `[:prismatic, :llm, :chat, :stop]` - Chat request completed
  - `[:prismatic, :llm, :chat, :exception]` - Chat request failed
  - `[:prismatic, :llm, :provider, :failover]` - Provider failover occurred
  - `[:prismatic, :llm, :stream, :start]` - Stream started
  - `[:prismatic, :llm, :stream, :stop]` - Stream completed

  ## Provider Status

  Check provider availability:

  ```elixir
  {:ok, status} = Prismatic.LLM.provider_status()
  # => %{
  #   openai: %{available: true, healthy: true, latency_ms: 234},
  #   anthropic: %{available: true, healthy: true, latency_ms: 189},
  #   ollama: %{available: true, healthy: true, latency_ms: 45},
  #   lm_studio: %{available: false, healthy: false, error: :unreachable}
  # }
  ```

  ## Cost Tracking

  Track API costs across providers:

  ```elixir
  {:ok, costs} = Prismatic.LLM.usage_stats()
  # => %{
  #   total_tokens: 150_000,
  #   total_cost: 2.45,
  #   by_provider: %{
  #     openai: %{tokens: 100_000, cost: 2.00},
  #     anthropic: %{tokens: 50_000, cost: 0.45}
  #   }
  # }
  ```
  """

  @behaviour Prismatic.LLM.Behaviour

  require Logger

  alias Prismatic.LLM.Client.{Anthropic, LMStudio, Mock, Ollama, OpenAI}

  # Type definitions
  @type provider :: :openai | :anthropic | :ollama | :lm_studio | :mock
  @type message :: %{role: :system | :user | :assistant, content: String.t()}
  @type context :: map()
  @type opts :: keyword()
  @type provider_status :: %{
          available: boolean(),
          healthy: boolean(),
          latency_ms: non_neg_integer() | nil,
          error: term() | nil
        }
  @type provider_config :: %{
          enabled: boolean(),
          default_model: String.t(),
          priority: non_neg_integer()
        }

  # Default configuration - LOCAL FIRST for development
  @default_provider :ollama
  @default_failover_providers [:lm_studio, :openai, :anthropic]

  # Provider module mapping
  @provider_modules %{
    openai: OpenAI,
    anthropic: Anthropic,
    ollama: Ollama,
    lm_studio: LMStudio,
    openrouter: PrismaticWeb.LLM.Providers.OpenRouterAdapter,
    mock: Mock
  }

  ## Public API - Behaviour Implementation

  @spec chat(String.t(), context(), opts()) :: {:ok, String.t()} | {:error, term()}
  @impl true
  @spec chat(term(), term(), term()) :: term()
  def chat(prompt, context, opts) when is_binary(prompt) do
    messages = build_messages(prompt, context)
    chat_with_messages(messages, opts)
  end

  @doc """
  Chat with explicit message list (advanced usage).

  ## Examples

      messages = [
        %{role: :system, content: "You are a helpful assistant."},
        %{role: :user, content: "Hello!"}
      ]

      {:ok, response} = Prismatic.LLM.chat_with_messages(messages, provider: :openai)
  """
  @spec chat_with_messages([message()], opts()) :: {:ok, String.t()} | {:error, term()}
  def chat_with_messages(messages, opts) do
    provider = get_provider(opts)
    enable_failover = Keyword.get(opts, :enable_failover, false)

    start_time = System.monotonic_time(:millisecond)

    telemetry_metadata = %{
      provider: provider,
      message_count: length(messages),
      options: opts
    }

    :telemetry.execute(
      [:prismatic, :llm, :chat, :start],
      %{system_time: System.system_time()},
      telemetry_metadata
    )

    result = do_chat(provider, messages, opts, enable_failover)

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, response} ->
        :telemetry.execute(
          [:prismatic, :llm, :chat, :stop],
          %{duration: duration, tokens: response.usage.total_tokens},
          Map.put(telemetry_metadata, :status, :success)
        )

        {:ok, response}

      {:error, reason} ->
        :telemetry.execute(
          [:prismatic, :llm, :chat, :exception],
          %{duration: duration},
          Map.merge(telemetry_metadata, %{status: :error, reason: reason})
        )

        {:error, reason}
    end
  end

  @spec stream(String.t(), context(), opts()) :: {:ok, Enumerable.t()} | {:error, term()}
  @impl true
  @spec stream(term(), term(), term()) :: term()
  def stream(prompt, context, opts) when is_binary(prompt) do
    messages = build_messages(prompt, context)
    stream_with_messages(messages, opts)
  end

  @doc """
  Stream chat with explicit message list (advanced usage).

  ## Examples

      messages = [%{role: :user, content: "Write a story"}]
      {:ok, stream} = Prismatic.LLM.stream_with_messages(messages, provider: :openai)

      stream
      |> Enum.each(fn chunk -> IO.write(chunk) end)
  """
  @spec stream_with_messages([message()], opts()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream_with_messages(messages, opts) do
    provider = get_provider(opts)

    :telemetry.execute(
      [:prismatic, :llm, :stream, :start],
      %{system_time: System.system_time()},
      %{provider: provider, message_count: length(messages)}
    )

    case get_client_module(provider) do
      {:ok, client} ->
        case client.stream_chat(messages, opts) do
          {:ok, stream} ->
            # Return the original stream of response chunks
            {:ok, stream}

          {:error, reason} ->
            {:error, {:provider_error, provider, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec embed(String.t() | [String.t()], opts()) ::
          {:ok, [float()] | [[float()]]} | {:error, term()}
  @impl true
  @spec embed(term(), term()) :: term()
  def embed(text_or_texts, opts) do
    provider = get_provider(opts)

    # Anthropic doesn't support embeddings, automatically use OpenAI
    provider = if provider == :anthropic, do: :openai, else: provider

    case get_client_module(provider) do
      {:ok, client} ->
        case client.embed(text_or_texts, opts) do
          {:ok, embedding} -> {:ok, embedding}
          {:error, reason} -> {:error, {:provider_error, provider, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec count_tokens(String.t(), opts()) :: {:ok, non_neg_integer()} | {:error, term()}
  @impl true
  @spec count_tokens(term(), term()) :: non_neg_integer()
  def count_tokens(text, opts) do
    provider = get_provider(opts)

    case get_client_module(provider) do
      {:ok, client} ->
        client.count_tokens(text, opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec list_models(opts()) :: {:ok, [String.t()]} | {:error, term()}
  @impl true
  @spec list_models(term()) :: list()
  def list_models(opts) do
    provider = get_provider(opts)

    case get_client_module(provider) do
      {:ok, client} ->
        client.list_models(opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec health_check(opts()) :: :ok | {:error, term()}
  @impl true
  @spec health_check(term()) :: term()
  def health_check(opts) do
    provider = get_provider(opts)

    case get_client_module(provider) do
      {:ok, client} ->
        client.health_check(opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Additional Public Functions

  @doc """
  Check status of all configured providers.

  Returns availability and health information for each provider.

  ## Examples

      {:ok, status} = Prismatic.LLM.provider_status()
      # => %{
      #   openai: %{available: true, healthy: true, latency_ms: 234},
      #   anthropic: %{available: true, healthy: true, latency_ms: 189},
      #   ollama: %{available: false, healthy: false, error: :unreachable}
      # }
  """
  @spec provider_status() :: {:ok, %{provider() => provider_status()}}
  def provider_status do
    providers = get_configured_providers()

    status =
      Enum.reduce(providers, %{}, fn provider, acc ->
        provider_status = check_provider_health(provider)
        Map.put(acc, provider, provider_status)
      end)

    {:ok, status}
  end

  @doc """
  Get configuration for a specific provider.

  ## Examples

      {:ok, config} = Prismatic.LLM.get_provider_config(:openai)
      # => %{enabled: true, default_model: "gpt-4-turbo", priority: 1}
  """
  @spec get_provider_config(provider()) ::
          {:ok, provider_config()} | {:error, :provider_not_configured}
  @spec get_provider_config(term()) :: {:ok, term()} | {:error, term()}
  def get_provider_config(provider) do
    case get_provider_config_from_app(provider) do
      nil -> {:error, :provider_not_configured}
      config -> {:ok, config}
    end
  end

  @doc """
  List all configured and available providers.

  ## Examples

      providers = Prismatic.LLM.list_providers()
      # => [:openai, :anthropic, :ollama]
  """
  @spec list_providers() :: [provider()]
  def list_providers do
    get_configured_providers()
  end

  ## Private Functions

  # Execute chat with failover support
  defp do_chat(provider, messages, opts, enable_failover) do
    case get_client_module(provider) do
      {:ok, client} ->
        result = client.chat(messages, opts)

        case result do
          {:ok, response} ->
            {:ok, response}

          {:error, reason} when enable_failover ->
            Logger.warning(
              "[LLM] Provider #{provider} failed: #{inspect(reason)}, attempting failover"
            )

            :telemetry.execute(
              [:prismatic, :llm, :provider, :failover],
              %{},
              %{from_provider: provider, reason: reason}
            )

            attempt_failover(provider, messages, opts)

          {:error, reason} ->
            {:error, {:provider_error, provider, reason}}
        end

      {:error, _reason} when enable_failover ->
        Logger.warning("[LLM] Provider #{provider} unavailable, attempting failover")
        attempt_failover(provider, messages, opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Attempt failover to alternative providers
  defp attempt_failover(failed_provider, messages, opts) do
    fallback_providers = get_fallback_providers()
    available_providers = Enum.reject(fallback_providers, &(&1 == failed_provider))

    try_providers(available_providers, messages, opts)
  end

  # Try multiple providers in order
  defp try_providers([], _messages, _opts) do
    Logger.error("[LLM] All providers failed")
    {:error, :all_providers_failed}
  end

  defp try_providers([provider | rest], messages, opts) do
    Logger.info("[LLM] Attempting failover to provider: #{provider}")

    case get_client_module(provider) do
      {:ok, client} ->
        case client.chat(messages, opts) do
          {:ok, response} ->
            Logger.info("[LLM] Failover to #{provider} succeeded")
            {:ok, response}

          {:error, reason} ->
            Logger.warning("[LLM] Provider #{provider} also failed: #{inspect(reason)}")
            try_providers(rest, messages, opts)
        end

      {:error, _reason} ->
        try_providers(rest, messages, opts)
    end
  end

  # Build messages from prompt and context
  defp build_messages(prompt, context) do
    base_messages =
      case Map.get(context, :history) do
        nil -> []
        history -> history
      end

    system_prompt = Map.get(context, :system_prompt)

    messages =
      if system_prompt do
        [%{role: :system, content: system_prompt} | base_messages]
      else
        base_messages
      end

    messages ++ [%{role: :user, content: prompt}]
  end

  # Get provider from options, env, or config
  defp get_provider(opts) do
    Keyword.get(opts, :provider) ||
      get_env_provider() ||
      get_config_provider() ||
      @default_provider
  end

  defp get_env_provider do
    case System.get_env("LLM_DEFAULT_PROVIDER") do
      nil -> nil
      value -> String.to_existing_atom(value)
    end
  rescue
    ArgumentError -> nil
  end

  defp get_config_provider do
    Application.get_env(:prismatic, __MODULE__)[:default_provider]
  end

  # Get client module for provider
  defp get_client_module(provider) do
    case Map.get(@provider_modules, provider) do
      nil ->
        Logger.error("[LLM] Unknown provider: #{provider}")
        {:error, :unknown_provider}

      module ->
        # Check if provider is enabled in config
        case get_provider_config_from_app(provider) do
          %{enabled: false} ->
            Logger.warning("[LLM] Provider #{provider} is disabled in configuration")
            {:error, :provider_disabled}

          _ ->
            {:ok, module}
        end
    end
  end

  # Get provider configuration from application config
  defp get_provider_config_from_app(provider) do
    providers_config = Application.get_env(:prismatic, __MODULE__)[:providers] || %{}
    Map.get(providers_config, provider)
  end

  # Get configured fallback providers
  defp get_fallback_providers do
    Application.get_env(:prismatic, __MODULE__)[:fallback_providers] ||
      @default_failover_providers
  end

  # Get all configured providers
  defp get_configured_providers do
    providers_config = Application.get_env(:prismatic, __MODULE__)[:providers] || %{}

    providers_config
    |> Enum.filter(fn {_provider, config} -> Map.get(config, :enabled, true) end)
    |> Enum.map(fn {provider, _config} -> provider end)
    |> Enum.sort()
  end

  # Check health of a specific provider
  defp check_provider_health(provider) do
    start_time = System.monotonic_time(:millisecond)

    case get_client_module(provider) do
      {:ok, client} ->
        case client.health_check() do
          :ok ->
            latency = System.monotonic_time(:millisecond) - start_time

            %{
              available: true,
              healthy: true,
              latency_ms: latency
            }

          {:error, reason} ->
            %{
              available: true,
              healthy: false,
              error: reason
            }
        end

      {:error, reason} ->
        %{
          available: false,
          healthy: false,
          error: reason
        }
    end
  end
end
