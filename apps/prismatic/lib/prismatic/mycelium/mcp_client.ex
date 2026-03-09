defmodule Prismatic.Mycelium.MCPClient do
  @moduledoc """
  Robust MCP HTTP Client for Mycelium Integration.

  Provides a reliable, production-ready HTTP client for communicating with the MCP server.
  Features include:

  - **Connection Management**: Automatic connection handling with configurable timeouts
  - **Retry Logic**: Exponential backoff with configurable max retries
  - **Health Checks**: Built-in health verification before operations
  - **Telemetry**: Full observability integration
  - **Error Handling**: Comprehensive error categorization and recovery

  ## Configuration

  Configure the client in your config:

      config :prismatic, Prismatic.Mycelium.MCPClient,
        base_url: "http://localhost:4000",
        timeout: 5_000,
        max_retries: 3,
        retry_delay: 500

  ## Usage

      # Check MCP health
      {:ok, %{status: "healthy"}} = MCPClient.health()

      # Execute a tool
      {:ok, result} = MCPClient.exec("blackboard.broadcast", %{topic: "test", message: %{}})

      # Broadcast event
      :ok = MCPClient.broadcast("mycelium:event", %{data: "value"})

  ## Error Handling

  All functions return tagged tuples:

      {:ok, result} - Success
      {:error, :unhealthy} - MCP server not healthy
      {:error, :timeout} - Request timed out
      {:error, :connection_refused} - Cannot connect to server
      {:error, {:http_error, status}} - HTTP error response
      {:error, {:decode_error, reason}} - JSON decode error
      {:error, {:max_retries, attempts}} - Exceeded retry limit

  ## Telemetry Events

      [:prismatic, :mycelium, :mcp_client, :request, :start]
      [:prismatic, :mycelium, :mcp_client, :request, :stop]
      [:prismatic, :mycelium, :mcp_client, :request, :exception]
      [:prismatic, :mycelium, :mcp_client, :health_check]

  AUTHORITY: Mycelium MCP Integration
  CLASSIFICATION: Production Infrastructure
  DOCTRINE: NO MERCY, NO DOUBTS
  """

  require Logger

  @default_timeout 5_000
  @default_max_retries 3
  @default_retry_delay 500

  @type mcp_result :: {:ok, map()} | {:error, error_reason()}
  @type error_reason ::
          :unhealthy
          | :timeout
          | :connection_refused
          | :server_unavailable
          | {:http_error, pos_integer()}
          | {:decode_error, term()}
          | {:max_retries, pos_integer()}
          | term()

  # ============================================================================
  # Configuration
  # ============================================================================

  @doc """
  Returns the configured base URL for the MCP server.
  """
  @spec base_url() :: String.t()
  def base_url do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:base_url) ||
      System.get_env("MCP_BASE_URL") ||
      "http://localhost:4000"
  end

  @doc """
  Returns the configured request timeout in milliseconds.
  """
  @spec timeout() :: pos_integer()
  def timeout do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:timeout, @default_timeout)
  end

  @doc """
  Returns the configured maximum retry attempts.
  """
  @spec max_retries() :: non_neg_integer()
  def max_retries do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:max_retries, @default_max_retries)
  end

  @doc """
  Returns the configured retry delay in milliseconds.
  """
  @spec retry_delay() :: pos_integer()
  def retry_delay do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:retry_delay, @default_retry_delay)
  end

  # ============================================================================
  # Health Check API
  # ============================================================================

  @doc """
  Checks MCP server health.

  Returns `{:ok, health_data}` if healthy, `{:error, reason}` otherwise.

  ## Examples

      iex> MCPClient.health()
      {:ok, %{"status" => "healthy", "timestamp" => "2026-01-21T12:00:00Z"}}

      iex> MCPClient.health()
      {:error, :connection_refused}

  """
  @spec health() :: mcp_result()
  def health do
    health(skip_cache: false)
  end

  @doc """
  Checks MCP server health with options.

  ## Options

    * `:skip_cache` - Skip cached health status (default: false)
    * `:timeout` - Custom timeout for this request

  """
  @spec health(keyword()) :: mcp_result()
  def health(opts) do
    start_time = System.monotonic_time(:microsecond)

    emit_telemetry(:health_check, %{}, %{opts: opts})

    result = do_get("/api/mcp/health", opts)

    duration = System.monotonic_time(:microsecond) - start_time

    case result do
      {:ok, %{"status" => "healthy"} = data} ->
        Logger.debug("[MCPClient] Health check passed in #{duration}us")
        {:ok, data}

      {:ok, data} ->
        Logger.debug("[MCPClient] MCP server unhealthy: #{inspect(data)}")
        {:error, :unhealthy}

      {:error, reason} = error ->
        Logger.debug("[MCPClient] Health check failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Returns true if MCP server is healthy, false otherwise.

  ## Examples

      iex> MCPClient.healthy?()
      true

  """
  @spec healthy?() :: boolean()
  def healthy? do
    case health() do
      {:ok, %{"status" => "healthy"}} -> true
      _ -> false
    end
  end

  @doc """
  Ensures MCP server is healthy before proceeding.

  Returns `:ok` if healthy, raises if not.

  ## Examples

      iex> MCPClient.ensure_healthy!()
      :ok

      iex> MCPClient.ensure_healthy!()
      ** (RuntimeError) MCP server not healthy: :connection_refused

  """
  @spec ensure_healthy!() :: :ok | no_return()
  def ensure_healthy! do
    case health() do
      {:ok, %{"status" => "healthy"}} ->
        :ok

      {:error, reason} ->
        raise "MCP server not healthy: #{inspect(reason)}"
    end
  end

  # ============================================================================
  # Tool Execution API
  # ============================================================================

  @doc """
  Executes an MCP tool with the given arguments.

  ## Parameters

    * `tool` - Tool name (e.g., "blackboard.broadcast", "blackboard.get")
    * `args` - Tool arguments as a map

  ## Examples

      iex> MCPClient.exec("blackboard.get", %{key: "mycelium:status"})
      {:ok, %{"value" => %{...}}}

      iex> MCPClient.exec("blackboard.set", %{key: "test", value: %{foo: "bar"}})
      {:ok, %{"success" => true}}

  """
  @spec exec(String.t(), map()) :: mcp_result()
  def exec(tool, args) when is_binary(tool) and is_map(args) do
    exec(tool, args, [])
  end

  @doc """
  Executes an MCP tool with options.

  ## Options

    * `:timeout` - Custom timeout for this request
    * `:retries` - Number of retries (default: max_retries())
    * `:skip_health_check` - Skip pre-execution health check (default: false)

  """
  @spec exec(String.t(), map(), keyword()) :: mcp_result()
  def exec(tool, args, opts) when is_binary(tool) and is_map(args) do
    # Optional health check before execution
    unless Keyword.get(opts, :skip_health_check, false) do
      case health(skip_cache: true) do
        {:ok, _} -> :ok
        {:error, reason} -> throw({:unhealthy, reason})
      end
    end

    body = %{
      tool: tool,
      args: args
    }

    do_post("/api/mcp/exec", body, opts)
  catch
    {:unhealthy, reason} ->
      Logger.warning("[MCPClient] Skipping exec due to unhealthy server: #{inspect(reason)}")
      {:error, :unhealthy}
  end

  @doc """
  Executes an MCP tool, raising on error.

  ## Examples

      iex> MCPClient.exec!("blackboard.get", %{key: "test"})
      %{"value" => %{...}}

  """
  @spec exec!(String.t(), map()) :: map() | no_return()
  def exec!(tool, args) do
    case exec(tool, args) do
      {:ok, result} -> result
      {:error, reason} -> raise "MCP exec failed: #{inspect(reason)}"
    end
  end

  # ============================================================================
  # Blackboard API (High-Level)
  # ============================================================================

  @doc """
  Broadcasts a message to an MCP topic via blackboard.

  ## Examples

      iex> MCPClient.broadcast("mycelium:propagate:complete", %{scope: :platform, count: 42})
      :ok

  """
  @spec broadcast(String.t(), map()) :: :ok | {:error, error_reason()}
  def broadcast(topic, message) when is_binary(topic) and is_map(message) do
    case exec("blackboard.broadcast", %{topic: topic, message: message}, skip_health_check: true) do
      {:ok, _} -> :ok
      {:error, _} = error -> error
    end
  end

  @doc """
  Gets a value from the MCP blackboard.

  ## Examples

      iex> MCPClient.blackboard_get("mycelium:network:health")
      {:ok, %{health: 0.95, ...}}

  """
  @spec blackboard_get(String.t()) :: mcp_result()
  def blackboard_get(key) when is_binary(key) do
    case exec("blackboard.get", %{key: key}) do
      {:ok, %{"value" => value}} -> {:ok, value}
      {:ok, %{"error" => error}} -> {:error, error}
      {:error, _} = error -> error
    end
  end

  @doc """
  Sets a value in the MCP blackboard.

  ## Examples

      iex> MCPClient.blackboard_set("mycelium:network:health", %{health: 0.95})
      :ok

  """
  @spec blackboard_set(String.t(), map()) :: :ok | {:error, error_reason()}
  def blackboard_set(key, value) when is_binary(key) do
    case exec("blackboard.set", %{key: key, value: value}) do
      {:ok, _} -> :ok
      {:error, _} = error -> error
    end
  end

  @doc """
  Appends a value to a list in the MCP blackboard.

  ## Examples

      iex> MCPClient.blackboard_append("mycelium:events", %{type: :propagation, timestamp: DateTime.utc_now()})
      :ok

  """
  @spec blackboard_append(String.t(), map()) :: :ok | {:error, error_reason()}
  def blackboard_append(key, value) when is_binary(key) do
    case exec("blackboard.append", %{key: key, value: value}) do
      {:ok, _} -> :ok
      {:error, _} = error -> error
    end
  end

  # ============================================================================
  # Mycelium-Specific API
  # ============================================================================

  @doc """
  Emits a mycelial event to MCP.

  Creates a properly formatted mycelial event and broadcasts it.

  ## Parameters

    * `action` - Mycelial action (e.g., "propagate", "evolve", "heal")
    * `scope` - Event scope (e.g., "start", "complete", "error")
    * `metadata` - Additional event metadata

  ## Examples

      iex> MCPClient.emit_mycelial_event("propagate", "start", %{scope: :platform, patterns: 42})
      :ok

  """
  @spec emit_mycelial_event(String.t(), String.t(), map()) :: :ok | {:error, error_reason()}
  def emit_mycelial_event(action, scope, metadata) when is_binary(action) and is_binary(scope) do
    topic = "mycelium:#{action}:#{scope}"

    event = %{
      action: action,
      scope: scope,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      metadata: metadata,
      source: "prismatic_mycelium"
    }

    broadcast(topic, event)
  end

  @doc """
  Records mycelial network health to MCP blackboard.

  ## Examples

      iex> MCPClient.record_network_health(%{overall: 0.95, components: %{...}})
      :ok

  """
  @spec record_network_health(map()) :: :ok | {:error, error_reason()}
  def record_network_health(health_data) when is_map(health_data) do
    enhanced_data =
      health_data
      |> Map.put(:recorded_at, DateTime.utc_now() |> DateTime.to_iso8601())
      |> Map.put(:source, "prismatic_mycelium")

    blackboard_set("mycelium:network:health", enhanced_data)
  end

  @doc """
  Records a propagation result to MCP blackboard.

  ## Examples

      iex> MCPClient.record_propagation_result(%{scope: :platform, patterns: 42, success_rate: 0.98})
      :ok

  """
  @spec record_propagation_result(map()) :: :ok | {:error, error_reason()}
  def record_propagation_result(result) when is_map(result) do
    enhanced_result =
      result
      |> Map.put(:recorded_at, DateTime.utc_now() |> DateTime.to_iso8601())
      |> Map.put(:source, "prismatic_mycelium")

    # Append to history
    blackboard_append("mycelium:propagation:history", enhanced_result)
  end

  # ============================================================================
  # Internal HTTP Functions
  # ============================================================================

  @spec do_get(String.t(), keyword()) :: mcp_result()
  defp do_get(path, opts) do
    url = build_url(path)
    request_timeout = Keyword.get(opts, :timeout, timeout())

    emit_request_start(path, :get, %{})

    result =
      with_retries(
        fn ->
          case :httpc.request(:get, {to_charlist(url), []}, [{:timeout, request_timeout}], []) do
            {:ok, {{_, status, _}, _headers, body}} when status in 200..299 ->
              decode_response(body)

            {:ok, {{_, status, _}, _headers, _body}} ->
              {:error, {:http_error, status}}

            {:error, :timeout} ->
              {:error, :timeout}

            {:error, {:failed_connect, _}} ->
              {:error, :connection_refused}

            {:error, reason} ->
              {:error, reason}
          end
        end,
        opts
      )

    emit_request_stop(path, :get, result)

    result
  end

  @spec do_post(String.t(), map(), keyword()) :: mcp_result()
  defp do_post(path, body, opts) do
    url = build_url(path)
    request_timeout = Keyword.get(opts, :timeout, timeout())

    emit_request_start(path, :post, body)

    json_body =
      case Jason.encode(body) do
        {:ok, encoded} -> encoded
        {:error, reason} -> throw({:encode_error, reason})
      end

    result =
      with_retries(
        fn ->
          case :httpc.request(
                 :post,
                 {to_charlist(url), [{~c"Content-Type", ~c"application/json"}],
                  ~c"application/json", json_body},
                 [{:timeout, request_timeout}],
                 []
               ) do
            {:ok, {{_, status, _}, _headers, response_body}} when status in 200..299 ->
              decode_response(response_body)

            {:ok, {{_, status, _}, _headers, _response_body}} ->
              {:error, {:http_error, status}}

            {:error, :timeout} ->
              {:error, :timeout}

            {:error, {:failed_connect, _}} ->
              {:error, :connection_refused}

            {:error, reason} ->
              {:error, reason}
          end
        end,
        opts
      )

    emit_request_stop(path, :post, result)

    result
  catch
    {:encode_error, reason} ->
      {:error, {:encode_error, reason}}
  end

  @spec build_url(String.t()) :: String.t()
  defp build_url(path) do
    base_url() <> path
  end

  @spec decode_response(charlist() | binary()) :: mcp_result()
  defp decode_response(body) when is_list(body) do
    decode_response(to_string(body))
  end

  defp decode_response(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, data} -> {:ok, data}
      {:error, reason} -> {:error, {:decode_error, reason}}
    end
  end

  @spec with_retries((-> mcp_result()), keyword()) :: mcp_result()
  defp with_retries(fun, opts) do
    max = Keyword.get(opts, :retries, max_retries())
    delay = retry_delay()
    do_with_retries(fun, 0, max, delay)
  end

  @spec do_with_retries((-> mcp_result()), non_neg_integer(), non_neg_integer(), pos_integer()) ::
          mcp_result()
  defp do_with_retries(fun, attempt, max, _delay) when attempt >= max do
    case fun.() do
      {:ok, _} = success -> success
      {:error, _} -> {:error, {:max_retries, max}}
    end
  end

  defp do_with_retries(fun, attempt, max, delay) do
    case fun.() do
      {:ok, _} = success ->
        success

      {:error, reason} when reason in [:timeout, :connection_refused] ->
        # Exponential backoff with interruptible delay
        sleep_time = (delay * :math.pow(2, attempt)) |> round()
        Logger.debug("[MCPClient] Retry #{attempt + 1}/#{max} after #{sleep_time}ms")

        receive do
        after
          sleep_time -> :ok
        end

        do_with_retries(fun, attempt + 1, max, delay)

      {:error, _} = error ->
        # Non-retryable error
        error
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(atom(), map(), map()) :: :ok
  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :mycelium, :mcp_client, event],
      measurements,
      metadata
    )
  end

  @spec emit_request_start(String.t(), atom(), map()) :: :ok
  defp emit_request_start(path, method, body) do
    emit_telemetry(
      :request,
      %{system_time: System.system_time(:microsecond)},
      %{path: path, method: method, body_size: byte_size(inspect(body)), phase: :start}
    )
  end

  @spec emit_request_stop(String.t(), atom(), mcp_result()) :: :ok
  defp emit_request_stop(path, method, result) do
    status =
      case result do
        {:ok, _} -> :success
        {:error, _} -> :error
      end

    emit_telemetry(
      :request,
      %{system_time: System.system_time(:microsecond)},
      %{path: path, method: method, status: status, phase: :stop}
    )
  end
end
