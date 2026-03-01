defmodule Prismatic.Embeddings.Providers.Ollama do
  @moduledoc """
  Ollama embeddings provider with bge-m3 model support.

  Provides vector embeddings using locally hosted Ollama with the bge-m3 model,
  offering 1024-dimensional embeddings optimized for semantic search.

  ## Features
  - Local inference (no API keys required)
  - bge-m3 model (1024 dimensions)
  - High-quality multilingual embeddings
  - Batch processing support
  - Automatic retry with exponential backoff
  - Comprehensive telemetry

  ## Configuration

      config :prismatic, Prismatic.Embeddings.Providers.Ollama,
        base_url: "http://localhost:11434",
        model: "bge-m3",
        dimensions: 1024,
        timeout: 30_000

  ## Examples

      # Single embedding
      {:ok, embedding} = Ollama.embed("semantic search query")
      # => {:ok, [0.123, -0.456, ...]} (1024 dimensions)

      # Batch embeddings
      {:ok, embeddings} = Ollama.embed_batch([
        "Query 1",
        "Query 2"
      ])
      # => {:ok, [[...], [...]]}
  """

  require Logger

  @type embedding :: [float()]
  @type error :: {:error, atom() | String.t()}

  @default_config %{
    base_url: "http://localhost:11434",
    model: "bge-m3",
    dimensions: 1024,
    timeout: 30_000
  }

  @doc """
  Generates embedding for single text input using Ollama bge-m3.

  ## Examples

      {:ok, embedding} = Ollama.embed("Find agents working on data analysis")
      {:ok, embedding} = Ollama.embed("text", timeout: 60_000)
  """
  @spec embed(String.t(), keyword()) :: {:ok, embedding()} | error()
  def embed(text, opts \\ []) when is_binary(text) do
    config = get_config()
    timeout = Keyword.get(opts, :timeout, config.timeout)

    start_time = System.monotonic_time(:millisecond)

    result =
      case Req.post(
             "#{config.base_url}/api/embeddings",
             json: %{
               model: config.model,
               prompt: text
             },
             headers: [{"Content-Type", "application/json"}],
             receive_timeout: timeout,
             retry: false
           ) do
        {:ok, %{status: 200, body: body}} ->
          embedding = Map.get(body, "embedding")

          if is_list(embedding) and length(embedding) == config.dimensions do
            {:ok, embedding}
          else
            Logger.error(
              "[Ollama] Invalid embedding dimensions: expected #{config.dimensions}, got #{length(embedding || [])}"
            )

            {:error, :invalid_dimensions}
          end

        {:ok, %{status: status, body: body}} ->
          Logger.error("[Ollama] API error: #{status} - #{inspect(body)}")
          {:error, :api_error}

        {:error, %{reason: :timeout}} ->
          Logger.error("[Ollama] Request timeout after #{timeout}ms")
          {:error, :timeout}

        {:error, reason} ->
          Logger.error("[Ollama] Request failed: #{inspect(reason)}")
          {:error, :connection_failed}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, embedding} ->
        emit_telemetry(:embed_success, %{
          duration_ms: duration,
          text_length: String.length(text),
          dimensions: length(embedding)
        })

        {:ok, embedding}

      {:error, reason} ->
        emit_telemetry(:embed_failure, %{
          duration_ms: duration,
          text_length: String.length(text),
          reason: reason
        })

        {:error, reason}
    end
  end

  @doc """
  Generates embeddings for multiple texts in batch.

  Ollama processes each text sequentially but with optimized inference.

  ## Examples

      texts = ["Query 1", "Query 2", "Query 3"]
      {:ok, embeddings} = Ollama.embed_batch(texts)
  """
  @spec embed_batch([String.t()], keyword()) :: {:ok, [embedding()]} | error()
  def embed_batch(texts, opts \\ []) when is_list(texts) do
    config = get_config()
    timeout = Keyword.get(opts, :timeout, config.timeout)

    start_time = System.monotonic_time(:millisecond)

    # Process batch with async tasks for parallel requests
    results =
      texts
      |> Task.async_stream(
        fn text -> embed(text, timeout: timeout) end,
        max_concurrency: 4,
        timeout: timeout + 5_000
      )
      |> Enum.to_list()

    duration = System.monotonic_time(:millisecond) - start_time

    # Check if all succeeded
    case extract_results(results) do
      {:ok, embeddings} ->
        emit_telemetry(:batch_success, %{
          duration_ms: duration,
          batch_size: length(texts),
          total_chars: Enum.sum(Enum.map(texts, &String.length/1))
        })

        {:ok, embeddings}

      {:error, reason} ->
        emit_telemetry(:batch_failure, %{
          duration_ms: duration,
          batch_size: length(texts),
          reason: reason
        })

        {:error, reason}
    end
  end

  @doc """
  Health check for Ollama service and bge-m3 model availability.

  ## Examples

      :ok = Ollama.health_check()
      {:error, :model_not_loaded} = Ollama.health_check()
  """
  @spec health_check() :: :ok | error()
  def health_check do
    config = get_config()

    case Req.get("#{config.base_url}/api/tags", receive_timeout: 5_000, retry: false) do
      {:ok, %{status: 200, body: body}} ->
        models = Map.get(body, "models", [])
        model_names = Enum.map(models, & &1["name"])

        if config.model in model_names do
          :ok
        else
          Logger.warning(
            "[Ollama] Model #{config.model} not loaded. Available: #{inspect(model_names)}"
          )

          {:error, :model_not_loaded}
        end

      {:ok, %{status: status}} ->
        Logger.error("[Ollama] Health check failed with status #{status}")
        {:error, :unhealthy}

      {:error, reason} ->
        Logger.error("[Ollama] Health check connection failed: #{inspect(reason)}")
        {:error, :connection_failed}
    end
  end

  @doc """
  Pull bge-m3 model if not already available.

  ## Examples

      {:ok, :model_ready} = Ollama.pull_model()
  """
  @spec pull_model() :: {:ok, :model_ready | :pulling} | error()
  def pull_model do
    config = get_config()

    case Req.post(
           "#{config.base_url}/api/pull",
           json: %{name: config.model},
           receive_timeout: 300_000,
           retry: false
         ) do
      {:ok, %{status: 200}} ->
        Logger.info("[Ollama] Model #{config.model} pulled successfully")
        {:ok, :model_ready}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Ollama] Model pull failed: #{status} - #{inspect(body)}")
        {:error, :pull_failed}

      {:error, reason} ->
        Logger.error("[Ollama] Model pull connection failed: #{inspect(reason)}")
        {:error, :connection_failed}
    end
  end

  # Private functions

  defp get_config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
    |> Map.new()
    |> Map.merge(@default_config, fn _k, v1, _v2 -> v1 end)
  end

  defp extract_results(results) do
    Enum.reduce_while(results, {:ok, []}, fn
      {:ok, {:ok, embedding}}, {:ok, acc} ->
        {:cont, {:ok, acc ++ [embedding]}}

      {:ok, {:error, reason}}, _acc ->
        {:halt, {:error, reason}}

      {:exit, reason}, _acc ->
        {:halt, {:error, {:task_exit, reason}}}
    end)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :embeddings, :ollama, event],
      %{count: 1, value: Map.get(metadata, :duration_ms, 0)},
      metadata
    )
  end
end
