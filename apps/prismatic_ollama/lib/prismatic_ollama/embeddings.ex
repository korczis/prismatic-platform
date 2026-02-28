defmodule PrismaticOllama.Embeddings do
  @moduledoc """
  Vector embedding operations using Ollama local models.

  Generates embeddings for semantic search, similarity comparison,
  and other vector-based operations using the configured embedding model.
  """

  alias PrismaticOllama.Telemetry

  @doc """
  Generate a vector embedding for the given text.

  ## Parameters

    * `text` - Input text to embed
    * `opts` - Options:
      * `:model` - Embedding model (default: configured embedding model)

  ## Returns

    * `{:ok, embedding}` - List of floats representing the embedding vector
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, embedding} = PrismaticOllama.Embeddings.embed("hello world")
      iex> is_list(embedding)
      true

      iex> {:ok, embedding} = PrismaticOllama.Embeddings.embed("test")
      iex> Enum.all?(embedding, &is_float/1)
      true

  """
  @spec embed(String.t(), keyword()) :: {:ok, [float()]} | {:error, term()}
  def embed(text, opts \\ []) when is_binary(text) do
    model = Keyword.get(opts, :model, embedding_model())

    body = %{model: model, input: text}
    metadata = %{model: model, text_length: byte_size(text)}

    Telemetry.span([:prismatic_ollama, :embed], metadata, fn ->
      case http_client().post("/api/embed", body) do
        {:ok, %{"embeddings" => [embedding | _]}} when is_list(embedding) ->
          {:ok, embedding}

        {:ok, %{"embedding" => embedding}} when is_list(embedding) ->
          {:ok, embedding}

        {:ok, unexpected} ->
          {:error, {:unexpected_response, unexpected}}

        {:error, reason} ->
          {:error, reason}
      end
    end)
  end

  @spec embedding_model() :: String.t()
  defp embedding_model do
    Application.get_env(:prismatic_ollama, :embedding_model, "bge-m3")
  end

  @spec http_client() :: module()
  defp http_client do
    PrismaticOllama.HttpClient.client()
  end
end
