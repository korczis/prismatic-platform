defmodule PrismaticOllama.HttpClient.Default do
  @moduledoc """
  Default Ollama HTTP client using Req.

  Communicates with the Ollama REST API at the configured base URL
  (default: http://localhost:11434).
  """

  @behaviour PrismaticOllama.HttpClient

  @impl true
  @spec post(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def post(path, body, opts \\ []) do
    url = build_url(path)
    timeout = Keyword.get(opts, :timeout, default_timeout())

    Req.post(url, json: body, receive_timeout: timeout, retry: false)
    |> handle_response()
  end

  @impl true
  @spec get(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get(path, opts \\ []) do
    url = build_url(path)
    timeout = Keyword.get(opts, :timeout, default_timeout())

    Req.get(url, receive_timeout: timeout, retry: false)
    |> handle_response()
  end

  @doc false
  @spec handle_response({:ok, Req.Response.t()} | {:error, term()}) ::
          {:ok, map()} | {:error, term()}
  def handle_response({:ok, %Req.Response{status: status, body: body}})
      when status in 200..299 do
    {:ok, body}
  end

  def handle_response({:ok, %Req.Response{status: status, body: body}}) do
    {:error, {:http_error, status, body}}
  end

  def handle_response({:error, %Req.TransportError{reason: reason}}) do
    {:error, {:connection_error, reason}}
  end

  def handle_response({:error, reason}) do
    {:error, {:request_failed, reason}}
  end

  defp build_url(path) do
    base = Application.get_env(:prismatic_ollama, :base_url, "http://localhost:11434")
    "#{base}#{path}"
  end

  defp default_timeout do
    Application.get_env(:prismatic_ollama, :timeout_ms, 120_000)
  end
end
