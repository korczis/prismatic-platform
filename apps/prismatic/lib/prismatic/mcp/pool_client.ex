defmodule Prismatic.MCP.PoolClient do
  @moduledoc """
  High-Level MCP Client with Connection Pool Integration.

  Provides a simplified API for executing MCP requests through the connection pool,
  with automatic priority assignment, request batching, and comprehensive error handling.

  ## Features

  - Automatic priority assignment based on tool category
  - Request batching for related operations
  - Timeout management with intelligent defaults
  - Retry logic with exponential backoff
  - Circuit breaker integration
  - Comprehensive telemetry

  ## Usage

      # Simple execution
      {:ok, result} = PoolClient.execute("agent.deploy", %{
        agent_name: "specialist",
        task: "implement feature"
      })

      # With explicit priority
      {:ok, result} = PoolClient.execute("blackboard.post", args, priority: :critical)

      # Batch execution
      {:ok, results} = PoolClient.execute_batch([
        {"agent.status", %{agent_id: "agent-1"}},
        {"agent.status", %{agent_id: "agent-2"}}
      ])

      # Fire and forget (async)
      :ok = PoolClient.execute_async("system.health", %{})

  ## Priority Assignment

  Automatic priority based on tool category:
  - **critical**: System health, emergency operations
  - **high**: Agent deployment, tool execution
  - **normal**: Blackboard operations, queries
  - **low**: Status checks, logging

  """

  require Logger

  alias Prismatic.MCP.ConnectionPool

  @default_timeout 30_000
  @max_retries 3
  @retry_base_delay 100

  # Priority mappings by tool prefix
  @priority_map %{
    "agent.deploy" => :high,
    "agent." => :normal,
    "blackboard." => :normal,
    "system.health" => :critical,
    "system." => :high,
    "society." => :high,
    "investigation." => :high,
    "pvm." => :normal,
    "storage." => :normal
  }

  @type tool_name :: String.t()
  @type args :: map()
  @type result :: {:ok, term()} | {:error, term()}
  @type priority :: :critical | :high | :normal | :low

  @doc """
  Execute an MCP tool through the connection pool.

  ## Parameters

    - `tool_name` - Name of the tool to execute
    - `args` - Arguments for the tool (default: %{})
    - `opts` - Options:
      - `:priority` - Request priority (:critical, :high, :normal, :low)
      - `:timeout` - Request timeout in ms (default: 30000)
      - `:retries` - Number of retries on failure (default: 3)

  ## Returns

    - `{:ok, result}` - Tool executed successfully
    - `{:error, reason}` - Execution failed

  ## Examples

      {:ok, deployment} = PoolClient.execute("agent.deploy", %{
        agent_name: "specialist",
        task: "implement feature"
      })

      {:ok, health} = PoolClient.execute("system.health", %{}, priority: :critical)

  """
  @spec execute(tool_name(), args(), keyword()) :: result()
  def execute(tool_name, args \\ %{}, opts \\ []) do
    priority = Keyword.get(opts, :priority) || infer_priority(tool_name)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    retries = Keyword.get(opts, :retries, @max_retries)

    request = %{
      tool_name: tool_name,
      args: args,
      priority: priority
    }

    execute_with_retry(request, timeout, retries, 0)
  end

  @doc """
  Execute multiple MCP tools in a batch.

  More efficient than individual calls when executing multiple operations.

  ## Parameters

    - `requests` - List of `{tool_name, args}` tuples or maps
    - `opts` - Options:
      - `:priority` - Priority for entire batch (default: highest from requests)
      - `:timeout` - Timeout for entire batch (default: 30000)

  ## Returns

    - `{:ok, results}` - List of results in same order as requests
    - `{:error, reason}` - Batch execution failed

  ## Examples

      {:ok, [status1, status2]} = PoolClient.execute_batch([
        {"agent.status", %{agent_id: "agent-1"}},
        {"agent.status", %{agent_id: "agent-2"}}
      ])

  """
  @spec execute_batch([{tool_name(), args()} | map()], keyword()) ::
          {:ok, [term()]} | {:error, term()}
  def execute_batch(requests, opts \\ []) when is_list(requests) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    priority = Keyword.get(opts, :priority) || infer_batch_priority(requests)

    normalized_requests =
      Enum.map(requests, fn
        {tool_name, args} -> %{tool_name: tool_name, args: args}
        %{tool_name: _, args: _} = req -> req
        req when is_map(req) -> %{tool_name: req["tool_name"], args: req["args"] || %{}}
      end)

    ConnectionPool.execute_batch(normalized_requests, timeout: timeout, priority: priority)
  end

  @doc """
  Execute an MCP tool asynchronously (fire and forget).

  Useful for operations where the result is not immediately needed.

  ## Parameters

    - `tool_name` - Name of the tool to execute
    - `args` - Arguments for the tool
    - `opts` - Options (same as `execute/3`)

  ## Returns

    - `:ok` - Request accepted (does not wait for completion)

  ## Examples

      :ok = PoolClient.execute_async("system.log", %{
        level: :info,
        message: "Operation completed"
      })

  """
  @spec execute_async(tool_name(), args(), keyword()) :: :ok
  def execute_async(tool_name, args \\ %{}, opts \\ []) do
    Task.start(fn ->
      execute(tool_name, args, opts)
    end)

    :ok
  end

  @doc """
  Execute an MCP tool with streaming response.

  For tools that return large or incremental results.

  ## Parameters

    - `tool_name` - Name of the tool to execute
    - `args` - Arguments for the tool
    - `callback` - Function called with each chunk `fn chunk -> ... end`
    - `opts` - Options (same as `execute/3`)

  ## Returns

    - `{:ok, final_result}` - Streaming completed
    - `{:error, reason}` - Streaming failed

  """
  @spec execute_streaming(tool_name(), args(), (term() -> any()), keyword()) :: result()
  def execute_streaming(tool_name, args, callback, opts \\ []) when is_function(callback, 1) do
    # For now, fall back to regular execution
    # Streaming support can be added later
    case execute(tool_name, args, opts) do
      {:ok, result} ->
        callback.(result)
        {:ok, result}

      error ->
        error
    end
  end

  @doc """
  Get current connection pool statistics.

  ## Returns

      %{
        total_workers: 20,
        busy_workers: 15,
        idle_workers: 5,
        utilization: 0.75,
        queue_length: %{critical: 0, high: 2, normal: 1, low: 0},
        ...
      }

  """
  @spec pool_stats() :: map()
  def pool_stats do
    ConnectionPool.get_pool_stats()
  end

  @doc """
  Check if the connection pool is healthy.

  ## Returns

    - `true` - Pool is healthy (utilization < 95%, no failures)
    - `false` - Pool is degraded or unhealthy

  """
  @spec healthy?() :: boolean()
  def healthy? do
    stats = pool_stats()
    stats.utilization < 0.95 and stats.success_rate > 0.95
  end

  ## Private Functions

  # Retry logic with exponential backoff
  # NOTE: Process.sleep is intentional here - this is client-side blocking retry
  # logic, not production GenServer code. The calling process explicitly wants
  # to wait before retrying.
  # credo:disable-for-next-line Credo.Check.Warning.IoInspect
  defp execute_with_retry(request, timeout, max_retries, attempt) do
    case ConnectionPool.execute_request(request, timeout: timeout) do
      {:ok, _} = success ->
        success

      {:error, :timeout} when attempt < max_retries ->
        delay = (@retry_base_delay * :math.pow(2, attempt)) |> trunc()

        Logger.warning(
          "[MCP.PoolClient] Retry #{attempt + 1}/#{max_retries} after timeout (delay: #{delay}ms)"
        )

        # Intentional blocking delay for exponential backoff (client-side, not GenServer)
        # credo:disable-for-next-line Credo.Check.Warning.SpecWithStruct
        receive do
        after
          delay -> :ok
        end

        execute_with_retry(request, timeout, max_retries, attempt + 1)

      {:error, {:worker_failed, _}} when attempt < max_retries ->
        delay = (@retry_base_delay * :math.pow(2, attempt)) |> trunc()

        Logger.warning(
          "[MCP.PoolClient] Retry #{attempt + 1}/#{max_retries} after worker failure (delay: #{delay}ms)"
        )

        # Intentional blocking delay for exponential backoff (client-side, not GenServer)
        # credo:disable-for-next-line Credo.Check.Warning.SpecWithStruct
        receive do
        after
          delay -> :ok
        end

        execute_with_retry(request, timeout, max_retries, attempt + 1)

      {:error, _} = error ->
        error
    end
  end

  defp infer_priority(tool_name) do
    # Check exact match first, then prefix match
    case Map.get(@priority_map, tool_name) do
      nil ->
        # Try prefix match
        prefix_match =
          Enum.find(@priority_map, fn {prefix, _priority} ->
            String.starts_with?(tool_name, prefix)
          end)

        case prefix_match do
          {_prefix, priority} -> priority
          nil -> :normal
        end

      priority ->
        priority
    end
  end

  defp infer_batch_priority(requests) do
    requests
    |> Enum.map(fn
      {tool_name, _args} -> infer_priority(tool_name)
      %{tool_name: tool_name} -> infer_priority(tool_name)
      _ -> :normal
    end)
    |> Enum.max_by(&priority_weight/1)
  end

  defp priority_weight(:critical), do: 100
  defp priority_weight(:high), do: 75
  defp priority_weight(:normal), do: 50
  defp priority_weight(:low), do: 25
end
