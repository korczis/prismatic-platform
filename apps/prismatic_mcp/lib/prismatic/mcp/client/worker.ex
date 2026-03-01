defmodule Prismatic.MCP.Client.Worker do
  @moduledoc """
  Poolboy Worker for MCP HTTP connections - Phase 2 (with Circuit Breaker).

  Each worker maintains a Req client for making HTTP requests to external MCP servers.
  Workers are pooled via :poolboy with connection reuse and timeout handling.

  ## Configuration

  - Base timeout: 30 seconds
  - Connection reuse: Enabled
  - Retry strategy: 3 attempts with exponential backoff
  - Circuit breaker: Fuse (5 failures in 60s = open circuit)

  ## Circuit Breaker Strategy

  - Window: 60 seconds
  - Threshold: 5 failures
  - Refresh: 30 seconds (how long circuit stays open)
  - State: :standard (count failures, blow fuse when threshold exceeded)
  """

  use GenServer
  require Logger

  @default_timeout 30_000
  @max_retries 3

  # Circuit breaker configuration
  # 60 seconds
  @circuit_breaker_window 60_000
  # Max failures before opening
  @circuit_breaker_threshold 5
  # 30 seconds recovery time
  @circuit_breaker_refresh 30_000

  # Client API

  @doc """
  Starts a worker process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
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
  @spec request(term(), term(), term(), term(), term()) :: term()
  def request(worker, method, url, body, opts \\ []) do
    GenServer.call(worker, {:request, method, url, body, opts}, @default_timeout)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_) do
    # Initialize Req client with default configuration
    client =
      Req.new(
        base_url: nil,
        pool_timeout: @default_timeout,
        receive_timeout: @default_timeout,
        retry: :transient,
        retry_log_level: :debug,
        max_retries: @max_retries,
        headers: [
          {"content-type", "application/json"},
          {"accept", "application/json"}
        ]
      )

    # Initialize circuit breaker for this worker
    # Each worker gets its own fuse to track instance-specific failures
    fuse_name = :"mcp_worker_#{:erlang.unique_integer([:positive])}"

    fuse_opts = {
      {:standard, @circuit_breaker_threshold, @circuit_breaker_window},
      {:reset, @circuit_breaker_refresh}
    }

    # Install circuit breaker (safe if already exists)
    case :fuse.install(fuse_name, fuse_opts) do
      :ok ->
        Logger.debug("Circuit breaker installed: #{fuse_name}")

      {:error, :already_installed} ->
        :ok
    end

    Logger.debug("MCP Worker started with PID: #{inspect(self())}, fuse: #{fuse_name}")

    {:ok, %{client: client, fuse: fuse_name}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:request, method, url, body, opts}, _from, state) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    start_time = System.monotonic_time()

    metadata = %{
      method: method,
      url: url,
      fuse: state.fuse,
      worker_pid: self()
    }

    :telemetry.execute([:mcp, :worker, :request, :start], %{}, metadata)

    # Check circuit breaker status
    result =
      case :fuse.ask(state.fuse, :sync) do
        :ok ->
          # Circuit is closed - make request
          try do
            case make_request(state.client, method, url, body, timeout) do
              {:ok, _} = success ->
                # Success - reset fuse if it was in retry mode
                :fuse.reset(state.fuse)
                :telemetry.execute([:mcp, :worker, :circuit_breaker, :success], %{}, metadata)
                success

              {:error, _, _} = error ->
                # Failure - record in circuit breaker
                :fuse.melt(state.fuse)
                :telemetry.execute([:mcp, :worker, :circuit_breaker, :failure], %{}, metadata)
                error
            end
          rescue
            error ->
              Logger.error("MCP request failed: #{inspect(error)}")
              :fuse.melt(state.fuse)
              :telemetry.execute([:mcp, :worker, :circuit_breaker, :failure], %{}, metadata)
              {:error, :request_failed, inspect(error)}
          end

        :blown ->
          # Circuit is open - fail fast
          Logger.warning("Circuit breaker open for #{state.fuse}, failing fast")
          :telemetry.execute([:mcp, :worker, :circuit_breaker, :open], %{}, metadata)
          {:error, :circuit_open, "Circuit breaker is open, instance unavailable"}
      end

    duration = System.monotonic_time() - start_time

    result_type =
      case result do
        {:ok, _} -> :success
        {:error, :circuit_open, _} -> :circuit_open
        _ -> :error
      end

    :telemetry.execute(
      [:mcp, :worker, :request, :stop],
      %{duration: duration},
      Map.merge(metadata, %{result: result_type})
    )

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
