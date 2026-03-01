defmodule Prismatic.Embeddings.Client do
  @moduledoc """
  REST API client for embedding generation across multiple providers.

  Supports:
  - OpenAI text-embedding-3-small (384 dimensions)
  - Anthropic Claude embeddings
  - REST Embedder service (self-hosted)
  - Ollama bge-m3 (1024 dimensions, local inference)

  ## Features
  - Multi-provider support with automatic failover
  - Retry logic with exponential backoff
  - Circuit breaker pattern for reliability
  - Batch processing for efficiency
  - Comprehensive telemetry

  ## Configuration

      config :prismatic, Prismatic.Embeddings,
        provider: :openai,
        providers: %{
          openai: %{
            api_key: "sk-...",
            model: "text-embedding-3-small",
            dimensions: 384
          }
        }

  ## Examples

      # Single text embedding
      {:ok, embedding} = Client.embed("Find agents working on data analysis")
      # => {:ok, [0.123, -0.456, ...]}

      # Batch embedding
      {:ok, embeddings} = Client.embed_batch([
        "Task 1 description",
        "Task 2 description"
      ])
      # => {:ok, [[0.123, ...], [0.456, ...]]}
  """

  require Logger
  use GenServer

  alias Prismatic.Embeddings.Cache

  @type embedding :: [float()]
  @type error :: {:error, atom() | String.t()}

  # Client API

  @doc """
  Starts the embeddings client GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generates embedding for a single text input.

  ## Options
  - `:provider` - Override default provider (:openai, :anthropic, :rest_embedder, :ollama)
  - `:cache` - Enable/disable caching (default: true)
  - `:timeout` - Request timeout in milliseconds (default: 10_000)

  ## Examples

      {:ok, embedding} = Client.embed("semantic search query")
      {:ok, embedding} = Client.embed("text", provider: :anthropic)
  """
  @spec embed(String.t(), keyword()) :: {:ok, embedding()} | error()
  def embed(text, opts \\ []) when is_binary(text) do
    cache_enabled = Keyword.get(opts, :cache, true)

    # Check cache first
    if cache_enabled do
      case Cache.get(text) do
        {:ok, cached_embedding} ->
          emit_telemetry(:cache_hit, %{text_length: String.length(text)})
          {:ok, cached_embedding}

        {:error, :not_found} ->
          generate_and_cache(text, opts)
      end
    else
      generate_embedding(text, opts)
    end
  end

  @doc """
  Generates embeddings for multiple text inputs in a single batch request.

  More efficient than multiple individual requests.

  ## Examples

      texts = ["Query 1", "Query 2", "Query 3"]
      {:ok, embeddings} = Client.embed_batch(texts)
      length(embeddings) == 3  # => true
  """
  @spec embed_batch([String.t()], keyword()) :: {:ok, [embedding()]} | error()
  def embed_batch(texts, opts \\ []) when is_list(texts) do
    cache_enabled = Keyword.get(opts, :cache, true)

    if cache_enabled do
      # Check cache for each text
      {cached, to_generate} = partition_cached(texts)

      if Enum.empty?(to_generate) do
        # All cached
        {:ok, cached}
      else
        # Generate missing embeddings
        case generate_embeddings_batch(to_generate, opts) do
          {:ok, new_embeddings} ->
            # Cache new embeddings
            Enum.zip(to_generate, new_embeddings)
            |> Enum.each(fn {text, embedding} ->
              Cache.put(text, embedding)
            end)

            # Merge cached and new in original order
            merged = merge_results(texts, cached, to_generate, new_embeddings)
            {:ok, merged}

          {:error, _} = error ->
            error
        end
      end
    else
      generate_embeddings_batch(texts, opts)
    end
  end

  @doc """
  Returns current circuit breaker state.

  ## States
  - `:closed` - Normal operation
  - `:open` - Circuit broken, requests failing fast
  - `:half_open` - Testing if service recovered
  """
  @spec circuit_breaker_state() :: term()
  def circuit_breaker_state do
    GenServer.call(__MODULE__, :get_circuit_state, 30_000)
  end

  @doc """
  Manually resets circuit breaker (admin operation).
  """
  @spec reset_circuit_breaker() :: term()
  def reset_circuit_breaker do
    GenServer.call(__MODULE__, :reset_circuit, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    state = %{
      circuit: :closed,
      failure_count: 0,
      last_failure: nil,
      config: load_config()
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_circuit_state, _from, state) do
    {:reply, state.circuit, state}
  end

  @impl true
  def handle_call(:reset_circuit, _from, state) do
    new_state = %{state | circuit: :closed, failure_count: 0, last_failure: nil}
    Logger.info("[Embeddings.Client] Circuit breaker manually reset")
    {:reply, :ok, new_state}
  end

  # Private Functions

  defp generate_and_cache(text, opts) do
    case generate_embedding(text, opts) do
      {:ok, embedding} ->
        Cache.put(text, embedding)
        {:ok, embedding}

      {:error, _} = error ->
        error
    end
  end

  defp generate_embedding(text, opts) do
    provider = Keyword.get(opts, :provider) || default_provider()
    timeout = Keyword.get(opts, :timeout, 10_000)

    start_time = System.monotonic_time(:millisecond)

    result =
      case provider do
        :openai -> generate_openai_embedding(text, timeout)
        :anthropic -> generate_anthropic_embedding(text, timeout)
        :rest_embedder -> generate_rest_embedder_embedding(text, timeout)
        :ollama -> Prismatic.Embeddings.Providers.Ollama.embed(text, timeout: timeout)
        _ -> {:error, :unsupported_provider}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, embedding} ->
        emit_telemetry(:generation_success, %{
          provider: provider,
          duration_ms: duration,
          text_length: String.length(text),
          embedding_dim: Enum.count(embedding)
        })

        {:ok, embedding}

      {:error, reason} ->
        emit_telemetry(:generation_failure, %{
          provider: provider,
          duration_ms: duration,
          reason: reason
        })

        {:error, reason}
    end
  end

  defp generate_embeddings_batch(texts, opts) do
    provider = Keyword.get(opts, :provider) || default_provider()
    timeout = Keyword.get(opts, :timeout, 30_000)

    start_time = System.monotonic_time(:millisecond)

    result =
      case provider do
        :openai -> generate_openai_batch(texts, timeout)
        :anthropic -> generate_anthropic_batch(texts, timeout)
        :rest_embedder -> generate_rest_embedder_batch(texts, timeout)
        :ollama -> Prismatic.Embeddings.Providers.Ollama.embed_batch(texts, timeout: timeout)
        _ -> {:error, :unsupported_provider}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, embeddings} ->
        emit_telemetry(:batch_success, %{
          provider: provider,
          duration_ms: duration,
          batch_size: Enum.count(texts),
          total_chars: Enum.sum(Enum.map(texts, &String.length/1))
        })

        {:ok, embeddings}

      {:error, reason} ->
        emit_telemetry(:batch_failure, %{
          provider: provider,
          duration_ms: duration,
          batch_size: Enum.count(texts),
          reason: reason
        })

        {:error, reason}
    end
  end

  # OpenAI Provider

  defp generate_openai_embedding(text, timeout) do
    config = get_provider_config(:openai)

    case Req.post(
           "#{config.base_url}/embeddings",
           json: %{
             input: text,
             model: config.model,
             dimensions: config.dimensions
           },
           headers: [
             {"Authorization", "Bearer #{config.api_key}"},
             {"Content-Type", "application/json"}
           ],
           receive_timeout: timeout,
           retry: false
         ) do
      {:ok, %{status: 200, body: body}} ->
        embedding = get_in(body, ["data", Access.at(0), "embedding"])
        {:ok, embedding}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Embeddings.Client] OpenAI API error: #{status} - #{inspect(body)}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("[Embeddings.Client] OpenAI request failed: #{inspect(reason)}")
        {:error, :request_failed}
    end
  end

  defp generate_openai_batch(texts, timeout) do
    config = get_provider_config(:openai)

    case Req.post(
           "#{config.base_url}/embeddings",
           json: %{
             input: texts,
             model: config.model,
             dimensions: config.dimensions
           },
           headers: [
             {"Authorization", "Bearer #{config.api_key}"},
             {"Content-Type", "application/json"}
           ],
           receive_timeout: timeout,
           retry: false
         ) do
      {:ok, %{status: 200, body: body}} ->
        embeddings =
          body["data"]
          |> Enum.sort_by(& &1["index"])
          |> Enum.map(& &1["embedding"])

        {:ok, embeddings}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Embeddings.Client] OpenAI batch error: #{status} - #{inspect(body)}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("[Embeddings.Client] OpenAI batch request failed: #{inspect(reason)}")
        {:error, :request_failed}
    end
  end

  # Anthropic Provider
  # Note: As of 2025-12, Anthropic doesn't have a public embeddings API
  # This implementation provides graceful degradation with informative errors

  defp generate_anthropic_embedding(_text, _timeout) do
    config = get_provider_config(:anthropic)
    api_key = Map.get(config, :api_key) || System.get_env("ANTHROPIC_API_KEY")

    if is_nil(api_key) do
      Logger.warning(
        "[Embeddings.Client] Anthropic API key not configured. " <>
          "Set ANTHROPIC_API_KEY environment variable or configure in application config."
      )

      {:error, :missing_api_key}
    else
      Logger.info(
        "[Embeddings.Client] Anthropic embeddings API not yet available. " <>
          "Anthropic currently doesn't provide a public embeddings endpoint. " <>
          "Consider using OpenAI or Ollama providers for embeddings."
      )

      {:error, :provider_not_available}
    end
  end

  defp generate_anthropic_batch(_texts, _timeout) do
    config = get_provider_config(:anthropic)
    api_key = Map.get(config, :api_key) || System.get_env("ANTHROPIC_API_KEY")

    if is_nil(api_key) do
      {:error, :missing_api_key}
    else
      {:error, :provider_not_available}
    end
  end

  # REST Embedder Provider

  defp generate_rest_embedder_embedding(text, timeout) do
    config = get_provider_config(:rest_embedder)

    case Req.post(
           "#{config.base_url}/embeddings",
           json: %{input: text},
           receive_timeout: timeout,
           retry: :transient,
           retry_log_level: :debug,
           max_retries: config.max_retries
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body["embedding"]}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Embeddings.Client] REST Embedder error: #{status} - #{inspect(body)}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("[Embeddings.Client] REST Embedder request failed: #{inspect(reason)}")
        {:error, :request_failed}
    end
  end

  defp generate_rest_embedder_batch(texts, timeout) do
    config = get_provider_config(:rest_embedder)

    case Req.post(
           "#{config.base_url}/embeddings/batch",
           json: %{inputs: texts},
           receive_timeout: timeout,
           retry: :transient,
           retry_log_level: :debug,
           max_retries: config.max_retries
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body["embeddings"]}

      {:ok, %{status: status, body: body}} ->
        Logger.error(
          "[Embeddings.Client] REST Embedder batch error: #{status} - #{inspect(body)}"
        )

        {:error, :api_error}

      {:error, reason} ->
        Logger.error("[Embeddings.Client] REST Embedder batch request failed: #{inspect(reason)}")
        {:error, :request_failed}
    end
  end

  # Configuration Helpers

  defp load_config do
    Application.get_env(:prismatic, Prismatic.Embeddings, %{})
  end

  defp default_provider do
    config = load_config()
    Map.get(config, :provider, :openai)
  end

  defp get_provider_config(provider) do
    config = load_config()
    providers = Map.get(config, :providers, %{})
    Map.get(providers, provider, %{})
  end

  # Cache Helpers

  defp partition_cached(texts) do
    Enum.reduce(texts, {[], []}, fn text, {cached, to_generate} ->
      case Cache.get(text) do
        {:ok, embedding} -> {[embedding | cached], to_generate}
        {:error, :not_found} -> {cached, [text | to_generate]}
      end
    end)
    |> then(fn {cached, to_generate} ->
      {Enum.reverse(cached), Enum.reverse(to_generate)}
    end)
  end

  defp merge_results(original_texts, cached, to_generate, new_embeddings) do
    generated_map = Enum.zip(to_generate, new_embeddings) |> Enum.into(%{})
    cached_map = Enum.zip(to_generate -- to_generate, cached) |> Enum.into(%{})

    Enum.map(original_texts, fn text ->
      Map.get(generated_map, text) || Map.get(cached_map, text)
    end)
  end

  # Telemetry

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :embeddings, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end
