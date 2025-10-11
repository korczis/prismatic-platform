defmodule Prismatic.MCP.Client.Worker do
  @moduledoc """
  Poolboy Worker for MCP HTTP connections - Phase 1 (Variant A).

  Each worker maintains a Req client for making HTTP requests to external MCP servers.
  Workers are pooled via :poolboy with connection reuse and timeout handling.

  ## Configuration

  - Base timeout: 30 seconds
  - Connection reuse: Enabled
  - Retry strategy: 3 attempts with exponential backoff
  """

  use GenServer
  require Logger

  @default_timeout 30_000
  @max_retries 3

  # Client API

  @doc """
  Starts a worker process.
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, nil)
  end

  @doc """
  Execute an HTTP request via pooled worker.

  ## Examples

      :poolboy.transaction(:mcp_connection_pool, fn worker ->
        Worker.request(worker, :post, "http://localhost:5000/mcp", %{
          jsonrpc: "2.0",
          method: "tools/list",
          id: 1
        })
      end)
  """
  def request(worker, method, url, body, opts \\ []) do
    GenServer.call(worker, {:request, method, url, body, opts}, @default_timeout)
  end

  # Server Callbacks

  @impl true
  def init(_) do
    # Initialize Req client with default configuration
    client =
      Req.new(
        base_url: nil,
        pool_timeout: @default_timeout,
        receive_timeout: @default_timeout,
        retry: :transient,
        max_retries: @max_retries,
        headers: [
          {"content-type", "application/json"},
          {"accept", "application/json"}
        ]
      )

    Logger.debug("MCP Worker started with PID: #{inspect(self())}")

    {:ok, %{client: client}}
  end

  @impl true
  def handle_call({:request, method, url, body, opts}, _from, state) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    result =
      try do
        make_request(state.client, method, url, body, timeout)
      rescue
        error ->
          Logger.error("MCP request failed: #{inspect(error)}")
          {:error, :request_failed, inspect(error)}
      end

    {:reply, result, state}
  end

  # Private Helpers

  defp make_request(client, :get, url, _body, timeout) do
    case Req.get(client, url: url, receive_timeout: timeout) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, :http_error, %{status: status, body: body}}

      {:error, reason} ->
        {:error, :connection_failed, reason}
    end
  end

  defp make_request(client, :post, url, body, timeout) do
    encoded_body = Jason.encode!(body)

    case Req.post(client, url: url, body: encoded_body, receive_timeout: timeout) do
      {:ok, %Req.Response{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %Req.Response{status: status, body: response_body}} ->
        {:error, :http_error, %{status: status, body: response_body}}

      {:error, reason} ->
        {:error, :connection_failed, reason}
    end
  end
end
