defmodule PrismaticOllama.EmbeddingsTest do
  use ExUnit.Case, async: true

  alias PrismaticOllama.Embeddings

  doctest PrismaticOllama.Embeddings

  # ── embed/2 ──────────────────────────────────────────────────────────

  describe "embed/2" do
    test "returns {:ok, embedding} as list of floats" do
      {:ok, embedding} = Embeddings.embed("hello world")
      assert is_list(embedding)
      assert Enum.all?(embedding, &is_float/1)
    end

    test "returns 10-element vector from mock" do
      {:ok, embedding} = Embeddings.embed("test text")
      assert length(embedding) == 10
    end

    test "returns expected float values from mock" do
      {:ok, embedding} = Embeddings.embed("test")
      assert embedding == [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
    end

    test "works with default model (no opts)" do
      {:ok, embedding} = Embeddings.embed("hello")
      assert is_list(embedding)
    end

    test "accepts :model option" do
      {:ok, embedding} = Embeddings.embed("hello", model: "nomic-embed-text")
      assert is_list(embedding)
    end

    test "handles long text" do
      long_text = String.duplicate("word ", 1000)
      {:ok, embedding} = Embeddings.embed(long_text)
      assert is_list(embedding)
    end

    test "handles empty string" do
      {:ok, embedding} = Embeddings.embed("")
      assert is_list(embedding)
    end

    test "handles unicode text" do
      {:ok, embedding} = Embeddings.embed("Ahoj, jak se mas?")
      assert is_list(embedding)
    end

    test "raises FunctionClauseError for non-binary input" do
      assert_raise FunctionClauseError, fn ->
        Embeddings.embed(42)
      end
    end

    test "handles single embedding format (embedding key instead of embeddings)" do
      Process.put(:mock_embed_mode, :single_embedding)

      {:ok, embedding} = Embeddings.embed("test single")
      assert is_list(embedding)
      assert length(embedding) == 5
      assert embedding == [0.1, 0.2, 0.3, 0.4, 0.5]
    after
      Process.delete(:mock_embed_mode)
    end

    test "returns {:error, {:unexpected_response, _}} for unexpected format" do
      Process.put(:mock_embed_mode, :unexpected)

      {:error, {:unexpected_response, unexpected}} = Embeddings.embed("test unexpected")
      assert is_map(unexpected)
      assert Map.has_key?(unexpected, "wrong_key")
    after
      Process.delete(:mock_embed_mode)
    end

    test "returns {:error, reason} when HTTP client returns error" do
      Process.put(:mock_embed_mode, :error)

      {:error, reason} = Embeddings.embed("test error")
      assert reason == "mock_error"
    after
      Process.delete(:mock_embed_mode)
    end
  end
end
