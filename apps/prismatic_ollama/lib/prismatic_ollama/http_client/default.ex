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

    case Req.post(url, json: body, receive_timeout: timeout) do
      {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, {:connection_error, reason}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  @impl true
  @spec get(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get(path, opts \\ []) do
    url = build_url(path)
    timeout = Keyword.get(opts, :timeout, default_timeout())

    case Req.get(url, receive_timeout: timeout) do
      {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, {:connection_error, reason}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  defp build_url(path) do
    base = Application.get_env(:prismatic_ollama, :base_url, "http://localhost:11434")
    "#{base}#{path}"
  end

  defp default_timeout do
    Application.get_env(:prismatic_ollama, :timeout_ms, 120_000)
  end
end
