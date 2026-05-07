defmodule PrismaticMcp.Client do
  @moduledoc """
  MCP Client - Contract-First Discovery & Integration.

  Implements a complete MCP (Model Context Protocol) client that can:
  1. **Discover** MCP endpoints across multiple well-known locations
  2. **Handshake** with discovered servers for authentication
  3. **Stream** real-time events (WebSocket/SSE) with polling fallback
  4. **Register** slash commands dynamically
  5. **Execute** tools with comprehensive validation
  6. **Observe** all operations via blackboard and file dumps

  ## Discovery Protocol

  The client attempts discovery in this order:
  1. `/.well-known/mcp` - Standard well-known location
  2. `/mcp/.well-known` - MCP namespace well-known
  3. `/mcp` - Direct MCP endpoint
  4. `/openapi.json` - OpenAPI spec introspection (search for `/mcp` paths)
  5. UI routes: `/system/mcp`, `/system/mycelium`

  ## Handshake Sequence

  1. **Heartbeat** - Verify endpoint is alive (`GET /mcp` or `OPTIONS /mcp`)
  2. **List Tools** - Fetch tool registry with schema validation (`GET /mcp/tools`)
  3. **Authentication** - API key or token-based auth
  4. **Stream Connection** - Establish SSE/WebSocket (`GET /mcp/events` or `/mcp/stream`)
  5. **Probe Tool Call** - Execute low-risk tool to verify integration

  ## Observability

  All operations are logged to:
  - **Blackboard**: `Blackboard.write_event(topic: "mycelium_events", ...)`
  - **File Dumps**: `~/.prismatic/logs/dumps/{date}/mcp.{envelope}.{ticket}.dump`
  - **PII Redaction**: Automatic redaction of sensitive fields

  ## Example Usage

      # Initialize client
      {:ok, client} = PrismaticMcp.Client.start_link(base_url: "http://localhost:4000")

      # Discover endpoints
      {:ok, endpoints} = PrismaticMcp.Client.discover(client)

      # Perform handshake
      {:ok, capabilities} = PrismaticMcp.Client.handshake(client)

      # Subscribe to events
      {:ok, stream_pid} = PrismaticMcp.Client.subscribe_events(client, self())

      # Execute tool
      {:ok, result} = PrismaticMcp.Client.execute_tool(client, "system.health", %{})

      # Register slash command
      {:ok, command_id} = PrismaticMcp.Client.register_command(client, %{
        name: "archer-supreme",
        description: "Deploy ARCHER for impossible missions",
        handler: &ArcherSupremeHandler.handle/1
      })
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard
  alias PrismaticMcp.Client.{Discovery, Handshake, EventStream, ToolExecutor, CommandRegistry}

  # Prismatic.Blackboard lives in the `prismatic` umbrella app, which depends
  # on `prismatic_mcp` — adding the reverse dep would cycle. The module is
  # loaded at runtime in the same BEAM; suppress the compile-time warning
  # the same way peer modules do (see prismatic/lib/prismatic/health.ex:36).
  @compile {:no_warn_undefined, Prismatic.Blackboard}

  @type client_state :: %{
          base_url: String.t(),
          endpoints: map() | nil,
          capabilities: map() | nil,
          auth_token: String.t() | nil,
          stream_pid: pid() | nil,
          commands: map(),
          status: :discovering | :connected | :streaming | :error,
          error: any() | nil
        }

  # Client API

  @doc """
  Starts the MCP Client GenServer.

  ## Options

  - `:base_url` - Base URL of the MCP server (required)
  - `:auth` - Authentication credentials (optional)
  - `:timeout` - Request timeout in milliseconds (default: 30_000)
  - `:retry_attempts` - Number of retry attempts (default: 3)
  - `:enable_observability` - Enable blackboard logging (default: true)

  ## Examples

      {:ok, client} = PrismaticMcp.Client.start_link(
        base_url: "http://localhost:4000",
        auth: {:api_key, "secret_key"},
        timeout: 60_000
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Discovers MCP endpoints across multiple well-known locations.

  Returns `{:ok, endpoints}` on success or `{:error, reason}` if discovery fails.

  ## Discovery Strategy

  1. Try `/.well-known/mcp`
  2. Try `/mcp/.well-known`
  3. Try `/mcp` with OPTIONS
  4. Parse `/openapi.json` for `/mcp` paths
  5. Check UI routes (`/system/mcp`, `/system/mycelium`)
  6. Create escalation if all attempts fail

  ## Examples

      {:ok, endpoints} = PrismaticMcp.Client.discover()

      # Returns:
      # %{
      #   describe: "/mcp/describe",
      #   state: "/mcp/state",
      #   tools: "/mcp/tools",
      #   exec: "/mcp/exec",
      #   events: "/mcp/events",
      #   handshake: "/mcp/handshake"
      # }
  """
  @spec discover(term()) :: term()
  def discover(client \\ __MODULE__) do
    GenServer.call(client, :discover, 5_000)
  end

  @doc """
  Performs handshake with the MCP server.

  Executes the complete handshake sequence:
  1. Heartbeat check
  2. Tool listing with schema validation
  3. Authentication (if configured)
  4. Capability negotiation

  Returns `{:ok, capabilities}` or `{:error, reason}`.

  ## Examples

      {:ok, capabilities} = PrismaticMcp.Client.handshake()

      # Returns:
      # %{
      #   server_version: "1.0.0",
      #   protocol_version: "2025-01",
      #   tools: [...],
      #   features: [:streaming, :jsonrpc, :tool_execution],
      #   auth_required: false
      # }
  """
  @spec handshake(term()) :: term()
  def handshake(client \\ __MODULE__) do
    GenServer.call(client, :handshake, :timer.seconds(30))
  end

  @doc """
  Subscribes to server events via SSE/WebSocket with polling fallback.

  Returns `{:ok, stream_pid}` or falls back to polling if streaming unavailable.

  ## Examples

      {:ok, stream_pid} = PrismaticMcp.Client.subscribe_events()

      # Receive events:
      receive do
        {:mcp_event, event_type, payload} ->
          Logger.info("Received MCP event: \#{event_type}")
      end
  """
  @spec subscribe_events(term()) :: term()
  def subscribe_events(client \\ __MODULE__, subscriber_pid \\ self()) do
    GenServer.call(client, {:subscribe_events, subscriber_pid}, 5_000)
  end

  @doc """
  Executes a tool on the MCP server with validation.

  Returns `{:ok, result}` or `{:error, reason}`.

  ## Examples

      {:ok, result} = PrismaticMcp.Client.execute_tool("system.health", %{})
      {:ok, result} = PrismaticMcp.Client.execute_tool("blackboard.write_event", %{
        event_type: "test_event",
        payload: %{message: "Hello from MCP client"}
      })
  """
  @spec execute_tool(atom(), String.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute_tool(client \\ __MODULE__, tool_name, args) do
    GenServer.call(client, {:execute_tool, tool_name, args}, :timer.seconds(60))
  end

  @doc """
  Registers a slash command dynamically.

  Returns `{:ok, command_id}` or `{:error, reason}`.

  ## Examples

      {:ok, command_id} = PrismaticMcp.Client.register_command(%{
        name: "archer-supreme",
        description: "Deploy ARCHER for impossible missions",
        parameters: [
          %{name: "mission", type: "string", required: true},
          %{name: "confidence", type: "string", default: "supreme"}
        ],
        handler: &ArcherSupremeHandler.handle/1
      })
  """
  @spec register_command(term()) :: term()
  def register_command(client \\ __MODULE__, command_spec) do
    GenServer.call(client, {:register_command, command_spec}, 5_000)
  end

  @doc """
  Lists all registered slash commands.

  Returns `{:ok, commands}`.

  ## Examples

      {:ok, commands} = PrismaticMcp.Client.list_commands()
  """
  @spec list_commands(term()) :: list()
  def list_commands(client \\ __MODULE__) do
    GenServer.call(client, :list_commands, 5_000)
  end

  @doc """
  Gets the current client status and state.

  Returns `{:ok, status_map}`.

  ## Examples

      {:ok, status} = PrismaticMcp.Client.status()

      # Returns:
      # %{
      #   status: :streaming,
      #   base_url: "http://localhost:4000",
      #   endpoints: %{...},
      #   capabilities: %{...},
      #   stream_active: true,
      #   commands_registered: 5
      # }
  """
  @spec status(term()) :: term()
  def status(client \\ __MODULE__) do
    GenServer.call(client, :status, 5_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    base_url = Keyword.fetch!(opts, :base_url)
    auth = Keyword.get(opts, :auth)
    timeout = Keyword.get(opts, :timeout, :timer.seconds(30))
    enable_observability = Keyword.get(opts, :enable_observability, true)

    state = %{
      base_url: base_url,
      auth: auth,
      timeout: timeout,
      enable_observability: enable_observability,
      endpoints: nil,
      capabilities: nil,
      auth_token: nil,
      stream_pid: nil,
      commands: %{},
      status: :initializing,
      error: nil
    }

    Logger.info("[MCP Client] Initialized with base_url: #{base_url}")

    if enable_observability do
      log_to_blackboard("client.initialized", %{
        base_url: base_url,
        auth_configured: not is_nil(auth)
      })
    end

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:discover, _from, state) do
    Logger.info("[MCP Client] Starting endpoint discovery")

    case Discovery.discover_endpoints(state.base_url, state.timeout) do
      {:ok, endpoints} ->
        Logger.info("[MCP Client] Discovery successful: #{inspect(Map.keys(endpoints))}")

        if state.enable_observability do
          log_to_blackboard("client.discovery.success", %{
            endpoints_found: Map.keys(endpoints)
          })
        end

        new_state = %{state | endpoints: endpoints, status: :discovered}
        {:reply, {:ok, endpoints}, new_state}

      {:error, reason} = error ->
        Logger.error("[MCP Client] Discovery failed: #{inspect(reason)}")

        if state.enable_observability do
          log_to_blackboard("client.discovery.failed", %{
            reason: inspect(reason)
          })

          create_escalation("MCP Discovery Failed", reason)
        end

        new_state = %{state | status: :error, error: reason}
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call(:handshake, _from, state) do
    if is_nil(state.endpoints) do
      {:reply, {:error, :endpoints_not_discovered}, state}
    else
      Logger.info("[MCP Client] Starting handshake sequence")

      case Handshake.perform_handshake(state.base_url, state.endpoints, state.auth, state.timeout) do
        {:ok, capabilities} ->
          Logger.info("[MCP Client] Handshake successful")

          if state.enable_observability do
            log_to_blackboard("client.handshake.success", %{
              capabilities: Map.keys(capabilities)
            })
          end

          auth_token = Map.get(capabilities, :auth_token)

          new_state = %{
            state
            | capabilities: capabilities,
              auth_token: auth_token,
              status: :connected
          }

          {:reply, {:ok, capabilities}, new_state}

        {:error, reason} = error ->
          Logger.error("[MCP Client] Handshake failed: #{inspect(reason)}")

          if state.enable_observability do
            log_to_blackboard("client.handshake.failed", %{
              reason: inspect(reason)
            })
          end

          new_state = %{state | status: :error, error: reason}
          {:reply, error, new_state}
      end
    end
  end

  @impl true
  def handle_call({:subscribe_events, subscriber_pid}, _from, state) do
    if is_nil(state.endpoints) do
      {:reply, {:error, :endpoints_not_discovered}, state}
    else
      Logger.info("[MCP Client] Subscribing to events")

      case EventStream.subscribe(
             state.base_url,
             state.endpoints,
             state.auth_token,
             subscriber_pid,
             state.timeout
           ) do
        {:ok, stream_pid} ->
          Logger.info("[MCP Client] Event subscription successful (PID: #{inspect(stream_pid)})")

          if state.enable_observability do
            log_to_blackboard("client.events.subscribed", %{
              stream_pid: inspect(stream_pid)
            })
          end

          new_state = %{state | stream_pid: stream_pid, status: :streaming}
          {:reply, {:ok, stream_pid}, new_state}

        {:error, :streaming_unavailable} ->
          Logger.warning("[MCP Client] Streaming unavailable, falling back to polling")

          case EventStream.start_polling(
                 state.base_url,
                 state.endpoints,
                 state.auth_token,
                 subscriber_pid,
                 interval: 5_000
               ) do
            {:ok, poll_pid} ->
              Logger.info("[MCP Client] Polling fallback active (PID: #{inspect(poll_pid)})")

              if state.enable_observability do
                log_to_blackboard("client.events.polling_fallback", %{
                  poll_pid: inspect(poll_pid),
                  interval_ms: 5_000
                })
              end

              new_state = %{state | stream_pid: poll_pid, status: :polling}
              {:reply, {:ok, poll_pid}, new_state}

            {:error, reason} = error ->
              Logger.error("[MCP Client] Polling fallback failed: #{inspect(reason)}")
              {:reply, error, state}
          end

        {:error, reason} = error ->
          Logger.error("[MCP Client] Event subscription failed: #{inspect(reason)}")
          {:reply, error, state}
      end
    end
  end

  @impl true
  def handle_call({:execute_tool, tool_name, args}, _from, state) do
    if is_nil(state.endpoints) do
      {:reply, {:error, :endpoints_not_discovered}, state}
    else
      Logger.info("[MCP Client] Executing tool: #{tool_name}")

      if state.enable_observability do
        log_to_blackboard("client.tool.executing", %{
          tool: tool_name,
          args: redact_pii(args)
        })
      end

      result =
        ToolExecutor.execute(
          state.base_url,
          state.endpoints,
          state.auth_token,
          tool_name,
          args,
          state.timeout
        )

      case result do
        {:ok, tool_result} ->
          Logger.info("[MCP Client] Tool execution successful: #{tool_name}")

          if state.enable_observability do
            log_to_blackboard("client.tool.success", %{
              tool: tool_name,
              result: redact_pii(tool_result)
            })

            dump_to_file("tool_execution", %{
              tool: tool_name,
              args: redact_pii(args),
              result: redact_pii(tool_result),
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            })
          end

          {:reply, {:ok, tool_result}, state}

        {:error, reason} = error ->
          Logger.error("[MCP Client] Tool execution failed: #{tool_name} - #{inspect(reason)}")

          if state.enable_observability do
            log_to_blackboard("client.tool.failed", %{
              tool: tool_name,
              reason: inspect(reason)
            })
          end

          {:reply, error, state}
      end
    end
  end

  @impl true
  def handle_call({:register_command, command_spec}, _from, state) do
    case CommandRegistry.register(state.base_url, state.endpoints, state.auth_token, command_spec) do
      {:ok, command_id} ->
        Logger.info("[MCP Client] Command registered: #{command_spec.name} (ID: #{command_id})")

        commands = Map.put(state.commands, command_id, command_spec)

        if state.enable_observability do
          log_to_blackboard("client.command.registered", %{
            command_id: command_id,
            command_name: command_spec.name
          })
        end

        {:reply, {:ok, command_id}, %{state | commands: commands}}

      {:error, reason} = error ->
        Logger.error("[MCP Client] Command registration failed: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:list_commands, _from, state) do
    {:reply, {:ok, state.commands}, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status_map = %{
      status: state.status,
      base_url: state.base_url,
      endpoints: state.endpoints,
      capabilities: state.capabilities,
      stream_active: not is_nil(state.stream_pid),
      commands_registered: map_size(state.commands),
      error: state.error
    }

    {:reply, {:ok, status_map}, state}
  end

  # Private Helpers

  defp log_to_blackboard(event_type, payload) do
    try do
      Blackboard.post_frame(%{
        type: "mycelium_event",
        topic: "mycelium_events",
        event_type: event_type,
        payload: payload,
        source: "mcp_client",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    rescue
      error ->
        Logger.warning("[MCP Client] Blackboard logging failed: #{inspect(error)}")
    end
  end

  defp create_escalation(title, reason) do
    try do
      Blackboard.post_frame(%{
        type: "mycelium_escalation",
        topic: "mycelium_escalations",
        event_type: "escalation.created",
        payload: %{
          title: title,
          reason: inspect(reason),
          severity: "high",
          source: "mcp_client"
        },
        source: "mcp_client",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    rescue
      error ->
        Logger.warning("[MCP Client] Escalation creation failed: #{inspect(error)}")
    end
  end

  defp dump_to_file(dump_type, content) do
    try do
      date_str = Date.utc_today() |> to_string()
      ticket = Base.encode16(:crypto.strong_rand_bytes(4))

      dumps_dir =
        Path.expand("~/.prismatic/logs/dumps/#{date_str}")
        |> Path.expand()

      File.mkdir_p!(dumps_dir)

      file_path = Path.join(dumps_dir, "mcp.#{dump_type}.#{ticket}.dump")

      content_json = Jason.encode!(content, pretty: true)
      File.write!(file_path, content_json)

      Logger.debug("[MCP Client] Dump written: #{file_path}")
      {:ok, file_path}
    rescue
      error ->
        Logger.warning("[MCP Client] File dump failed: #{inspect(error)}")
        {:error, error}
    end
  end

  # Safe PII field keys (whitelist for atom conversion)
  # Note: keeping as inline list to avoid unused module attribute warning
  defp redact_pii(data) when is_map(data) do
    pii_fields_strings = ~w(password token secret api_key auth_token access_token refresh_token)

    Enum.reduce(pii_fields_strings, data, fn field, acc ->
      # Check both string and atom keys
      cond do
        Map.has_key?(acc, field) ->
          Map.put(acc, field, "[REDACTED]")

        # Only check whitelisted atom keys
        field in pii_fields_strings and Map.has_key?(acc, String.to_existing_atom(field)) ->
          Map.put(acc, String.to_existing_atom(field), "[REDACTED]")

        true ->
          acc
      end
    end)
  end

  defp redact_pii(data), do: data
end
