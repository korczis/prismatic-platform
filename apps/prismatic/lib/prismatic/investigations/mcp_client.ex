defmodule Prismatic.Investigations.MCPClient do
  @moduledoc """
  HTTP client for MCP (Model Context Protocol) server communication.

  Provides structured communication with MCP server at localhost:3000 for
  agent execution during epistemic investigation runs. Includes circuit
  breaker pattern for fault tolerance and graceful degradation.

  ## Features

  - HTTP POST to localhost:3000/execute for agent execution
  - Circuit breaker pattern (closed/open/half_open states)
  - Retry logic with exponential backoff
  - Request/response logging
  - Timeout handling (30s default)
  - Error classification (transient vs permanent)
  - Telemetry instrumentation

  ## Circuit Breaker States

  - `:closed` - Healthy, requests pass through
  - `:open` - Failing, requests rejected immediately
  - `:half_open` - Testing recovery, limited requests allowed

  ## Examples

      # Execute agent via MCP
      {:ok, response} = MCPClient.execute_agent(%{
        agent_id: "email-intelligence-specialist",
        prompt: "Investigate test@example.com",
        context: %{run_id: run_id, identifier: "test@example.com"},
        timeout: 30_000
      })

      # Check MCP server health
      :ok = MCPClient.health_check()

      # Get circuit breaker status
      %{status: :closed, failures: 0} = MCPClient.circuit_status()
  """

  require Logger

  @type agent_request :: %{
          agent_id: String.t(),
          prompt: String.t(),
          context: map(),
          timeout: pos_integer(),
          metadata: map()
        }

  @type agent_response :: %{
          success: boolean(),
          agent_id: String.t(),
          execution_id: String.t(),
          result: map(),
          duration_ms: pos_integer(),
          timestamp: String.t()
        }

  @type error_reason ::
          :circuit_open
          | :timeout
          | :connection_refused
          | :server_error
          | :invalid_response
          | {:http_error, integer()}

  @default_timeout 30_000
  @max_retries 3
  @circuit_breaker_name __MODULE__.CircuitBreaker

  ## Client API

  @doc """
  Execute agent via MCP server.

  Sends HTTP POST request to MCP server with agent execution parameters.
  Respects circuit breaker state and includes retry logic.

  ## Parameters
    - `request` - Agent execution request map with:
      - `:agent_id` (required) - Agent identifier
      - `:prompt` (required) - Agent prompt/task
      - `:context` (required) - Execution context
      - `:timeout` (optional) - Request timeout in ms (default: 30s)
      - `:metadata` (optional) - Additional metadata

  ## Returns
    - `{:ok, response}` - Successful execution response
    - `{:error, reason}` - Error with classification

  ## Examples

      iex> MCPClient.execute_agent(%{
      ...>   agent_id: "email-intelligence-specialist",
      ...>   prompt: "Investigate test@example.com",
      ...>   context: %{run_id: "uuid", identifier: "test@example.com"}
      ...> })
      {:ok, %{success: true, agent_id: "email-intelligence-specialist", ...}}
  """
  @spec execute_agent(agent_request()) :: {:ok, agent_response()} | {:error, error_reason()}
  def execute_agent(request) do
    # Validate required fields
    with :ok <- validate_request(request),
         :ok <- check_circuit_breaker() do
      # Execute with retry logic
      execute_with_retry(request, @max_retries)
    else
      {:error, :circuit_open} = error ->
        Logger.warning("Circuit breaker OPEN, rejecting MCP request for #{request.agent_id}")
        error

      {:error, reason} = error ->
        Logger.error("MCP request validation failed: #{classify_mcp_error(reason)}")
        error
    end
  end

  @doc """
  Check MCP server health.

  Sends GET request to /health endpoint to verify server availability.

  ## Returns
    - `:ok` - Server is healthy
    - `{:error, reason}` - Server is unhealthy or unreachable

  ## Examples

      iex> MCPClient.health_check()
      :ok
  """
  @spec health_check() :: :ok | {:error, error_reason()}
  def health_check do
    health_url = get_health_check_url()
    Logger.debug("MCP health check: #{health_url}")

    case HTTPoison.get(health_url, [], timeout: 5_000, recv_timeout: 5_000) do
      {:ok, %HTTPoison.Response{status_code: 200}} ->
        Logger.debug("MCP health check: OK")
        :ok

      {:ok, %HTTPoison.Response{status_code: code}} ->
        Logger.warning("MCP health check failed: HTTP #{code}")
        {:error, {:http_error, code}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        Logger.error("MCP health check failed: #{classify_mcp_error(reason)}")
        {:error, classify_error(reason)}
    end
  end

  @doc """
  Get circuit breaker status.

  Returns current state of circuit breaker for monitoring.

  ## Returns
    - Map with circuit breaker state

  ## Examples

      iex> MCPClient.circuit_status()
      %{status: :closed, failure_count: 0, last_failure: nil}
  """
  # GenServer timeout constants for circuit breaker operations
  @circuit_quick_timeout 5_000

  @spec circuit_status() :: map()
  def circuit_status do
    GenServer.call(@circuit_breaker_name, :get_status, @circuit_quick_timeout)
  end

  @doc """
  Reset circuit breaker to closed state.

  Manually resets circuit breaker, useful for testing or manual recovery.

  ## Returns
    - `:ok`

  ## Examples

      iex> MCPClient.reset_circuit_breaker()
      :ok
  """
  @spec reset_circuit_breaker() :: :ok
  def reset_circuit_breaker do
    GenServer.call(@circuit_breaker_name, :reset, @circuit_quick_timeout)
  end

  ## Private Functions

  @spec get_mcp_server_url() :: String.t()
  defp get_mcp_server_url do
    Application.get_env(:prismatic, :mcp_server_url) ||
      System.get_env("MCP_SERVER_URL") ||
      "http://localhost:3000/execute"
  end

  @spec get_health_check_url() :: String.t()
  defp get_health_check_url do
    Application.get_env(:prismatic, :mcp_health_check_url) ||
      System.get_env("MCP_HEALTH_CHECK_URL") ||
      "http://localhost:3000/health"
  end

  @spec validate_request(map()) :: :ok | {:error, term()}
  defp validate_request(request) do
    required_fields = [:agent_id, :prompt, :context]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(request, field) or is_nil(Map.get(request, field))
      end)

    case missing_fields do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  @spec check_circuit_breaker() :: :ok | {:error, :circuit_open}
  defp check_circuit_breaker do
    case GenServer.call(@circuit_breaker_name, :check, @circuit_quick_timeout) do
      :allow -> :ok
      :reject -> {:error, :circuit_open}
    end
  end

  @spec execute_with_retry(agent_request(), non_neg_integer()) ::
          {:ok, agent_response()} | {:error, error_reason()}
  defp execute_with_retry(request, retries_left) do
    timeout = Map.get(request, :timeout, @default_timeout)

    start_time = System.monotonic_time(:millisecond)

    # Build HTTP request
    headers = [{"Content-Type", "application/json"}]
    body = build_request_body(request)

    Logger.info(
      "MCP request: agent=#{request.agent_id}, timeout=#{timeout}ms, retries=#{retries_left}"
    )

    # Execute HTTP POST
    mcp_url = get_mcp_server_url()

    case HTTPoison.post(mcp_url, body, headers, timeout: timeout, recv_timeout: timeout) do
      {:ok, %HTTPoison.Response{status_code: 200, body: response_body}} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.info("MCP success: agent=#{request.agent_id}, duration=#{duration_ms}ms")

        # Parse response
        case parse_response(response_body) do
          {:ok, response} ->
            # Record success for circuit breaker
            GenServer.cast(@circuit_breaker_name, :success)

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :investigations, :mcp_client, :request, :success],
              %{duration_ms: duration_ms},
              %{agent_id: request.agent_id}
            )

            {:ok, response}

          {:error, reason} = error ->
            Logger.error("MCP response parsing failed: #{classify_mcp_error(reason)}")
            error
        end

      {:ok, %HTTPoison.Response{status_code: code, body: body}} ->
        Logger.error(
          "MCP HTTP error: code=#{code}, body_bytes=#{if is_binary(body), do: byte_size(body), else: 0}"
        )

        error = {:http_error, code}

        # Record failure for circuit breaker
        GenServer.cast(@circuit_breaker_name, {:failure, error})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :investigations, :mcp_client, :request, :error],
          %{},
          %{agent_id: request.agent_id, error: error}
        )

        {:error, error}

      {:error, %HTTPoison.Error{reason: reason}} ->
        classified_error = classify_error(reason)

        Logger.error("MCP request failed: #{classify_mcp_error(classified_error)}")

        # Record failure for circuit breaker
        GenServer.cast(@circuit_breaker_name, {:failure, classified_error})

        # Retry logic for transient errors
        if should_retry?(classified_error, retries_left) do
          backoff_ms = calculate_backoff(retries_left)

          Logger.info(
            "MCP retry: agent=#{request.agent_id}, retries_left=#{retries_left - 1}, backoff=#{backoff_ms}ms"
          )

          # Use receive with timeout instead of Process.sleep for interruptible backoff
          receive do
            :cancel_retry -> {:error, :retry_cancelled}
          after
            backoff_ms -> execute_with_retry(request, retries_left - 1)
          end
        else
          # Emit telemetry
          :telemetry.execute(
            [:prismatic, :investigations, :mcp_client, :request, :error],
            %{},
            %{agent_id: request.agent_id, error: classified_error}
          )

          {:error, classified_error}
        end
    end
  end

  @spec build_request_body(agent_request()) :: String.t()
  defp build_request_body(request) do
    payload = %{
      agent_id: request.agent_id,
      prompt: request.prompt,
      context: request.context,
      timeout: Map.get(request, :timeout, @default_timeout),
      metadata: Map.get(request, :metadata, %{})
    }

    Jason.encode!(payload)
  end

  @spec parse_response(String.t()) :: {:ok, agent_response()} | {:error, term()}
  defp parse_response(body) do
    case Jason.decode(body) do
      {:ok, response} when is_map(response) ->
        # Convert string keys to atoms for response
        parsed_response = %{
          success: Map.get(response, "success", false),
          agent_id: Map.get(response, "agent_id"),
          execution_id: Map.get(response, "execution_id"),
          result: Map.get(response, "result", %{}),
          duration_ms: Map.get(response, "duration_ms", 0),
          timestamp: Map.get(response, "timestamp")
        }

        {:ok, parsed_response}

      {:ok, _invalid} ->
        {:error, :invalid_response}

      {:error, reason} ->
        {:error, {:json_decode_error, reason}}
    end
  end

  @spec classify_error(term()) :: error_reason()
  defp classify_error(:timeout), do: :timeout
  defp classify_error(:econnrefused), do: :connection_refused
  defp classify_error(:nxdomain), do: :connection_refused
  defp classify_error(:closed), do: :connection_refused
  defp classify_error(reason), do: {:network_error, reason}

  @spec should_retry?(error_reason(), non_neg_integer()) :: boolean()
  defp should_retry?(_error, 0), do: false
  defp should_retry?(:timeout, _retries), do: true
  defp should_retry?(:connection_refused, _retries), do: true
  defp should_retry?({:network_error, _}, _retries), do: true
  defp should_retry?(_permanent_error, _retries), do: false

  @spec calculate_backoff(non_neg_integer()) :: pos_integer()
  defp calculate_backoff(retries_left) do
    # Exponential backoff: 1s, 2s, 4s
    :math.pow(2, @max_retries - retries_left) |> round() |> :timer.seconds()
  end

  @spec classify_mcp_error(term()) :: String.t()
  defp classify_mcp_error(:timeout), do: "timeout"
  defp classify_mcp_error(:connection_refused), do: "connection_refused"
  defp classify_mcp_error(:invalid_response), do: "invalid_response"
  defp classify_mcp_error(:server_error), do: "server_error"
  defp classify_mcp_error(:circuit_open), do: "circuit_open"
  defp classify_mcp_error({:http_error, code}), do: "http_error_#{code}"
  defp classify_mcp_error({:network_error, _}), do: "network_error"
  defp classify_mcp_error({:json_decode_error, _}), do: "json_decode_error"
  defp classify_mcp_error({:missing_required_fields, _}), do: "missing_required_fields"
  defp classify_mcp_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_mcp_error(_), do: "unknown_mcp_error"
end
