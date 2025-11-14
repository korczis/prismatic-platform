defmodule PrismaticStorageMeilisearch.Test.MeilisearchBypass do
  @moduledoc """
  Helper functions for testing Meilisearch adapter with Bypass.

  Provides common HTTP mocking patterns and utilities for test setup.
  """

  import ExUnit.Assertions

  @doc """
  Setup Bypass server and create test adapter.

  ## Examples

      {bypass, adapter} = MeilisearchBypass.setup_bypass()
  """
  @spec setup_bypass() ::
          {Bypass.t(), PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter.t()}
  def setup_bypass do
    bypass = Bypass.open()
    adapter = create_adapter(bypass.port)
    {bypass, adapter}
  end

  @doc """
  Create adapter pointing to Bypass server.

  ## Examples

      adapter = MeilisearchBypass.create_adapter(1234)
      adapter = MeilisearchBypass.create_adapter(1234, api_key: "custom_key")
  """
  @spec create_adapter(non_neg_integer(), keyword()) ::
          PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter.t()
  def create_adapter(port, opts \\ []) do
    default_opts = [
      url: "http://localhost:#{port}",
      index: Keyword.get(opts, :index, "test_index"),
      api_key: Keyword.get(opts, :api_key, "test_key")
    ]

    PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter.new(
      Keyword.merge(default_opts, Keyword.drop(opts, [:index, :api_key]))
    )
  end

  @doc """
  Expect successful document POST (put operation).

  ## Examples

      MeilisearchBypass.expect_put_success(bypass, %{"id" => "doc1"})
  """
  @spec expect_put_success(Bypass.t(), map()) :: :ok
  def expect_put_success(bypass, doc \\ %{}) do
    Bypass.expect_once(bypass, "POST", fn conn ->
      assert conn.request_path =~ ~r|/indexes/[^/]+/documents$|
      Plug.Conn.resp(conn, 200, Jason.encode!(doc))
    end)
  end

  @doc """
  Expect successful document GET.

  ## Examples

      MeilisearchBypass.expect_get_success(bypass, "doc1", %{"id" => "doc1", "title" => "Test"})
  """
  @spec expect_get_success(Bypass.t(), String.t(), map()) :: :ok
  def expect_get_success(bypass, key, doc) do
    Bypass.expect_once(bypass, "GET", fn conn ->
      assert conn.request_path =~ ~r|/indexes/[^/]+/documents/#{Regex.escape(key)}$|
      Plug.Conn.resp(conn, 200, Jason.encode!(doc))
    end)
  end

  @doc """
  Expect document not found (404).

  ## Examples

      MeilisearchBypass.expect_not_found(bypass, "nonexistent")
  """
  @spec expect_not_found(Bypass.t(), String.t()) :: :ok
  def expect_not_found(bypass, key) do
    Bypass.expect_once(bypass, "GET", fn conn ->
      assert conn.request_path =~ ~r|/indexes/[^/]+/documents/#{Regex.escape(key)}$|
      Plug.Conn.resp(conn, 404, Jason.encode!(%{"message" => "Document not found"}))
    end)
  end

  @doc """
  Expect successful document DELETE.

  ## Examples

      MeilisearchBypass.expect_delete_success(bypass, "doc1")
  """
  @spec expect_delete_success(Bypass.t(), String.t()) :: :ok
  def expect_delete_success(bypass, key) do
    Bypass.expect_once(bypass, "DELETE", fn conn ->
      assert conn.request_path =~ ~r|/indexes/[^/]+/documents/#{Regex.escape(key)}$|
      Plug.Conn.resp(conn, 204, "")
    end)
  end

  @doc """
  Expect successful search operation.

  ## Examples

      MeilisearchBypass.expect_search_success(bypass, [%{"id" => "doc1"}])
  """
  @spec expect_search_success(Bypass.t(), list(map())) :: :ok
  def expect_search_success(bypass, hits \\ []) do
    Bypass.expect_once(bypass, "GET", fn conn ->
      assert conn.request_path =~ ~r|/indexes/[^/]+/search$|

      response = %{
        "hits" => hits,
        "estimatedTotalHits" => length(hits),
        "processingTimeMs" => 1,
        "query" => "",
        "limit" => 20,
        "offset" => 0
      }

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(response))
    end)
  end

  @doc """
  Expect server error (500).

  ## Examples

      MeilisearchBypass.expect_server_error(bypass)
  """
  @spec expect_server_error(Bypass.t(), map()) :: :ok
  def expect_server_error(bypass, error_body \\ %{"message" => "Internal server error"}) do
    Bypass.expect_once(bypass, fn conn ->
      Plug.Conn.resp(conn, 500, Jason.encode!(error_body))
    end)
  end

  @doc """
  Assert request contains Authorization header.

  ## Examples

      conn
      |> MeilisearchBypass.assert_auth_header("test_key")
  """
  @spec assert_auth_header(Plug.Conn.t(), String.t()) :: Plug.Conn.t()
  def assert_auth_header(conn, expected_key) do
    auth_header = Enum.find(conn.req_headers, fn {k, _v} -> k == "authorization" end)
    assert auth_header == {"authorization", "Bearer #{expected_key}"}
    conn
  end

  @doc """
  Assert request does NOT contain Authorization header.

  ## Examples

      conn
      |> MeilisearchBypass.assert_no_auth_header()
  """
  @spec assert_no_auth_header(Plug.Conn.t()) :: Plug.Conn.t()
  def assert_no_auth_header(conn) do
    auth_header = Enum.find(conn.req_headers, fn {k, _v} -> k == "authorization" end)
    assert auth_header == nil
    conn
  end

  @doc """
  Parse JSON body from request.

  ## Examples

      {:ok, body} = MeilisearchBypass.parse_json_body(conn)
  """
  @spec parse_json_body(Plug.Conn.t()) :: {:ok, term()} | {:error, term()}
  def parse_json_body(conn) do
    case Plug.Conn.read_body(conn) do
      {:ok, body, _conn} ->
        case Jason.decode(body) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, error} -> {:error, {:json_decode_error, error}}
        end

      {:error, error} ->
        {:error, {:read_body_error, error}}
    end
  end
end
