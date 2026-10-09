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
  def post(path, body, opts \\ []) do
    # Opt-in capture so tests can assert the exact request (body and opts,
    # e.g. `:timeout`) a caller sent: `Process.put(:mock_capture_posts, true)`.
    if Process.get(:mock_capture_posts), do: send(self(), {:mock_post, path, body, opts})
    route_post(path, body)
  end

  @impl true
  @spec get(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get(path, _opts \\ []) do
    route_get(path)
  end

  # ── POST routes ──────────────────────────────────────────────────────
  #
  # Error injection patterns (used by tests to cover error branches):
  #   model: "__error__"       -> returns {:error, "mock_error"}
  #   model: "__unexpected__"  -> returns {:ok, <unexpected format>}
  #   name:  "__error__"       -> returns {:error, "mock_error"}
  #   name:  "__unexpected__"  -> returns {:ok, <unexpected format>}
  #
  # For embed, use process dictionary :mock_embed_mode:
  #   :single_embedding -> returns {"embedding" => [...]} format
  #   :unexpected       -> returns {:ok, %{"wrong" => true}}
  #   :error            -> returns {:error, "mock_error"}

  @spec route_post(String.t(), map()) :: {:ok, map()} | {:error, term()}
  defp route_post("/api/chat", %{model: "__error__"}) do
    {:error, "mock_error"}
  end

  defp route_post("/api/chat", %{model: "__unexpected__"}) do
    {:ok, %{"wrong_key" => "no message here"}}
  end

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

  defp route_post("/api/generate", %{model: "__error__"}) do
    {:error, "mock_error"}
  end

  defp route_post("/api/generate", %{model: "__unexpected__"}) do
    {:ok, %{"wrong_key" => "no response here"}}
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
    case Process.get(:mock_embed_mode) do
      :single_embedding ->
        {:ok, %{"embedding" => [0.1, 0.2, 0.3, 0.4, 0.5]}}

      :unexpected ->
        {:ok, %{"wrong_key" => "no embeddings here"}}

      :error ->
        {:error, "mock_error"}

      _ ->
        {:ok,
         %{
           "embeddings" => [
             [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
           ]
         }}
    end
  end

  defp route_post("/api/show", %{name: "__error__"}) do
    {:error, "mock_error"}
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

  defp route_post("/api/pull", %{name: "__error__"}) do
    {:error, "mock_error"}
  end

  defp route_post("/api/pull", %{name: "__unexpected__"}) do
    {:ok, %{"wrong_key" => "no status here"}}
  end

  defp route_post("/api/pull", %{name: name}) do
    {:ok, %{"status" => "success", "name" => name}}
  end

  defp route_post(path, _body) do
    {:error, {:http_error, 404, "Unknown path: #{path}"}}
  end

  # ── GET routes ───────────────────────────────────────────────────────
  #
  # Error injection for GET routes uses process dictionary :mock_get_mode:
  #   :error              -> all GETs return {:error, "mock_error"}
  #   :tags_error         -> /api/tags returns {:error, ...} (version works)
  #   :tags_unexpected    -> /api/tags returns {:ok, %{"no_models" => true}}
  #   :version_unexpected -> /api/version returns {:ok, %{"no_version" => true}}

  @spec route_get(String.t()) :: {:ok, map()} | {:error, term()}
  defp route_get("/api/tags") do
    case Process.get(:mock_get_mode) do
      :error ->
        {:error, "mock_error"}

      :tags_error ->
        {:error, "tags_mock_error"}

      :tags_unexpected ->
        {:ok, %{"no_models_key" => true}}

      _ ->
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
  end

  defp route_get("/api/version") do
    case Process.get(:mock_get_mode) do
      :error ->
        {:error, "mock_error"}

      :version_unexpected ->
        {:ok, %{"no_version_key" => true}}

      _ ->
        {:ok, %{"version" => "0.5.4"}}
    end
  end

  defp route_get(path) do
    {:error, {:http_error, 404, "Unknown path: #{path}"}}
  end
end
