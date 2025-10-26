defmodule Prismatic.LLM.Provider do
  @moduledoc """
  Unified LLM Provider interface for the Living AI Society.

  This module defines the standardized structure for all LLM providers in the
  Prismatic ecosystem, enabling agents to seamlessly switch between and share
  different AI models (OpenAI, Claude, DeepSeek, Phi, Ollama, etc.).

  ## Architecture

  Each provider is wrapped in a unified structure:

      %Prismatic.LLM.Provider{
        id: :claude,
        name: "Claude 3 Opus",
        interface: Prismatic.LLM.Clients.Claude,
        capabilities: [:reasoning, :multimodal, :fast_context],
        state: %{tokens_used: 0, last_response: nil}
      }

  ## Capabilities

  - `:reasoning` - Advanced logical reasoning
  - `:multimodal` - Vision, audio, document processing
  - `:fast_context` - Large context window processing
  - `:coding` - Code generation and analysis
  - `:math` - Mathematical computation
  - `:creative` - Creative writing and generation
  - `:factual` - Factual knowledge and retrieval
  - `:conversational` - Natural conversation abilities

  ## Usage

      # Get Claude provider for reasoning tasks
      provider = ProviderRegistry.get_provider(:claude)

      # Chat with provider
      {:ok, response} = Provider.chat(provider, messages, context, opts)

      # Stream responses
      {:ok, stream} = Provider.stream(provider, messages, context, opts)
  """

  @type capability ::
          :reasoning
          | :multimodal
          | :fast_context
          | :coding
          | :math
          | :creative
          | :factual
          | :conversational

  @type provider_state :: %{
          tokens_used: non_neg_integer(),
          last_response: term() | nil,
          health_status: :healthy | :degraded | :unhealthy,
          performance_metrics: %{
            avg_response_time_ms: float(),
            success_rate: float(),
            requests_count: non_neg_integer()
          }
        }

  @type t :: %__MODULE__{
          id: atom(),
          name: String.t(),
          interface: module(),
          capabilities: [capability()],
          state: provider_state(),
          config: map(),
          metadata: map()
        }

  @enforce_keys [:id, :name, :interface, :capabilities]
  defstruct [
    :id,
    :name,
    :interface,
    :capabilities,
    state: %{
      tokens_used: 0,
      last_response: nil,
      health_status: :healthy,
      performance_metrics: %{
        avg_response_time_ms: 0.0,
        success_rate: 1.0,
        requests_count: 0
      }
    },
    config: %{},
    metadata: %{}
  ]

  alias Prismatic.LLM.Provider

  @doc """
  Chat with the provider using the unified interface.
  """
  @spec chat(t(), list(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def chat(%Provider{} = provider, messages, context \\ %{}, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    case provider.interface.chat(messages, context, opts) do
      {:ok, _response} = result ->
        # Update provider state with success metrics
        update_provider_metrics(provider, start_time, :success)
        result

      {:error, _reason} = error ->
        # Update provider state with error metrics
        update_provider_metrics(provider, start_time, :error)
        error
    end
  end

  @doc """
  Stream chat responses from the provider.
  """
  @spec stream(t(), list(), map(), keyword()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream(%Provider{} = provider, messages, context \\ %{}, opts \\ []) do
    case provider.interface.stream(messages, context, opts) do
      {:ok, _stream} = result ->
        # Note: streaming metrics are more complex, track at stream completion
        result

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Generate embeddings using the provider.
  """
  @spec embed(t(), String.t() | [String.t()], keyword()) ::
          {:ok, [float()] | [[float()]]} | {:error, term()}
  def embed(%Provider{} = provider, text, opts \\ []) do
    if :embeddings in provider.capabilities do
      provider.interface.embed(text, opts)
    else
      {:error, :embeddings_not_supported}
    end
  end

  @doc """
  Check provider health status.
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%Provider{} = provider) do
    provider.interface.health_check([])
  end

  @doc """
  Update provider performance metrics.
  """
  @spec update_provider_metrics(t(), integer(), :success | :error) :: t()
  def update_provider_metrics(%Provider{} = provider, start_time, result) do
    end_time = System.monotonic_time(:millisecond)
    response_time = end_time - start_time

    current_metrics = provider.state.performance_metrics
    new_count = current_metrics.requests_count + 1

    # Calculate new average response time
    new_avg_response_time =
      (current_metrics.avg_response_time_ms * current_metrics.requests_count + response_time) /
        new_count

    # Calculate new success rate
    successes =
      case result do
        :success -> round(current_metrics.success_rate * current_metrics.requests_count) + 1
        :error -> round(current_metrics.success_rate * current_metrics.requests_count)
      end

    new_success_rate = successes / new_count

    # Update health status based on success rate
    new_health_status =
      cond do
        new_success_rate >= 0.95 -> :healthy
        new_success_rate >= 0.80 -> :degraded
        true -> :unhealthy
      end

    new_metrics = %{
      avg_response_time_ms: new_avg_response_time,
      success_rate: new_success_rate,
      requests_count: new_count
    }

    new_state = %{
      provider.state
      | performance_metrics: new_metrics,
        health_status: new_health_status
    }

    %{provider | state: new_state}
  end

  @doc """
  Check if provider has specific capability.
  """
  @spec has_capability?(t(), capability()) :: boolean()
  def has_capability?(%Provider{} = provider, capability) do
    capability in provider.capabilities
  end

  @doc """
  Get provider suitability score for given capabilities.
  Higher score means better match.
  """
  @spec suitability_score(t(), [capability()]) :: float()
  def suitability_score(%Provider{} = provider, required_capabilities) do
    capability_score =
      Enum.count(required_capabilities, &has_capability?(provider, &1)) /
        max(length(required_capabilities), 1)

    health_score =
      case provider.state.health_status do
        :healthy -> 1.0
        :degraded -> 0.7
        :unhealthy -> 0.3
      end

    performance_score = min(provider.state.performance_metrics.success_rate, 1.0)

    # Weighted average: capabilities (50%), health (30%), performance (20%)
    capability_score * 0.5 + health_score * 0.3 + performance_score * 0.2
  end
end
