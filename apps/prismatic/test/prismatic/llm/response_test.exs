defmodule Prismatic.LLM.ResponseTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Error
  alias Prismatic.LLM.Response

  describe "success/2" do
    test "creates a successful response with content" do
      resp = Response.success("Hello, world!")

      assert %Response{} = resp
      assert resp.status == :ok
      assert resp.content == "Hello, world!"
      assert is_integer(resp.created_at)
      assert resp.created_at != 0
    end

    test "accepts provider and model options" do
      resp = Response.success("result", provider: :ollama, model: "llama3:8b")

      assert resp.status == :ok
      assert resp.content == "result"
      assert resp.provider == :ollama
      assert resp.model == "llama3:8b"
    end

    test "accepts usage and latency options" do
      usage = %{input_tokens: 10, output_tokens: 20, total_tokens: 30}

      resp =
        Response.success("done",
          usage: usage,
          latency_ms: 150,
          request_id: "req-abc"
        )

      assert resp.usage == usage
      assert resp.latency_ms == 150
      assert resp.request_id == "req-abc"
    end

    test "defaults metadata to empty map" do
      resp = Response.success("test")

      assert resp.metadata == %{}
    end

    test "accepts custom metadata" do
      resp = Response.success("test", metadata: %{cached: true})

      assert resp.metadata == %{cached: true}
    end

    test "has nil error field" do
      resp = Response.success("test")

      assert resp.error == nil
    end
  end

  describe "embedding/2" do
    test "creates an embedding response with vector" do
      vector = [0.1, 0.2, 0.3, 0.4]

      resp = Response.embedding(vector)

      assert %Response{} = resp
      assert resp.status == :ok
      assert resp.embeddings == vector
      assert resp.content == nil
    end

    test "creates an embedding response with nested vectors" do
      vectors = [[0.1, 0.2], [0.3, 0.4]]

      resp = Response.embedding(vectors, provider: :openai, model: "text-embedding-3-small")

      assert resp.status == :ok
      assert resp.embeddings == vectors
      assert resp.provider == :openai
      assert resp.model == "text-embedding-3-small"
    end

    test "accepts latency and request_id" do
      resp = Response.embedding([0.5], latency_ms: 25, request_id: "emb-123")

      assert resp.latency_ms == 25
      assert resp.request_id == "emb-123"
    end
  end

  describe "error/2 with code and message" do
    test "creates an error response from code and message" do
      resp = Response.error(:timeout, "Request timed out after 30s")

      assert %Response{} = resp
      assert resp.status == :error
      assert resp.content == nil
      assert %Error{} = resp.error
      assert resp.error.code == :timeout
      assert resp.error.message == "Request timed out after 30s"
    end

    test "sets created_at timestamp" do
      resp = Response.error(:rate_limited, "Too many requests")

      assert is_integer(resp.created_at)
      assert resp.created_at != 0
    end
  end

  describe "error/1 with Error struct" do
    test "creates an error response from an Error struct" do
      err = Error.new(:authentication_failed, "Invalid API key", provider: :anthropic)

      resp = Response.error(err)

      assert %Response{} = resp
      assert resp.status == :error
      assert resp.error == err
      assert resp.provider == :anthropic
    end

    test "preserves the provider from the Error struct" do
      err = Error.new(:rate_limited, "Too fast", provider: :openai)

      resp = Response.error(err)

      assert resp.provider == :openai
    end
  end

  describe "ok?/1" do
    test "returns true for successful responses" do
      resp = Response.success("content")

      assert Response.ok?(resp) == true
    end

    test "returns false for error responses" do
      resp = Response.error(:timeout, "timed out")

      assert Response.ok?(resp) == false
    end

    test "returns false for non-Response values" do
      assert Response.ok?(nil) == false
      assert Response.ok?(%{status: :ok}) == false
    end

    test "returns true for embedding responses" do
      resp = Response.embedding([0.1, 0.2])

      assert Response.ok?(resp) == true
    end
  end
end
