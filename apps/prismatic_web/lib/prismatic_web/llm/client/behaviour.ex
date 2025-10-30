defmodule PrismaticWeb.LLM.Client.Behaviour do
  @moduledoc """
  Behaviour definition for LLM runtime clients (Ollama, LlamaCPP, LMStudio).

  Defines the contract that all LLM adapters must implement to provide
  a consistent interface for model discovery, health checking, and inference.

  ## Callback Specifications

  All adapters must implement these callbacks to integrate with the LLM Gateway.
  """

  @typedoc "LLM model metadata"
  @type model :: %{
          id: String.t(),
          name: String.t(),
          size: non_neg_integer() | nil,
          modified_at: DateTime.t() | nil,
          details: map()
        }

  @typedoc "Health check status"
  @type health_status :: %{
          status: :healthy | :degraded | :unhealthy | :unknown,
          version: String.t() | nil,
          latency_ms: non_neg_integer() | nil,
          last_check: DateTime.t() | nil,
          error: String.t() | nil
        }

  @typedoc "Stream reference for tracking streaming requests"
  @type stream_ref :: reference()

  @typedoc "Inference request parameters"
  @type request :: %{
          model: String.t(),
          prompt: String.t(),
          temperature: float() | nil,
          max_tokens: non_neg_integer() | nil,
          stream: boolean(),
          options: map()
        }

  @typedoc "Inference response (non-streaming)"
  @type response :: %{
          content: String.t(),
          model: String.t(),
          tokens: non_neg_integer() | nil,
          metadata: map()
        }

  @doc """
  Initialize the adapter with configuration options.

  ## Parameters

    * `opts` - Keyword list of configuration options:
      * `:endpoint` - Base URL for the LLM runtime
      * `:timeout` - Request timeout in milliseconds (default: 60000)
      * `:api_key` - Optional API key for authentication

  ## Returns

    * `{:ok, state}` - Successfully initialized with adapter state
    * `{:error, reason}` - Initialization failed with reason

  ## Examples

      iex> init(endpoint: "http://localhost:11434")
      {:ok, %{endpoint: "http://localhost:11434", timeout: 60000}}
  """
  @callback init(opts :: keyword()) :: {:ok, state :: map()} | {:error, reason :: term()}

  @doc """
  List available models from the LLM runtime.

  ## Parameters

    * `state` - Adapter state from init/1

  ## Returns

    * `{:ok, models}` - List of available models with metadata
    * `{:error, reason}` - Failed to fetch models

  ## Examples

      iex> models(state)
      {:ok, [
        %{id: "llama2", name: "Llama 2 7B", size: 3826793677},
        %{id: "codellama", name: "Code Llama 13B", size: 7365960935}
      ]}
  """
  @callback models(state :: map()) :: {:ok, [model()]} | {:error, term()}

  @doc """
  Check health and availability of the LLM runtime.

  ## Parameters

    * `state` - Adapter state from init/1

  ## Returns

    * Health status map with connectivity and performance metrics

  ## Examples

      iex> health(state)
      %{
        status: :healthy,
        version: "0.1.14",
        latency_ms: 45,
        last_check: ~U[2025-01-29 10:30:00Z],
        error: nil
      }
  """
  @callback health(state :: map()) :: health_status()

  @doc """
  Stream inference response with real-time token generation.

  The callback function will be invoked for each chunk of streamed content.

  ## Parameters

    * `request` - Inference request parameters
    * `state` - Adapter state from init/1
    * `callback` - Function to call with each streamed chunk: `(chunk :: map()) -> :ok`

  ## Callback receives chunks like:

      %{
        type: :content | :done | :error,
        content: String.t(),
        tokens: non_neg_integer() | nil,
        metadata: map()
      }

  ## Returns

    * `{:ok, stream_ref}` - Stream started successfully with reference
    * `{:error, reason}` - Failed to start stream

  ## Examples

      iex> stream(request, state, fn chunk ->
      ...>   IO.puts(chunk.content)
      ...> end)
      {:ok, #Reference<0.1234567890.1234567890.123456>}
  """
  @callback stream(
              request :: request(),
              state :: map(),
              callback :: (chunk :: map() -> :ok)
            ) :: {:ok, stream_ref()} | {:error, term()}

  @doc """
  Complete inference request (non-streaming).

  Blocks until the full response is generated.

  ## Parameters

    * `request` - Inference request parameters
    * `state` - Adapter state from init/1

  ## Returns

    * `{:ok, response}` - Complete response with content
    * `{:error, reason}` - Request failed

  ## Examples

      iex> complete(%{model: "llama2", prompt: "Hello"}, state)
      {:ok, %{
        content: "Hello! How can I help you today?",
        model: "llama2",
        tokens: 9,
        metadata: %{duration_ms: 1234}
      }}
  """
  @callback complete(request :: request(), state :: map()) ::
              {:ok, response()} | {:error, term()}
end
