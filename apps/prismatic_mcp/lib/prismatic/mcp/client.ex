defmodule Prismatic.MCP.Client do
  require Logger
  require Prismatic.MCP.FuseStub
  require Prismatic.MCP.WebSockAdapterStub
  Prismatic.MCP.WebSockAdapterStub.stub_websock_adapter()

  @moduledoc """
  MCP (Model Context Protocol) Client implementation.

  Provides discovery, tool calling with retries, timeouts, and circuit breaker functionality.
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Transport

  @default_timeout 30_000
  @default_retries 3
  @default_backoff_base 100
  @default_backoff_max 5_000

  defmodule State do
    @moduledoc false
    defstruct [
      :transport,
      :server_info,
      :capabilities,
      :tools,
      :circuit_breaker,
      :config,
      :stats,
      connected: false,
      initialized: false
    ]
  end

  # Client API

  @doc """
  Starts the MCP client.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: opts[:name] || __MODULE__)
  end

  @doc """
  Discovers available tools and server capabilities.
  """
  def discover(client \\ __MODULE__, opts \\ []) do
    GenServer.call(client, :discover, opts[:timeout] || @default_timeout)
  end

  @doc """
  Calls a tool with the given parameters.

  Options:
    * `:timeout` - Request timeout in milliseconds (default: 30_000)
    * `:retries` - Number of retry attempts (default: 3)
    * `:async` - If true, returns immediately with a task reference
  """
  def call(tool, params, opts \\ []) do
    client = opts[:client] || __MODULE__

    case GenServer.call(
           client,
           {:call_tool, tool, params, opts},
           opts[:timeout] || @default_timeout
         ) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e -> {:error, {:client_error, e}}
  end

  @doc """
  Returns the current health status of the client connection.
  """
  def health(client \\ __MODULE__) do
    GenServer.call(client, :health)
  end

  @doc """
  Lists all available tools.
  """
  def list_tools(client \\ __MODULE__) do
    GenServer.call(client, :list_tools)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    # Initialize circuit breaker with Fuse
    breaker_name = opts[:breaker_name] || :mcp_client_breaker

    breaker_opts = [
      # Open circuit after 5 failures in 60 seconds
      fuse_strategy: {:standard, 5, 60_000},
      # Keep circuit open for 10 seconds before going to half-open
      fuse_refresh: 10_000
    ]

    :fuse.install(breaker_name, breaker_opts)

    state = %State{
      transport: init_transport(opts),
      circuit_breaker: breaker_name,
      config: opts,
      stats: %{
        calls_total: 0,
        calls_success: 0,
        calls_failed: 0,
        calls_timeout: 0,
        last_error: nil
      }
    }

    # Auto-initialize if configured
    if opts[:auto_initialize] do
      send(self(), :initialize)
    end

    {:ok, state}
  end

  @impl true
  def handle_call(:discover, _from, state) do
    case ensure_initialized(state) do
      {:ok, state} ->
        {:reply, {:ok, %{tools: state.tools, capabilities: state.capabilities}}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:call_tool, tool, params, opts}, from, state) do
    case ensure_initialized(state) do
      {:ok, state} ->
        # Check circuit breaker
        case :fuse.ask(state.circuit_breaker, :sync) do
          :ok ->
            # Circuit is closed, proceed with call
            handle_tool_call(tool, params, opts, from, state)

          :blown ->
            # Circuit is open
            {:reply, {:error, :circuit_breaker_open}, update_stats(state, :circuit_breaker)}
        end

      {:error, reason} ->
        {:reply, {:error, {:not_initialized, reason}}, state}
    end
  end

  @impl true
  def handle_call(:health, _from, state) do
    health_info = %{
      connected: state.connected,
      initialized: state.initialized,
      circuit_breaker: check_fuse_state(state.circuit_breaker),
      stats: state.stats,
      server_info: state.server_info
    }

    {:reply, {:ok, health_info}, state}
  end

  @impl true
  def handle_call(:list_tools, _from, state) do
    case ensure_initialized(state) do
      {:ok, state} ->
        {:reply, {:ok, state.tools}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:initialize, state) do
    case initialize_connection(state) do
      {:ok, state} ->
        Logger.info("MCP Client initialized successfully")
        {:noreply, state}

      {:error, reason} ->
        Logger.error("MCP Client initialization failed: #{inspect(reason)}")
        # Retry initialization after backoff
        Process.send_after(self(), :initialize, 5_000)
        {:noreply, state}
    end
  end

  # Private functions

  defp init_transport(opts) do
    transport_module = opts[:transport] || Prismatic.MCP.Transport.Stdio
    transport_opts = opts[:transport_opts] || []

    case transport_module.init(transport_opts) do
      {:ok, transport} ->
        transport

      {:error, reason} ->
        Logger.error("Failed to initialize transport: #{inspect(reason)}")
        nil
    end
  end

  defp ensure_initialized(%State{initialized: true} = state), do: {:ok, state}

  defp ensure_initialized(state) do
    case initialize_connection(state) do
      {:ok, state} -> {:ok, state}
      {:error, reason} -> {:error, reason}
    end
  end

  defp initialize_connection(state) do
    with {:ok, _} <-
           send_request(state, "initialize", %{
             protocolVersion: "1.0",
             clientInfo: %{
               name: "Prismatic MCP Client",
               version: "1.0.0"
             }
           }),
         {:ok, tools_response} <- send_request(state, "tools/list", %{}) do
      state = %{
        state
        | initialized: true,
          connected: true,
          tools: tools_response["tools"] || [],
          capabilities: tools_response["capabilities"] || %{},
          server_info: tools_response["serverInfo"] || %{}
      }

      {:ok, state}
    else
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp handle_tool_call(tool_name, params, opts, from, state) do
    # Spawn a task to handle the call with retries
    Task.Supervisor.start_child(Prismatic.TaskSupervisor, fn ->
      result =
        execute_with_retries(
          fn ->
            send_request(state, "tools/call", %{
              name: tool_name,
              arguments: params
            })
          end,
          opts
        )

      GenServer.reply(from, result)
    end)

    {:noreply, update_stats(state, :call)}
  end

  defp execute_with_retries(fun, opts) do
    retries = opts[:retries] || @default_retries
    backoff_base = opts[:backoff_base] || @default_backoff_base
    backoff_max = opts[:backoff_max] || @default_backoff_max

    do_execute_with_retries(fun, retries, backoff_base, backoff_max, 0, :mcp_client_breaker)
  end

  defp do_execute_with_retries(fun, 0, _backoff_base, _backoff_max, _attempt, breaker) do
    # Last attempt
    case fun.() do
      {:ok, result} ->
        if function_exported?(:fuse, :reset, 1), do: :fuse.reset(breaker)
        {:ok, result}

      {:error, _reason} = error ->
        if function_exported?(:fuse, :melt, 1), do: :fuse.melt(breaker)
        error

      other ->
        # Defensive: handle unexpected return from fun.()
        Logger.error("Unexpected return from tool call: #{inspect(other)}")
        {:error, :unexpected_tool_call_result}
    end
  end

  defp do_execute_with_retries(fun, retries_left, backoff_base, backoff_max, attempt, breaker) do
    case fun.() do
      {:ok, result} ->
        if function_exported?(:fuse, :reset, 1), do: :fuse.reset(breaker)
        {:ok, result}

      {:error, reason} ->
        # Calculate exponential backoff with jitter
        backoff = min(backoff_base * :math.pow(2, attempt), backoff_max)
        jittered_backoff = backoff * (0.5 + :rand.uniform())

        Logger.warning("MCP call failed (#{retries_left} retries left): #{inspect(reason)}")
        Process.sleep(round(jittered_backoff))

        do_execute_with_retries(
          fun,
          retries_left - 1,
          backoff_base,
          backoff_max,
          attempt + 1,
          breaker
        )

      other ->
        # Defensive: handle unexpected return from fun.()
        Logger.error("Unexpected return from tool call: #{inspect(other)}")
        {:error, :unexpected_tool_call_result}
    end
  end

  defp send_request(state, method, params) do
    request = %{
      jsonrpc: "2.0",
      id: generate_request_id(),
      method: method,
      params: params
    }

    case Transport.send_message(state.transport, Jason.encode!(request)) do
      {:ok, response} ->
        case Jason.decode(response) do
          {:ok, %{"result" => result}} ->
            {:ok, result}

          {:ok, %{"error" => error}} ->
            {:error, {:server_error, error}}

          {:error, _} ->
            {:error, :invalid_response}
        end

      {:error, reason} ->
        {:error, {:transport_error, reason}}
    end
  rescue
    e -> {:error, {:exception, e}}
  end

  defp generate_request_id do
    "req_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp update_stats(state, type) do
    stats =
      case type do
        :call -> Map.update!(state.stats, :calls_total, &(&1 + 1))
        :success -> Map.update!(state.stats, :calls_success, &(&1 + 1))
        :failed -> Map.update!(state.stats, :calls_failed, &(&1 + 1))
        :timeout -> Map.update!(state.stats, :calls_timeout, &(&1 + 1))
        :circuit_breaker -> state.stats
      end

    %{state | stats: stats}
  end

  defp check_fuse_state(breaker_name) do
    case :fuse.ask(breaker_name, :sync) do
      :ok -> :ok
      :blown -> :blown
      {:error, :not_found} -> :not_found
    end
  end
end
