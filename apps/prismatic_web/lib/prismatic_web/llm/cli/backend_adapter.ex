defmodule PrismaticWeb.LLM.CLI.BackendAdapter do
  @moduledoc """
  Thin integration layer between CLI modules and RuntimeAdapter.

  This module provides a simplified interface for CLI components to interact
  with LLM backends through the centralized RuntimeAdapter, enabling:

  - Unified backend communication (Ollama, LM Studio, OpenRouter)
  - Consistent error handling and formatting
  - Easy testing via behaviour-based mocking
  - Integration testing with actual local backends

  ## Architecture

  ```
  CLI Session/Streamer
        │
        ▼
  BackendAdapter (this module)
        │
        ▼
  RuntimeAdapter (core LLM orchestration)
        │
        ▼
  LLM Providers (Ollama, LM Studio, OpenRouter)
  ```

  ## Usage

  ```elixir
  # Send a chat request
  {:ok, response} = BackendAdapter.chat(messages, config)

  # Stream a response
  {:ok, stream} = BackendAdapter.stream(messages, config, callback)

  # Check backend health
  {:ok, info} = BackendAdapter.health_check(:ollama)
  ```
  """

  alias Prismatic.LLM.RuntimeAdapter

  require Logger

  @type message :: %{role: atom(), content: String.t()}
  @type config :: %{
          optional(:backend) => atom(),
          optional(:model) => String.t(),
          optional(:temperature) => float(),
          optional(:stream) => boolean()
        }
  @type backend_info :: %{
          name: atom(),
          status: atom(),
          host: String.t() | nil,
          models: [String.t()] | nil,
          error: term() | nil
        }

  @doc """
  Send a chat request through RuntimeAdapter.

  Returns the assistant's response content on success.

  ## Parameters

  - `messages` - List of message maps with :role and :content
  - `config` - Configuration map with backend, model, temperature

  ## Examples

      iex> BackendAdapter.chat([%{role: :user, content: "Hello"}], %{backend: :ollama})
      {:ok, "Hello! How can I help you today?"}
  """
  @spec chat([message()], config()) :: {:ok, String.t()} | {:error, term()}
  def chat(messages, config) do
    request = build_request(messages, config, stream: false)

    case RuntimeAdapter.send_request(request) do
      {:ok, %{content: content}} ->
        {:ok, content}

      {:ok, response} when is_binary(response) ->
        {:ok, response}

      {:ok, response} ->
        extract_content(response)

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e in [RuntimeError, ArgumentError, Jason.DecodeError, ErlangError] ->
      Logger.error("BackendAdapter.chat error: #{inspect(e)}")
      {:error, e}
  catch
    :exit, {:noproc, _} ->
      {:error, :runtime_adapter_not_running}

    :exit, reason ->
      Logger.error("BackendAdapter.chat exit: #{inspect(reason)}")
      {:error, {:exit, reason}}
  end

  @doc """
  Stream a response through RuntimeAdapter.

  Calls the provided callback for each token received, then returns
  the complete accumulated content.

  ## Parameters

  - `messages` - List of message maps with :role and :content
  - `config` - Configuration map with backend, model, temperature
  - `callback` - Function called with each token: `fn token -> :ok end`

  ## Examples

      iex> BackendAdapter.stream(messages, config, fn token -> IO.write(token) end)
      {:ok, "Complete response content"}
  """
  @spec stream([message()], config(), (String.t() -> any())) :: {:ok, String.t()} | {:error, term()}
  def stream(messages, config, callback \\ fn _ -> :ok end) do
    request = build_request(messages, config, stream: true)

    case RuntimeAdapter.stream_request(request) do
      {:ok, stream} when is_function(stream) or is_struct(stream, Stream) ->
        content = process_stream(stream, callback)
        {:ok, content}

      {:ok, content} when is_binary(content) ->
        callback.(content)
        {:ok, content}

      {:ok, response} ->
        case extract_content(response) do
          {:ok, content} ->
            callback.(content)
            {:ok, content}

          error ->
            error
        end

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e in [RuntimeError, ArgumentError, Jason.DecodeError, ErlangError] ->
      Logger.error("BackendAdapter.stream error: #{inspect(e)}")
      {:error, e}
  catch
    :exit, {:noproc, _} ->
      {:error, :runtime_adapter_not_running}

    :exit, reason ->
      Logger.error("BackendAdapter.stream exit: #{inspect(reason)}")
      {:error, {:exit, reason}}
  end

  @doc """
  Check the health of a specific backend.

  Returns backend info including status, host, and available models.

  ## Parameters

  - `backend` - Backend atom (:ollama, :lmstudio, :openrouter, :auto)

  ## Examples

      iex> BackendAdapter.health_check(:ollama)
      {:ok, %{name: :ollama, status: :healthy, host: "http://127.0.0.1:11434", models: ["llama3.1:8b"]}}
  """
  @spec health_check(atom()) :: {:ok, backend_info()} | {:error, term()}
  def health_check(backend) do
    case backend do
      :auto ->
        detect_available_backend()

      :ollama ->
        check_ollama()

      :lmstudio ->
        check_lmstudio()

      :openrouter ->
        check_openrouter()

      other ->
        {:ok, %{name: other, status: :unknown, host: nil, models: nil, error: nil}}
    end
  end

  @doc """
  Detect the first available backend.

  Tries backends in order: ollama, lmstudio, openrouter.

  ## Examples

      iex> BackendAdapter.detect_available_backend()
      {:ok, %{name: :ollama, status: :healthy, ...}}
  """
  @spec detect_available_backend() :: {:ok, backend_info()} | {:error, :no_backend_available}
  def detect_available_backend do
    backends = [:ollama, :lmstudio, :openrouter]

    result =
      Enum.find_value(backends, fn backend ->
        case health_check(backend) do
          {:ok, %{status: status} = info} when status in [:healthy, :configured] ->
            {:ok, info}

          _ ->
            nil
        end
      end)

    case result do
      {:ok, _} = success -> success
      nil -> {:error, :no_backend_available}
    end
  end

  @doc """
  List available models for a backend.

  ## Examples

      iex> BackendAdapter.list_models(:ollama)
      {:ok, ["llama3.1:8b", "mistral:7b"]}
  """
  @spec list_models(atom()) :: {:ok, [String.t()]} | {:error, term()}
  def list_models(backend) do
    case health_check(backend) do
      {:ok, %{models: models}} when is_list(models) ->
        {:ok, models}

      {:ok, _} ->
        {:ok, []}

      error ->
        error
    end
  end

  # Private functions

  defp build_request(messages, config, opts) do
    formatted_messages = format_messages(messages)
    stream = Keyword.get(opts, :stream, false)

    %{
      messages: formatted_messages,
      model: Map.get(config, :model) || default_model(Map.get(config, :backend)),
      temperature: Map.get(config, :temperature, 0.7),
      stream: stream,
      provider: map_backend_to_provider(Map.get(config, :backend))
    }
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{
        role: to_string(Map.get(msg, :role) || Map.get(msg, "role")),
        content: Map.get(msg, :content) || Map.get(msg, "content")
      }
    end)
  end

  defp map_backend_to_provider(:ollama), do: :ollama
  defp map_backend_to_provider(:lmstudio), do: :lm_studio
  defp map_backend_to_provider(:openrouter), do: :openai
  defp map_backend_to_provider(_), do: :ollama

  defp default_model(:ollama), do: "llama3.1:8b"
  defp default_model(:lmstudio), do: "local-model"
  defp default_model(:openrouter), do: "meta-llama/llama-3.1-8b-instruct"
  defp default_model(_), do: "llama3.1:8b"

  defp extract_content(%{content: content}), do: {:ok, content}
  defp extract_content(%{"content" => content}), do: {:ok, content}

  defp extract_content(%{"choices" => [%{"message" => %{"content" => content}} | _]}), do: {:ok, content}

  defp extract_content(%{choices: [%{message: %{content: content}} | _]}), do: {:ok, content}
  defp extract_content(response) when is_binary(response), do: {:ok, response}
  defp extract_content(_), do: {:error, :invalid_response_format}

  defp process_stream(stream, callback) do
    Enum.reduce(stream, "", fn chunk, acc ->
      token = extract_token(chunk)

      if token do
        callback.(token)
        acc <> token
      else
        acc
      end
    end)
  end

  defp extract_token(%{content: content}), do: content
  defp extract_token(%{"content" => content}), do: content
  defp extract_token(%{"delta" => %{"content" => content}}), do: content
  defp extract_token(%{delta: %{content: content}}), do: content
  defp extract_token(token) when is_binary(token), do: token
  defp extract_token(_), do: nil

  defp check_ollama do
    host = System.get_env("OLLAMA_HOST", "http://127.0.0.1:11434")

    case Req.get("#{host}/v1/models", receive_timeout: 5_000) do
      {:ok, %{status: 200, body: body}} ->
        models = extract_models(body)
        {:ok, %{name: :ollama, status: :healthy, host: host, models: models, error: nil}}

      {:ok, %{status: status}} ->
        {:ok, %{name: :ollama, status: :error, host: host, models: nil, error: "HTTP #{status}"}}

      {:error, reason} ->
        {:ok, %{name: :ollama, status: :error, host: host, models: nil, error: reason}}
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      {:ok, %{name: :ollama, status: :error, host: nil, models: nil, error: e}}
  end

  defp check_lmstudio do
    host = System.get_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")

    case Req.get("#{host}/v1/models", receive_timeout: 5_000) do
      {:ok, %{status: 200, body: body}} ->
        models = extract_models(body)
        {:ok, %{name: :lmstudio, status: :healthy, host: host, models: models, error: nil}}

      {:ok, %{status: status}} ->
        {:ok, %{name: :lmstudio, status: :error, host: host, models: nil, error: "HTTP #{status}"}}

      {:error, reason} ->
        {:ok, %{name: :lmstudio, status: :error, host: host, models: nil, error: reason}}
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      {:ok, %{name: :lmstudio, status: :error, host: nil, models: nil, error: e}}
  end

  defp check_openrouter do
    api_key = System.get_env("OPENROUTER_API_KEY")

    if api_key && api_key != "" do
      {:ok,
       %{
         name: :openrouter,
         status: :configured,
         host: "https://openrouter.ai/api/v1",
         models: nil,
         error: nil
       }}
    else
      {:ok,
       %{
         name: :openrouter,
         status: :error,
         host: nil,
         models: nil,
         error: "OPENROUTER_API_KEY not set"
       }}
    end
  end

  defp extract_models(%{"data" => models}) when is_list(models) do
    Enum.map(models, &Map.get(&1, "id"))
  end

  defp extract_models(_), do: []
end
