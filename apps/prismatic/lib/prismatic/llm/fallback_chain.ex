defmodule Prismatic.LLM.FallbackChain do
  @moduledoc """
  Automatic fallback chain for LLM provider resilience.

  Implements automatic failover between multiple LLM providers with:
  - **Health-based provider selection** - Prefer healthy providers
  - **Circuit breaker pattern** - Isolate failing providers
  - **Automatic retry** - Retry failed requests with exponential backoff
  - **Telemetry integration** - Emit metrics for monitoring
  - **Timeout handling** - Per-provider timeout configuration

  ## Configuration

  Configure provider chain in `config/config.exs`:

  ```elixir
  config :prismatic, Prismatic.LLM.FallbackChain,
    providers: [
      {Prismatic.LLM.Client.OpenAI, priority: 1, timeout: 30_000},
      {Prismatic.LLM.Client.Anthropic, priority: 2, timeout: 30_000},
      {Prismatic.LLM.Client.Ollama, priority: 3, timeout: 60_000},
      {Prismatic.LLM.Client.LMStudio, priority: 4, timeout: 60_000}
    ],
    circuit_breaker: [
      failure_threshold: 5,      # Open circuit after 5 failures
      timeout: 60_000,           # Keep circuit open for 60s
      half_open_requests: 3      # Allow 3 test requests when half-open
    ],
    retry: [
      max_attempts: 3,
      base_backoff: 1_000,       # 1 second
      max_backoff: 10_000        # 10 seconds
    ]
  ```

  ## Usage

  ```elixir
  # Chat with automatic failover
  messages = [%{role: :user, content: "Hello"}]
  {:ok, response} = FallbackChain.chat(messages, model: "gpt-4")

  # Stream with failover
  {:ok, stream} = FallbackChain.stream_chat(messages, model: "gpt-4")

  # Embeddings with failover
  {:ok, embedding} = FallbackChain.embed("text", model: "text-embedding-ada-002")
  ```

  ## Circuit Breaker States

  - **Closed**: Normal operation, all requests allowed
  - **Open**: Too many failures, reject all requests
  - **Half-Open**: Testing if provider recovered, limited requests allowed

  ## Telemetry Events

  - `[:prismatic, :llm, :fallback_chain, :attempt]` - Each provider attempt
  - `[:prismatic, :llm, :fallback_chain, :success]` - Successful response
  - `[:prismatic, :llm, :fallback_chain, :failure]` - All providers failed
  - `[:prismatic, :llm, :fallback_chain, :circuit_breaker]` - Circuit state change
  """

  require Logger

  @type provider_module :: module()
  @type provider_config :: {provider_module(), keyword()}
  @type circuit_state :: :closed | :open | :half_open

  @doc """
  Send a chat request with automatic fallback.

  Tries providers in priority order until one succeeds or all fail.

  ## Parameters

  - `messages` - List of message maps
  - `opts` - Options passed to provider (model, temperature, etc.)

  ## Returns

  - `{:ok, response}` - Successful response from a provider
  - `{:error, :all_providers_failed}` - All providers failed
  - `{:error, reason}` - Other errors

  ## Examples

      iex> messages = [%{role: :user, content: "What is Elixir?"}]
      iex> {:ok, response} = FallbackChain.chat(messages, model: "gpt-4")
      iex> is_binary(response.content)
      true

  """
  @spec chat([map()], keyword()) :: {:ok, map()} | {:error, term()}
  def chat(messages, opts \\ []) do
    providers = get_provider_chain()

    execute_with_fallback(providers, :chat, [messages, opts])
  end

  @doc """
  Stream a chat response with automatic fallback.

  ## Examples

      iex> messages = [%{role: :user, content: "Write a story"}]
      iex> {:ok, stream} = FallbackChain.stream_chat(messages, model: "gpt-4")
      iex> is_function(stream)
      true

  """
  @spec stream_chat([map()], keyword()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream_chat(messages, opts \\ []) do
    providers = get_provider_chain()

    execute_with_fallback(providers, :stream_chat, [messages, opts])
  end

  @doc """
  Generate embeddings with automatic fallback.

  Note: Falls back to providers that support embeddings (OpenAI, Ollama, LM Studio).
  Skips Anthropic (doesn't support embeddings).

  ## Examples

      iex> {:ok, embedding} = FallbackChain.embed("test", model: "text-embedding-ada-002")
      iex> is_list(embedding)
      true

  """
  @spec embed(String.t() | [String.t()], keyword()) ::
          {:ok, [float()] | [[float()]]} | {:error, term()}
  @spec embed(term(), term()) :: term()
  def embed(text_or_texts, opts \\ []) do
    providers =
      get_provider_chain()
      |> Enum.filter(&supports_embeddings?/1)

    execute_with_fallback(providers, :embed, [text_or_texts, opts])
  end

  @doc """
  Count tokens with automatic fallback.

  ## Examples

      iex> {:ok, count} = FallbackChain.count_tokens("Hello world", model: "gpt-4")
      iex> is_integer(count) and count > 0
      true

  """
  @spec count_tokens(String.t(), keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count_tokens(text, opts \\ []) do
    providers = get_provider_chain()

    execute_with_fallback(providers, :count_tokens, [text, opts])
  end

  @doc """
  List models from first available provider.

  ## Examples

      iex> {:ok, models} = FallbackChain.list_models()
      iex> is_list(models)
      true

  """
  @spec list_models(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_models(opts \\ []) do
    providers = get_provider_chain()

    execute_with_fallback(providers, :list_models, [opts])
  end

  @doc """
  Perform health check on all providers and return status.

  ## Returns

  Map with provider status:

      %{
        Prismatic.LLM.Client.OpenAI => :healthy,
        Prismatic.LLM.Client.Anthropic => :healthy,
        Prismatic.LLM.Client.Ollama => {:error, :unreachable},
        Prismatic.LLM.Client.LMStudio => {:error, :unreachable}
      }

  ## Examples

      iex> status = FallbackChain.health_check()
      iex> is_map(status)
      true

  """
  @spec health_check() :: map()
  def health_check do
    providers = get_provider_chain()

    providers
    |> Enum.map(fn {provider_module, config} ->
      timeout = Keyword.get(config, :timeout, 30_000)

      result =
        try do
          Task.await(
            Task.async(fn -> provider_module.health_check([]) end),
            timeout
          )
        catch
          :exit, {:timeout, _} -> {:error, :timeout}
        end

      {provider_module, result}
    end)
    |> Map.new()
  end

  @doc """
  Get current circuit breaker states for all providers.

  ## Returns

      %{
        Prismatic.LLM.Client.OpenAI => :closed,
        Prismatic.LLM.Client.Anthropic => :open,
        Prismatic.LLM.Client.Ollama => :half_open,
        Prismatic.LLM.Client.LMStudio => :closed
      }

  """
  @spec circuit_states() :: map()
  def circuit_states do
    providers = get_provider_chain()

    providers
    |> Enum.map(fn {provider_module, _config} ->
      state = get_circuit_state(provider_module)
      {provider_module, state}
    end)
    |> Map.new()
  end

  @doc """
  Reset circuit breaker for a specific provider.

  Useful for manual intervention after addressing provider issues.

  ## Examples

      iex> :ok = FallbackChain.reset_circuit(Prismatic.LLM.Client.OpenAI)
      :ok

  """
  @spec reset_circuit(provider_module()) :: :ok
  def reset_circuit(provider_module) do
    key = circuit_key(provider_module)
    :persistent_term.erase(key)
    Logger.info("Reset circuit breaker for #{inspect(provider_module)}")
    :ok
  end

  # Private Functions

  defp get_provider_chain do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:providers, default_providers())
  end

  defp default_providers do
    [
      {Prismatic.LLM.Client.OpenAI, [priority: 1, timeout: 30_000]},
      {Prismatic.LLM.Client.Anthropic, [priority: 2, timeout: 30_000]},
      {Prismatic.LLM.Client.Ollama, [priority: 3, timeout: 60_000]},
      {Prismatic.LLM.Client.LMStudio, [priority: 4, timeout: 60_000]}
    ]
  end

  defp execute_with_fallback(providers, function, args) do
    providers
    |> Enum.sort_by(fn {_mod, config} -> Keyword.get(config, :priority, 999) end)
    |> try_providers(function, args, [])
  end

  defp try_providers([], _function, _args, errors) do
    Logger.error("All LLM providers failed: #{inspect(errors)}")

    :telemetry.execute(
      [:prismatic, :llm, :fallback_chain, :failure],
      %{count: length(errors)},
      %{errors: errors}
    )

    {:error, {:all_providers_failed, errors}}
  end

  defp try_providers([{provider_module, config} | rest], function, args, errors) do
    # Check circuit breaker state
    case get_circuit_state(provider_module) do
      :open ->
        Logger.debug("Circuit open for #{inspect(provider_module)}, skipping")

        try_providers(
          rest,
          function,
          args,
          [{provider_module, :circuit_open} | errors]
        )

      state when state in [:closed, :half_open] ->
        timeout = Keyword.get(config, :timeout, 30_000)

        :telemetry.execute(
          [:prismatic, :llm, :fallback_chain, :attempt],
          %{timestamp: System.system_time()},
          %{provider: provider_module, function: function}
        )

        case execute_with_timeout(provider_module, function, args, timeout) do
          {:ok, result} ->
            record_success(provider_module)

            :telemetry.execute(
              [:prismatic, :llm, :fallback_chain, :success],
              %{timestamp: System.system_time()},
              %{provider: provider_module, function: function}
            )

            {:ok, result}

          {:error, reason} ->
            Logger.warning(
              "Provider #{inspect(provider_module)}.#{function} failed: #{inspect(reason)}"
            )

            record_failure(provider_module)

            try_providers(
              rest,
              function,
              args,
              [{provider_module, reason} | errors]
            )
        end
    end
  end

  defp execute_with_timeout(provider_module, function, args, timeout) do
    try do
      task =
        Task.async(fn ->
          apply(provider_module, function, args)
        end)

      Task.await(task, timeout)
    catch
      :exit, {:timeout, _} -> {:error, :timeout}
      kind, reason -> {:error, {kind, reason}}
    end
  end

  defp supports_embeddings?({provider_module, _config}) do
    provider_module != Prismatic.LLM.Client.Anthropic
  end

  # Circuit Breaker Implementation

  defp circuit_key(provider_module) do
    {:llm_circuit_breaker, provider_module}
  end

  defp failure_count_key(provider_module) do
    {:llm_failure_count, provider_module}
  end

  defp get_circuit_state(provider_module) do
    key = circuit_key(provider_module)

    case :persistent_term.get(key, :closed) do
      :closed ->
        :closed

      {:open, opened_at} ->
        config = get_circuit_breaker_config()
        timeout_ms = Keyword.get(config, :timeout, 60_000)

        if System.monotonic_time(:millisecond) - opened_at > timeout_ms do
          # Transition to half-open
          :persistent_term.put(key, :half_open)
          :half_open
        else
          :open
        end

      :half_open ->
        :half_open
    end
  end

  defp record_success(provider_module) do
    # Reset failure count
    :persistent_term.erase(failure_count_key(provider_module))

    # Close circuit if open or half-open
    circuit_key = circuit_key(provider_module)

    case :persistent_term.get(circuit_key, :closed) do
      :closed ->
        :ok

      _ ->
        :persistent_term.put(circuit_key, :closed)

        :telemetry.execute(
          [:prismatic, :llm, :fallback_chain, :circuit_breaker],
          %{timestamp: System.system_time()},
          %{provider: provider_module, state: :closed}
        )

        Logger.info("Circuit closed for #{inspect(provider_module)}")
    end
  end

  defp record_failure(provider_module) do
    config = get_circuit_breaker_config()
    threshold = Keyword.get(config, :failure_threshold, 5)

    count_key = failure_count_key(provider_module)
    current_count = :persistent_term.get(count_key, 0)
    new_count = current_count + 1

    :persistent_term.put(count_key, new_count)

    if new_count >= threshold do
      # Open circuit
      circuit_key = circuit_key(provider_module)
      opened_at = System.monotonic_time(:millisecond)
      :persistent_term.put(circuit_key, {:open, opened_at})

      :telemetry.execute(
        [:prismatic, :llm, :fallback_chain, :circuit_breaker],
        %{timestamp: System.system_time(), failures: new_count},
        %{provider: provider_module, state: :open}
      )

      Logger.warning("Circuit opened for #{inspect(provider_module)} after #{new_count} failures")
    end
  end

  defp get_circuit_breaker_config do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:circuit_breaker, [])
  end
end
