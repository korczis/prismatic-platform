defmodule PrismaticWeb.LLM.ProviderManager do
  @moduledoc """
  Central provider management module for LLM operations.

  Routes requests to appropriate provider adapters, manages configuration,
  and provides a unified interface for all LLM operations across multiple providers.

  ## Supported Providers

  - `"openai"` - OpenAI API (GPT models)
  - `"anthropic"` - Anthropic API (Claude models)
  - `"ollama"` - Local Ollama server
  - `"lmstudio"` - Local LM Studio server

  ## Usage

      # Chat completion
      {:ok, response} = ProviderManager.chat("openai", "gpt-4", messages, config)

      # Calculate cost
      {:ok, cost} = ProviderManager.calculate_cost("openai", "gpt-4", usage)

      # List available models
      {:ok, models} = ProviderManager.list_models_for_provider("ollama")

      # Test provider connection
      :ok = ProviderManager.test_provider_connection("anthropic", config)
  """

  alias PrismaticWeb.LLM.Providers.AnthropicAdapter
  alias PrismaticWeb.LLM.Providers.LMStudioAdapter
  alias PrismaticWeb.LLM.Providers.OllamaAdapter
  alias PrismaticWeb.LLM.Providers.OpenAIAdapter
  alias PrismaticWeb.LLM.RequestValidator
  alias PrismaticWeb.LLM.RetryPolicy

  require Logger

  @type provider :: String.t()
  @type model :: String.t()
  @type messages :: list(map())
  @type config :: map() | keyword()
  @type usage :: map()
  @type opts :: keyword()

  @type provider_info :: %{
          name: String.t(),
          type: atom(),
          models: list(String.t()),
          supports_streaming: boolean(),
          supports_functions: boolean(),
          base_url: String.t() | nil
        }

  @providers %{
    "openai" => OpenAIAdapter,
    "anthropic" => AnthropicAdapter,
    "ollama" => OllamaAdapter,
    "lmstudio" => LMStudioAdapter
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Routes a chat request to the appropriate provider adapter.

  ## Parameters

  - `provider` - Provider identifier ("openai", "anthropic", "ollama", "lmstudio")
  - `model` - Model identifier (e.g., "gpt-4", "claude-3-sonnet-20240229")
  - `messages` - List of message maps with `role` and `content`
  - `config` - Provider configuration (optional, uses application config if not provided)

  ## Options

  - `:stream` - Boolean, enable streaming (default: false)
  - `:callback` - Function to call for each streaming chunk
  - `:temperature` - Float, sampling temperature (0.0-2.0)
  - `:max_tokens` - Integer, maximum tokens to generate
  - `:timeout` - Integer, request timeout in milliseconds

  ## Examples

      # Non-streaming chat
      messages = [%{role: "user", content: "Hello!"}]
      {:ok, response} = ProviderManager.chat("openai", "gpt-4", messages)

      # Streaming chat
      callback = fn chunk -> IO.write(chunk) end
      {:ok, _} = ProviderManager.chat("openai", "gpt-4", messages, [],
                                      stream: true, callback: callback)

  ## Returns

  - `{:ok, response}` - Successful completion with response map
  - `{:error, reason}` - Error with reason atom or tuple
  """
  @spec chat(provider, model, messages, config, opts) :: {:ok, map()} | {:error, term()}
  def chat(provider, model, messages, config \\ %{}, opts \\ []) do
    with {:ok, adapter} <- get_adapter(provider),
         {:ok, merged_config} <- merge_config(provider, config),
         # Validate request before making API call
         :ok <- RequestValidator.validate_request(messages, opts) do
      # Add model and merged config to opts
      opts = Keyword.merge(opts, model: model, config: merged_config)

      Logger.debug("Routing chat request to #{provider} adapter",
        provider: provider,
        model: model,
        message_count: length(messages)
      )

      # Call adapter's chat function with retry policy
      RetryPolicy.with_retry(fn ->
        case adapter.chat(messages, opts) do
          {:ok, response} = success ->
            Logger.info("Chat completion successful",
              provider: provider,
              model: model,
              tokens: get_in(response, ["usage", "total_tokens"])
            )

            success

          {:error, reason} = error ->
            Logger.error("Chat completion failed",
              provider: provider,
              model: model,
              error: inspect(reason)
            )

            error
        end
      end)
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:unexpected_error, error}}
    end
  end

  @doc """
  Calculates the cost for LLM usage based on provider and model.

  ## Parameters

  - `provider` - Provider identifier
  - `model` - Model identifier
  - `usage` - Usage map with token counts (input_tokens, output_tokens, total_tokens)

  ## Examples

      usage = %{
        "input_tokens" => 100,
        "output_tokens" => 50,
        "total_tokens" => 150
      }
      {:ok, cost} = ProviderManager.calculate_cost("openai", "gpt-4", usage)
      # => {:ok, #Decimal<0.0075>}

  ## Returns

  - `{:ok, Decimal.t()}` - Cost as a Decimal
  - `{:error, reason}` - Error with reason
  """
  @spec calculate_cost(provider, model, usage) :: {:ok, Decimal.t()} | {:error, term()}
  def calculate_cost(provider, model, usage) do
    with {:ok, adapter} <- get_adapter(provider) do
      case adapter.calculate_cost(usage, model) do
        {:ok, cost} = success ->
          Logger.debug("Cost calculated",
            provider: provider,
            model: model,
            cost: Decimal.to_string(cost)
          )

          success

        {:error, reason} = error ->
          Logger.warning("Cost calculation failed",
            provider: provider,
            model: model,
            error: inspect(reason)
          )

          error
      end
    end
  end

  @doc """
  Validates provider configuration.

  Tests connectivity and verifies that the provider is accessible
  with the given configuration.

  ## Parameters

  - `provider` - Provider identifier
  - `config` - Configuration map to validate

  ## Examples

      config = %{api_key: "sk-..."}
      :ok = ProviderManager.validate_provider_config("openai", config)

      config = %{base_url: "http://localhost:11434"}
      :ok = ProviderManager.validate_provider_config("ollama", config)

  ## Returns

  - `:ok` - Configuration is valid and provider is accessible
  - `{:error, reason}` - Configuration is invalid or provider is unreachable
  """
  @spec validate_provider_config(provider, config) :: :ok | {:error, term()}
  def validate_provider_config(provider, config) do
    with {:ok, adapter} <- get_adapter(provider),
         {:ok, merged_config} <- merge_config(provider, config) do
      Logger.debug("Validating provider configuration", provider: provider)

      case adapter.validate_config(merged_config) do
        :ok ->
          Logger.info("Provider configuration valid", provider: provider)
          :ok

        {:error, reason} = error ->
          Logger.warning("Provider configuration invalid",
            provider: provider,
            error: inspect(reason)
          )

          error
      end
    end
  end

  @doc """
  Tests provider connection with given configuration.

  Similar to `validate_provider_config/2` but with a more descriptive name
  for connection testing use cases.

  ## Parameters

  - `provider` - Provider identifier
  - `config` - Configuration map to test

  ## Returns

  - `:ok` - Provider is accessible
  - `{:error, reason}` - Provider is unreachable or configuration is invalid
  """
  @spec test_provider_connection(provider, config) :: :ok | {:error, term()}
  def test_provider_connection(provider, config \\ %{}) do
    validate_provider_config(provider, config)
  end

  @doc """
  Lists all available providers and their information.

  Returns a list of provider maps containing metadata about each provider,
  including capabilities, supported models, and configuration requirements.

  ## Examples

      providers = ProviderManager.list_available_providers()
      # => [
      #   %{name: "openai", type: :cloud, supports_streaming: true, ...},
      #   %{name: "anthropic", type: :cloud, supports_streaming: true, ...},
      #   %{name: "ollama", type: :local, supports_streaming: true, ...},
      #   %{name: "lmstudio", type: :local, supports_streaming: true, ...}
      # ]

  ## Returns

  - List of provider info maps
  """
  @spec list_available_providers() :: list(provider_info)
  def list_available_providers do
    @providers
    |> Enum.map(fn {name, adapter} ->
      info = adapter.provider_info()
      Map.put(info, :name, name)
    end)
    |> Enum.sort_by(& &1.name)
  end

  @doc """
  Lists available models for a specific provider.

  Queries the provider adapter to retrieve the list of available models.
  For cloud providers (OpenAI, Anthropic), this returns pre-configured model lists.
  For local providers (Ollama, LM Studio), this queries the running server.

  ## Parameters

  - `provider` - Provider identifier

  ## Examples

      {:ok, models} = ProviderManager.list_models_for_provider("openai")
      # => {:ok, ["gpt-3.5-turbo", "gpt-4", "gpt-4-turbo", ...]}

      {:ok, models} = ProviderManager.list_models_for_provider("ollama")
      # => {:ok, ["llama3.1:8b", "mistral:latest", ...]}

  ## Returns

  - `{:ok, list(String.t())}` - List of model identifiers
  - `{:error, reason}` - Error retrieving models
  """
  @spec list_models_for_provider(provider) :: {:ok, list(String.t())} | {:error, term()}
  def list_models_for_provider(provider) do
    with {:ok, adapter} <- get_adapter(provider) do
      Logger.debug("Fetching models for provider", provider: provider)

      case adapter.list_models() do
        {:ok, models} = success ->
          Logger.info("Models retrieved",
            provider: provider,
            count: length(models)
          )

          success

        {:error, reason} = error ->
          Logger.warning("Failed to retrieve models",
            provider: provider,
            error: inspect(reason)
          )

          error
      end
    end
  end

  @doc """
  Gets provider information without making external calls.

  Returns cached provider metadata including capabilities and default configuration.

  ## Parameters

  - `provider` - Provider identifier

  ## Examples

      {:ok, info} = ProviderManager.get_provider_info("openai")
      # => {:ok, %{name: "OpenAI", type: :cloud, ...}}

  ## Returns

  - `{:ok, provider_info}` - Provider information map
  - `{:error, :unknown_provider}` - Provider not found
  """
  @spec get_provider_info(provider) :: {:ok, provider_info} | {:error, :unknown_provider}
  def get_provider_info(provider) do
    with {:ok, adapter} <- get_adapter(provider) do
      info = adapter.provider_info()
      {:ok, Map.put(info, :name, provider)}
    end
  end

  @doc """
  Lists all supported provider identifiers.

  ## Examples

      providers = ProviderManager.list_provider_names()
      # => ["anthropic", "lmstudio", "ollama", "openai"]

  ## Returns

  - List of provider identifier strings
  """
  @spec list_provider_names() :: list(String.t())
  def list_provider_names do
    @providers
    |> Map.keys()
    |> Enum.sort()
  end

  @doc """
  Checks if a provider is supported.

  ## Parameters

  - `provider` - Provider identifier to check

  ## Examples

      ProviderManager.provider_supported?("openai")
      # => true

      ProviderManager.provider_supported?("unknown")
      # => false

  ## Returns

  - `true` if provider is supported
  - `false` if provider is not supported
  """
  @spec provider_supported?(provider) :: boolean()
  def provider_supported?(provider) do
    Map.has_key?(@providers, provider)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @doc false
  @spec get_adapter(provider) :: {:ok, module()} | {:error, :unknown_provider}
  defp get_adapter(provider) when is_binary(provider) do
    case Map.fetch(@providers, provider) do
      {:ok, adapter} ->
        {:ok, adapter}

      :error ->
        Logger.error("Unknown provider requested",
          provider: provider,
          available: Map.keys(@providers)
        )

        {:error, :unknown_provider}
    end
  end

  @doc false
  @spec merge_config(provider, config) :: {:ok, map()} | {:error, term()}
  defp merge_config(provider, user_config) do
    # Load application configuration
    app_config = Application.get_env(:prismatic_web, :llm, [])
    provider_config = get_in(app_config, [:providers, provider]) || %{}

    # Convert keyword list to map if necessary
    user_config = normalize_config(user_config)
    provider_config = normalize_config(provider_config)

    # Merge: user config takes precedence over app config
    merged = Map.merge(provider_config, user_config)

    {:ok, merged}
  end

  @doc false
  @spec normalize_config(config) :: map()
  defp normalize_config(config) when is_list(config), do: Map.new(config)
  defp normalize_config(config) when is_map(config), do: config
  defp normalize_config(_), do: %{}
end
