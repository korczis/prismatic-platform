defmodule Prismatic.LLM.ProviderRegistry do
  @moduledoc """
  Central registry for managing LLM provider clients.

  This module provides a unified interface for discovering, configuring, and
  accessing all available LLM providers in the Prismatic Platform.

  ## Features

  - **Provider discovery** - Automatically discover all available providers
  - **Configuration management** - Centralized provider configuration
  - **Health monitoring** - Check provider status and availability
  - **Dynamic provider selection** - Select providers based on capabilities
  - **Fallback chains** - Automatic failover to alternative providers
  - **Cost tracking** - Monitor API usage and costs per provider

  ## Available Providers

  - **OpenAI** - GPT-4, GPT-3.5-turbo, embeddings
  - **Anthropic** - Claude 3.5 Sonnet, Claude 3 Opus, Claude 3 Haiku
  - **Google Gemini** - Gemini 1.5 Pro, Gemini 1.5 Flash
  - **Mistral AI** - Mistral Large, Medium, Small
  - **Ollama** - Local LLM execution (Llama 2, Mistral, CodeLlama, etc.)
  - **LM Studio** - Local LLM studio
  - **Mock** - Testing mock provider

  ## Usage Examples

  ### Get Provider Client

  ```elixir
  # Get specific provider
  {:ok, client} = ProviderRegistry.get_provider(:openai)

  # Get default provider
  {:ok, client} = ProviderRegistry.get_default_provider()

  # Get provider by capability
  {:ok, providers} = ProviderRegistry.find_by_capability(:embeddings)
  ```

  ### Check Provider Status

  ```elixir
  # Check all providers
  {:ok, statuses} = ProviderRegistry.health_check_all()

  # Check specific provider
  :ok = ProviderRegistry.health_check(:anthropic)
  ```

  ### Provider Selection

  ```elixir
  # Select best provider for task
  {:ok, provider} = ProviderRegistry.select_provider(
    capabilities: [:chat, :streaming],
    prefer: :local,  # or :cloud, :cost_effective
    fallback: true
  )
  ```

  ## Configuration

  Configure in `config/runtime.exs`:

  ```elixir
  config :prismatic, Prismatic.LLM.ProviderRegistry,
    default_provider: :openai,
    enabled_providers: [:openai, :anthropic, :gemini, :mistral, :ollama],
    fallback_chain: [:openai, :anthropic, :gemini, :ollama],
    health_check_interval: :timer.minutes(5)
  ```
  """

  require Logger

  # Provider modules mapping (all providers including local)
  @providers %{
    openai: Prismatic.LLM.Adapters.OpenAIAdapter,
    anthropic: Prismatic.LLM.Adapters.ClaudeAdapter,
    claude: Prismatic.LLM.Adapters.ClaudeAdapter,
    ollama: Prismatic.LLM.Adapters.OllamaAdapter,
    llm_cpp: Prismatic.LLM.Adapters.LlmCppAdapter,
    lm_studio: Prismatic.LLM.Adapters.LMStudioAdapter
  }

  # Provider metadata (all providers including local)
  @provider_metadata %{
    openai: %{
      name: "OpenAI",
      type: :cloud,
      cost_tier: :premium,
      latency: :low,
      requires_api_key: true,
      env_var: "OPENAI_API_KEY"
    },
    anthropic: %{
      name: "Anthropic Claude",
      type: :cloud,
      cost_tier: :premium,
      latency: :low,
      requires_api_key: true,
      env_var: "ANTHROPIC_API_KEY"
    },
    claude: %{
      name: "Claude (Anthropic)",
      type: :cloud,
      cost_tier: :premium,
      latency: :low,
      requires_api_key: true,
      env_var: "ANTHROPIC_API_KEY"
    },
    ollama: %{
      name: "Ollama",
      type: :local,
      cost_tier: :free,
      latency: :variable,
      requires_api_key: false,
      env_var: nil
    },
    llm_cpp: %{
      name: "llama.cpp",
      type: :local,
      cost_tier: :free,
      latency: :variable,
      requires_api_key: false,
      env_var: nil
    },
    lm_studio: %{
      name: "LM Studio",
      type: :local,
      cost_tier: :free,
      latency: :variable,
      requires_api_key: false,
      env_var: nil
    }
  }

  @doc """
  Lists all available provider identifiers.

  ## Examples

      iex> ProviderRegistry.list_providers()
      [:openai, :anthropic, :gemini, :mistral, :ollama, :lm_studio, :mock]
  """
  @spec list_providers() :: [atom()]
  def list_providers do
    Map.keys(@providers)
  end

  @doc """
  Gets the client module for a specific provider.

  ## Examples

      iex> ProviderRegistry.get_provider(:openai)
      {:ok, Prismatic.LLM.Client.OpenAI}

      iex> ProviderRegistry.get_provider(:invalid)
      {:error, :provider_not_found}
  """
  @spec get_provider(atom()) :: {:ok, module()} | {:error, :provider_not_found}
  def get_provider(provider_id) when is_atom(provider_id) do
    case Map.get(@providers, provider_id) do
      nil ->
        Logger.warning("[ProviderRegistry] Provider not found: #{provider_id}")
        {:error, :provider_not_found}

      module ->
        {:ok, module}
    end
  end

  @doc """
  Gets the default provider based on configuration.

  Falls back to OpenAI if no default is configured.

  ## Examples

      iex> ProviderRegistry.get_default_provider()
      {:ok, Prismatic.LLM.Client.OpenAI}
  """
  @spec get_default_provider() :: {:ok, module()}
  def get_default_provider do
    default =
      Application.get_env(:prismatic, __MODULE__, [])
      |> Keyword.get(:default_provider, :openai)

    get_provider(default)
  end

  @doc """
  Gets provider metadata including capabilities, cost, and configuration.

  ## Examples

      iex> ProviderRegistry.get_provider_info(:openai)
      {:ok, %{
        id: :openai,
        name: "OpenAI",
        module: Prismatic.LLM.Client.OpenAI,
        type: :cloud,
        cost_tier: :premium,
        configured: true,
        ...
      }}
  """
  @spec get_provider_info(atom()) :: {:ok, map()} | {:error, :provider_not_found}
  def get_provider_info(provider_id) do
    with {:ok, module} <- get_provider(provider_id),
         {:ok, config} <- module.get_config() do
      metadata = Map.get(@provider_metadata, provider_id, %{})

      info = %{
        id: provider_id,
        module: module,
        configured: is_provider_configured?(provider_id),
        capabilities: Map.get(config, :capabilities) || [],
        default_model: Map.get(config, :default_model)
      }

      {:ok, Map.merge(metadata, info)}
    end
  end

  @doc """
  Gets comprehensive information for all providers.

  ## Examples

      iex> ProviderRegistry.get_all_provider_info()
      {:ok, [
        %{id: :openai, name: "OpenAI", ...},
        %{id: :anthropic, name: "Anthropic Claude", ...},
        ...
      ]}
  """
  @spec get_all_provider_info() :: {:ok, [map()]}
  def get_all_provider_info do
    providers =
      list_providers()
      |> Enum.map(fn provider_id ->
        case get_provider_info(provider_id) do
          {:ok, info} -> info
          {:error, _} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, providers}
  end

  @doc """
  Finds providers that support specific capabilities.

  ## Examples

      iex> ProviderRegistry.find_by_capability(:embeddings)
      {:ok, [:openai, :gemini, :mistral, :ollama]}

      iex> ProviderRegistry.find_by_capability([:chat, :streaming, :vision])
      {:ok, [:openai, :gemini, :anthropic]}
  """
  @spec find_by_capability(atom() | [atom()]) :: {:ok, [atom()]}
  def find_by_capability(required_capabilities) when is_list(required_capabilities) do
    providers =
      list_providers()
      |> Enum.filter(fn provider_id ->
        case get_provider_info(provider_id) do
          {:ok, info} ->
            capabilities = Map.get(info, :capabilities) || []
            Enum.all?(required_capabilities, &(&1 in capabilities))

          {:error, _} ->
            false
        end
      end)

    {:ok, providers}
  end

  @spec find_by_capability(term()) :: term() | nil
  def find_by_capability(capability) when is_atom(capability) do
    find_by_capability([capability])
  end

  @doc """
  Finds providers by type (cloud, local, or test).

  ## Examples

      iex> ProviderRegistry.find_by_type(:local)
      {:ok, [:ollama, :lm_studio]}

      iex> ProviderRegistry.find_by_type(:cloud)
      {:ok, [:openai, :anthropic, :gemini, :mistral]}
  """
  @spec find_by_type(:cloud | :local | :test) :: {:ok, [atom()]}
  def find_by_type(type) when type in [:cloud, :local, :test] do
    providers =
      @provider_metadata
      |> Enum.filter(fn {_id, metadata} -> metadata.type == type end)
      |> Enum.map(fn {id, _metadata} -> id end)

    {:ok, providers}
  end

  @doc """
  Checks if a provider is properly configured (API keys, etc.).

  ## Examples

      iex> ProviderRegistry.is_provider_configured?(:openai)
      true  # if OPENAI_API_KEY is set

      iex> ProviderRegistry.is_provider_configured?(:ollama)
      true  # no API key required
  """
  @spec is_provider_configured?(atom()) :: boolean()
  def is_provider_configured?(provider_id) do
    metadata = Map.get(@provider_metadata, provider_id, %{})

    case metadata do
      %{requires_api_key: true, env_var: env_var} when not is_nil(env_var) ->
        System.get_env(env_var) != nil

      %{requires_api_key: false} ->
        true

      _ ->
        false
    end
  end

  @doc """
  Performs health check on a specific provider.

  ## Examples

      iex> ProviderRegistry.health_check(:openai)
      :ok

      iex> ProviderRegistry.health_check(:invalid)
      {:error, :provider_not_found}
  """
  @spec health_check(atom()) :: :ok | {:error, term()}
  def health_check(provider_id) do
    with {:ok, module} <- get_provider(provider_id) do
      module.health_check()
    end
  end

  @doc """
  Performs health check on all configured providers.

  Returns a map of provider_id => health_status.

  ## Examples

      iex> ProviderRegistry.health_check_all()
      {:ok, %{
        openai: :ok,
        anthropic: :ok,
        gemini: {:error, :unauthorized},
        ollama: {:error, :unreachable}
      }}
  """
  @spec health_check_all() :: {:ok, map()}
  def health_check_all do
    statuses =
      list_providers()
      |> Enum.map(fn provider_id ->
        status =
          if is_provider_configured?(provider_id) do
            health_check(provider_id)
          else
            {:error, :not_configured}
          end

        {provider_id, status}
      end)
      |> Enum.into(%{})

    {:ok, statuses}
  end

  @doc """
  Selects the best provider based on criteria.

  ## Options

  - `:capabilities` - Required capabilities (list of atoms)
  - `:prefer` - Preference: `:local`, `:cloud`, `:cost_effective`, `:fast`
  - `:exclude` - Providers to exclude (list of atoms)
  - `:fallback` - Enable fallback to alternative providers (boolean)

  ## Examples

      iex> ProviderRegistry.select_provider(
      ...>   capabilities: [:chat, :streaming],
      ...>   prefer: :local
      ...> )
      {:ok, :ollama}

      iex> ProviderRegistry.select_provider(
      ...>   capabilities: [:embeddings],
      ...>   prefer: :cost_effective
      ...> )
      {:ok, :mistral}
  """
  @spec select_provider(keyword()) :: {:ok, atom()} | {:error, :no_provider_available}
  def select_provider(opts \\ []) do
    required_capabilities = Keyword.get(opts, :capabilities, [])
    preference = Keyword.get(opts, :prefer, :any)
    exclude = Keyword.get(opts, :exclude, [])

    with {:ok, capable_providers} <- find_by_capability(required_capabilities) do
      candidates =
        capable_providers
        |> Enum.reject(&(&1 in exclude))
        |> Enum.filter(&is_provider_configured?/1)

      selected =
        case preference do
          :local ->
            find_local_provider(candidates)

          :cloud ->
            find_cloud_provider(candidates)

          :cost_effective ->
            find_cost_effective_provider(candidates)

          :fast ->
            find_fast_provider(candidates)

          :any ->
            List.first(candidates)
        end

      case selected do
        nil -> {:error, :no_provider_available}
        provider_id -> {:ok, provider_id}
      end
    end
  end

  @doc """
  Gets the fallback chain for a provider.

  Returns a list of provider IDs to try in order if the primary fails.

  ## Examples

      iex> ProviderRegistry.get_fallback_chain(:openai)
      {:ok, [:openai, :anthropic, :gemini, :ollama]}
  """
  @spec get_fallback_chain(atom()) :: {:ok, [atom()]}
  def get_fallback_chain(primary_provider) do
    default_chain = [primary_provider, :openai, :anthropic, :gemini, :ollama]

    configured_chain =
      Application.get_env(:prismatic, __MODULE__, [])
      |> Keyword.get(:fallback_chain, default_chain)

    # Ensure primary is first, remove duplicates
    chain =
      [primary_provider | configured_chain]
      |> Enum.uniq()
      |> Enum.filter(&is_provider_configured?/1)

    {:ok, chain}
  end

  ## Private Helper Functions

  defp find_local_provider(candidates) do
    {:ok, local_providers} = find_by_type(:local)
    Enum.find(candidates, &(&1 in local_providers))
  end

  defp find_cloud_provider(candidates) do
    {:ok, cloud_providers} = find_by_type(:cloud)
    Enum.find(candidates, &(&1 in cloud_providers))
  end

  defp find_cost_effective_provider(candidates) do
    candidates
    |> Enum.map(fn provider_id ->
      metadata = Map.get(@provider_metadata, provider_id, %{})
      cost_score = cost_tier_to_score(Map.get(metadata, :cost_tier))
      {provider_id, cost_score}
    end)
    |> Enum.sort_by(fn {_id, score} -> score end)
    |> List.first()
    |> case do
      {provider_id, _score} -> provider_id
      nil -> nil
    end
  end

  defp find_fast_provider(candidates) do
    candidates
    |> Enum.map(fn provider_id ->
      metadata = Map.get(@provider_metadata, provider_id, %{})
      latency_score = latency_to_score(Map.get(metadata, :latency))
      {provider_id, latency_score}
    end)
    |> Enum.sort_by(fn {_id, score} -> score end)
    |> List.first()
    |> case do
      {provider_id, _score} -> provider_id
      nil -> nil
    end
  end

  defp cost_tier_to_score(:free), do: 0
  defp cost_tier_to_score(:low), do: 1
  defp cost_tier_to_score(:medium), do: 2
  defp cost_tier_to_score(:premium), do: 3
  defp cost_tier_to_score(_), do: 999

  defp latency_to_score(:instant), do: 0
  defp latency_to_score(:low), do: 1
  defp latency_to_score(:medium), do: 2
  defp latency_to_score(:high), do: 3
  defp latency_to_score(:variable), do: 4
  defp latency_to_score(_), do: 999
end
