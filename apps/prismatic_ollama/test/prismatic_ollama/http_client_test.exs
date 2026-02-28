defmodule PrismaticOllama.HttpClientTest do
  use ExUnit.Case, async: true

  alias PrismaticOllama.HttpClient

  # ── client/0 ─────────────────────────────────────────────────────────

  describe "client/0" do
    test "returns the configured mock client module" do
      assert HttpClient.client() == PrismaticOllama.HttpClient.Mock
    end

    test "returns a module that implements the behaviour" do
      client = HttpClient.client()
      assert is_atom(client)
      Code.ensure_loaded!(client)
      assert function_exported?(client, :post, 3)
      assert function_exported?(client, :get, 2)
    end
  end

  # ── Mock client behaviour verification ──────────────────────────────

  describe "mock client behaviour" do
    test "post/3 returns {:ok, map} for valid paths" do
      client = HttpClient.client()
      {:ok, result} = client.post("/api/chat", %{model: "test"})
      assert is_map(result)
    end

    test "get/2 returns {:ok, map} for valid paths" do
      client = HttpClient.client()
      {:ok, result} = client.get("/api/tags")
      assert is_map(result)
    end

    test "post/3 returns {:error, _} for unknown paths" do
      client = HttpClient.client()
      {:error, _reason} = client.post("/api/nonexistent", %{})
    end

    test "get/2 returns {:error, _} for unknown paths" do
      client = HttpClient.client()
      {:error, _reason} = client.get("/api/nonexistent")
    end
  end
end
