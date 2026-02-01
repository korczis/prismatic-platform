defmodule PrismaticOllama.HttpClient.Mock do
  @moduledoc """
  Mock HTTP client for PrismaticOllama tests.

  Implements the `PrismaticOllama.HttpClient` behaviour with deterministic
  responses that match the Ollama API contract, enabling all tests and
  doctests to run without a live Ollama server.
  """

  @behaviour PrismaticOllama.HttpClient

  @impl true
  @spec post(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def post(path, body, _opts \\ []) do
    route_post(path, body)
  end

  @impl true
  @spec get(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get(path, _opts \\ []) do
    route_get(path)
  end

  # ── POST routes ──────────────────────────────────────────────────────

  @spec route_post(String.t(), map()) :: {:ok, map()} | {:error, term()}
  defp route_post("/api/chat", %{model: model} = _body) do
    {:ok,
     %{
       "message" => %{
         "content" => "Hello! I'm a local AI assistant.",
         "role" => "assistant"
       },
       "model" => model || "qwen2.5-coder:7b",
       "eval_count" => 42,
       "eval_duration" => 500_000_000,
       "context" => [1, 2, 3]
     }}
  end

  defp route_post("/api/generate", %{model: model} = _body) do
    {:ok,
     %{
       "response" => "Generated text response from local model.",
       "model" => model || "qwen2.5-coder:7b",
       "eval_count" => 35,
       "eval_duration" => 400_000_000,
       "context" => [1, 2, 3]
     }}
  end

  defp route_post("/api/embed", _body) do
    {:ok,
     %{
       "embeddings" => [
         [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
       ]
     }}
  end

  defp route_post("/api/show", %{name: name}) do
    {:ok,
     %{
       "modelfile" => "FROM #{name}",
       "parameters" => "temperature 0.7",
       "template" => "{{ .Prompt }}",
       "details" => %{"format" => "gguf", "family" => "llama"},
       "model_info" => %{"general.architecture" => "llama"}
     }}
  end

  defp route_post("/api/pull", %{name: name}) do
    {:ok, %{"status" => "success", "name" => name}}
  end

  defp route_post(path, _body) do
    {:error, {:http_error, 404, "Unknown path: #{path}"}}
  end

  # ── GET routes ───────────────────────────────────────────────────────

  @spec route_get(String.t()) :: {:ok, map()} | {:error, term()}
  defp route_get("/api/tags") do
    {:ok,
     %{
       "models" => [
         %{
           "name" => "qwen2.5-coder:7b",
           "size" => 4_700_000_000,
           "digest" => "abc123",
           "modified_at" => "2025-01-01T00:00:00Z",
           "details" => %{"format" => "gguf", "family" => "qwen2"}
         },
         %{
           "name" => "llama3:8b",
           "size" => 4_600_000_000,
           "digest" => "def456",
           "modified_at" => "2025-01-02T00:00:00Z",
           "details" => %{"format" => "gguf", "family" => "llama"}
         }
       ]
     }}
  end

  defp route_get("/api/version") do
    {:ok, %{"version" => "0.5.4"}}
  end

  defp route_get(path) do
    {:error, {:http_error, 404, "Unknown path: #{path}"}}
  end
end
