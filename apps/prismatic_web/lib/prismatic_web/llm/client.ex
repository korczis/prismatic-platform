defmodule PrismaticWeb.LLM.Client do
  @moduledoc """
  Unified LLM Client with backend abstraction.

  Provides a single entry point for all LLM operations with support for
  multiple local backends (Ollama, LM Studio) using OpenAI-compatible APIs.

  ## Features

  - ✅ Backend abstraction (`:ollama` | `:lmstudio`)
  - ✅ OpenAI-compatible API for both backends
  - ✅ Circuit breaker for fail-fast behavior
  - ✅ Comprehensive telemetry instrumentation
  - ✅ Configuration validation
  - ✅ Exponential backoff retry logic

  ## Configuration

  Set via environment variables:

      export LLM_BACKEND=ollama          # or: lmstudio
      export OLLAMA_HOST=http://127.0.0.1:11434
      export OLLAMA_MODEL=llama3.1:8b
      export OLLAMA_OPENAI_COMPAT=true
      export LLM_TIMEOUT_MS=120000
      export LLM_STREAM=false

  ## Usage

      # Simple chat completion
      {:ok, response} = LLMClient.ask("What is the capital of France?")

      # With explicit backend
      {:ok, response} = LLMClient.ask("Hello", backend: :ollama)

      # Streaming (if enabled)
      {:ok, stream} = LLMClient.stream("Tell me a story")
      stream |> Enum.each(&IO.write/1)

      # Health check
      :ok = LLMClient.health_check(:ollama)

      # List models
      {:ok, models} = LLMClient.list_models(:ollama)

  ## Error Handling

  Returns standardized error tuples:

      {:error, :backend_not_configured} - LLM_BACKEND not set
      {:error, :circuit_open} - Circuit breaker open (backend failing)
      {:error, :connection_refused} - Backend not running
      {:error, :timeout} - Request exceeded timeout
      {:error, :model_not_found} - Model not available
  """

  alias PrismaticWeb.LLM.Client.CircuitBreaker
  alias PrismaticWeb.LLM.Client.LMStudioOpenAI
  alias PrismaticWeb.LLM.Client.OllamaOpenAI

  require Logger

  @type backend :: :ollama | :lmstudio
  @type prompt :: String.t()
  @type opts :: keyword()
  @type response :: String.t()
  @type error_reason ::
          :backend_not_configured
          | :invalid_backend
          | :circuit_open
          | :connection_refused
          | :timeout
          | :model_not_found
          | term()

  @doc """
  Send a chat completion request to the configured LLM backend.

  ## Options

  - `:backend` - Override default backend (`:ollama` | `:lmstudio`)
  - `:model` - Override default model
  - `:timeout` - Override default timeout (milliseconds)
  - `:temperature` - Sampling temperature (0.0-2.0)
  - `:max_tokens` - Maximum tokens to generate

  ## Examples

      {:ok, response} = ask("What is 2+2?")
      # => {:ok, "2+2 equals 4."}

      {:ok, response} = ask("Hello", backend: :lmstudio, temperature: 0.8)

  ## Returns

  - `{:ok, response}` - Successful completion with text response
  - `{:error, reason}` - Error with reason atom or tuple
  """
  @spec ask(prompt, opts) :: {:ok, response} | {:error, error_reason}
  def ask(prompt, opts \\ []) do
    with {:ok, backend} <- get_backend(opts),
         {:ok, _config} <- validate_backend_config(backend),
         :ok <- CircuitBreaker.check(backend) do
      start_time = System.monotonic_time(:millisecond)

      :telemetry.execute(
        [:app, :llm, :request, :start],
        %{timestamp: System.system_time(:millisecond)},
        %{backend: backend, prompt_length: String.length(prompt)}
      )

      result =
        case backend do
          :ollama -> OllamaOpenAI.ask(prompt, opts)
          :lmstudio -> LMStudioOpenAI.ask(prompt, opts)
        end

      duration = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, response} = success ->
          :telemetry.execute(
            [:app, :llm, :request, :stop],
            %{duration: duration, response_length: String.length(response)},
            %{backend: backend, status: :success}
          )

          CircuitBreaker.record_success(backend)
          success

        {:error, reason} = error ->
          :telemetry.execute(
            [:app, :llm, :request, :exception],
            %{duration: duration},
            %{backend: backend, error: inspect(reason)}
          )

          CircuitBreaker.record_failure(backend)
          error
      end
    end
  end

  @doc """
  Stream a chat completion from the configured LLM backend.

  Returns a stream that emits text chunks as they arrive.

  ## Options

  Same as `ask/2` plus:
  - `:chunk_callback` - Function called for each chunk

  ## Examples

      {:ok, stream} = stream("Tell me a story")
      stream |> Enum.each(&IO.write/1)

  ## Returns

  - `{:ok, Stream.t()}` - Stream of text chunks
  - `{:error, reason}` - Error with reason
  """
  @spec stream(prompt, opts) :: {:ok, Enumerable.t()} | {:error, error_reason}
  def stream(prompt, opts \\ []) do
    with {:ok, backend} <- get_backend(opts),
         {:ok, _config} <- validate_backend_config(backend),
         :ok <- CircuitBreaker.check(backend) do
      start_time = System.monotonic_time(:millisecond)

      :telemetry.execute(
        [:app, :llm, :streaming, :start],
        %{timestamp: System.system_time(:millisecond)},
        %{backend: backend}
      )

      result =
        case backend do
          :ollama -> OllamaOpenAI.stream(prompt, opts)
          :lmstudio -> LMStudioOpenAI.stream(prompt, opts)
        end

      case result do
        {:ok, stream} ->
          # Wrap stream to emit telemetry on completion
          wrapped_stream =
            Stream.transform(
              stream,
              fn -> {start_time, 0} end,
              fn chunk, {start_t, chunk_count} ->
                :telemetry.execute(
                  [:app, :llm, :streaming, :chunk],
                  %{chunk_size: String.length(chunk)},
                  %{backend: backend, chunk_number: chunk_count + 1}
                )

                {[chunk], {start_t, chunk_count + 1}}
              end,
              fn {start_t, total_chunks} ->
                duration = System.monotonic_time(:millisecond) - start_t

                :telemetry.execute(
                  [:app, :llm, :streaming, :complete],
                  %{duration: duration, total_chunks: total_chunks},
                  %{backend: backend}
                )

                CircuitBreaker.record_success(backend)
              end
            )

          {:ok, wrapped_stream}

        {:error, _reason} = error ->
          CircuitBreaker.record_failure(backend)
          error
      end
    end
  end

  @doc """
  Check health status of a specific backend.

  ## Examples

      :ok = health_check(:ollama)
      {:error, :connection_refused} = health_check(:lmstudio)

  ## Returns

  - `:ok` - Backend is healthy
  - `{:error, reason}` - Backend is unhealthy
  """
  @spec health_check(backend) :: :ok | {:error, term()}
  def health_check(backend) when backend in [:ollama, :lmstudio] do
    start_time = System.monotonic_time(:millisecond)

    result =
      case backend do
        :ollama -> OllamaOpenAI.health_check()
        :lmstudio -> LMStudioOpenAI.health_check()
      end

    duration = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:app, :llm, :backend, :health_check],
      %{duration: duration},
      %{backend: backend, status: if(match?(:ok, result), do: :healthy, else: :unhealthy)}
    )

    result
  end

  @doc """
  List available models for a specific backend.

  ## Examples

      {:ok, models} = list_models(:ollama)
      # => {:ok, ["llama3.1:8b", "mistral:latest", ...]}

  ## Returns

  - `{:ok, [String.t()]}` - List of model names
  - `{:error, reason}` - Error retrieving models
  """
  @spec list_models(backend) :: {:ok, [String.t()]} | {:error, term()}
  def list_models(backend) when backend in [:ollama, :lmstudio] do
    case backend do
      :ollama -> OllamaOpenAI.list_models()
      :lmstudio -> LMStudioOpenAI.list_models()
    end
  end

  @doc """
  Get the currently configured default backend.

  ## Examples

      {:ok, :ollama} = get_default_backend()
      {:error, :backend_not_configured} = get_default_backend()

  ## Returns

  - `{:ok, backend}` - Backend atom (`:ollama` | `:lmstudio`)
  - `{:error, :backend_not_configured}` - LLM_BACKEND not set
  """
  @spec get_default_backend() :: {:ok, backend} | {:error, :backend_not_configured}
  def get_default_backend do
    case System.get_env("LLM_BACKEND") do
      nil ->
        {:error, :backend_not_configured}

      backend_str when backend_str in ["ollama", "lmstudio"] ->
        {:ok, String.to_existing_atom(backend_str)}

      invalid ->
        Logger.error("Invalid LLM_BACKEND: #{invalid}. Must be 'ollama' or 'lmstudio'")
        {:error, :invalid_backend}
    end
  rescue
    ArgumentError ->
      {:error, :invalid_backend}
  end

  # Private functions

  defp get_backend(opts) do
    case Keyword.get(opts, :backend) do
      nil -> get_default_backend()
      backend when backend in [:ollama, :lmstudio] -> {:ok, backend}
      invalid -> {:error, {:invalid_backend, invalid}}
    end
  end

  defp validate_backend_config(backend) do
    case backend do
      :ollama ->
        model = System.get_env("OLLAMA_MODEL")

        if model do
          {:ok, %{backend: :ollama, model: model}}
        else
          Logger.error("""
          OLLAMA_MODEL not configured.
          Set: export OLLAMA_MODEL=llama3.1:8b
          Run: mix llm.health to list available models
          """)

          {:error, :model_not_configured}
        end

      :lmstudio ->
        model = System.get_env("LMSTUDIO_MODEL")

        if model do
          {:ok, %{backend: :lmstudio, model: model}}
        else
          Logger.error("""
          LMSTUDIO_MODEL not configured.
          Set: export LMSTUDIO_MODEL=<your-model>
          Run: mix llm.health to list available models
          """)

          {:error, :model_not_configured}
        end
    end
  end
end
