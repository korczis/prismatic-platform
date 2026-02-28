defmodule PrismaticClaude.API.RequestOrchestrator.Behaviour do
  @moduledoc """
  🎭 RequestOrchestrator Behaviour

  Defines the contract for request orchestration implementations.
  This allows for different orchestration strategies while maintaining
  consistent API interfaces.
  """

  @doc """
  Handles chat completion requests with streaming support.

  ## Parameters
  - `tenant`: Tenant information (id, settings, etc.)
  - `model_id`: Identifier for the model/agent to use
  - `messages`: List of chat messages in OpenAI format
  - `opts`: Additional options (temperature, max_tokens, etc.)

  ## Returns
  - `{:ok, stream, meta}` for successful requests
  - `{:error, reason}` for failures

  The stream should emit OpenAI-compatible response frames.
  Meta should include usage statistics and MCP switch information.
  """
  @callback chat_completion(
              tenant :: map(),
              model_id :: String.t(),
              messages :: [map()],
              opts :: map()
            ) ::
              {:ok, Enumerable.t(), map()} | {:error, term()}

  @doc """
  Handles embedding generation requests.

  ## Parameters
  - `tenant`: Tenant information
  - `model_id`: Identifier for the embedding model
  - `inputs`: List of texts to embed
  - `opts`: Additional options

  ## Returns
  - `{:ok, vectors, meta}` for successful requests
  - `{:error, reason}` for failures

  Vectors should be a list of float lists representing the embeddings.
  """
  @callback embeddings(
              tenant :: map(),
              model_id :: String.t(),
              inputs :: [String.t()],
              opts :: map()
            ) ::
              {:ok, [[float()]], map()} | {:error, term()}

  @doc """
  Lists available models for a tenant.

  ## Parameters
  - `tenant`: Tenant information
  - `opts`: Additional options

  ## Returns
  - `{:ok, models}` where models is a list of model information
  - `{:error, reason}` for failures
  """
  @callback list_models(tenant :: map(), opts :: map()) ::
              {:ok, [map()]} | {:error, term()}
end
