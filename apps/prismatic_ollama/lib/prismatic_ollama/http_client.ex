defmodule PrismaticOllama.HttpClient do
  @moduledoc """
  Behaviour for Ollama HTTP client operations.

  Implementations must handle HTTP communication with an Ollama server.
  The default implementation uses Req. A mock implementation is provided
  for testing.
  """

  @type url :: String.t()
  @type body :: map()
  @type opts :: keyword()
  @type response :: {:ok, map()} | {:error, term()}

  @doc "Send a POST request to the Ollama API."
  @callback post(url(), body(), opts()) :: response()

  @doc "Send a GET request to the Ollama API."
  @callback get(url(), opts()) :: response()

  @doc "Returns the configured HTTP client module."
  @spec client() :: module()
  def client do
    Application.get_env(:prismatic_ollama, :http_client, PrismaticOllama.HttpClient.Default)
  end
end
