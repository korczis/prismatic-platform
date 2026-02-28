defmodule PrismaticMcpCluster.Endpoint do
  @moduledoc """
  HTTP/WebSocket endpoint for MCP client connections.

  Provides both HTTP and WebSocket transports for MCP communication:
  - HTTP: Request/response style for single operations
  - WebSocket: Persistent connections for real-time bidirectional communication
  """

  use Phoenix.Endpoint, otp_app: :prismatic_mcp_cluster

  # WebSocket configuration for MCP
  socket "/mcp", PrismaticMcpCluster.MCPSocket,
    websocket: [
      check_origin: false,
      timeout: 60_000,
      transport_log: false,
      compress: true
    ]

  # HTTP API routes
  plug PrismaticMcpCluster.Router

  # Session configuration
  plug Plug.Session,
    store: :cookie,
    key: "_prismatic_mcp_cluster_session",
    signing_salt: "prismatic_mcp_cluster"

  # CORS headers for cross-origin requests
  plug Corsica,
    origins: "*",
    allow_headers: :all,
    allow_methods: :all

  @doc """
  Callback invoked for dynamically configuring the endpoint.
  """
  def init(_key, config) do
    if config[:load_from_system_env] do
      port = System.get_env("PRISMATIC_MCP_CLUSTER_HTTP_PORT") || "3000"
      config = put_in(config[:http][:port], String.to_integer(port))
      {:ok, config}
    else
      {:ok, config}
    end
  end
end


defmodule PrismaticMcpCluster.Router do
  @moduledoc """
  HTTP router for MCP API endpoints.
  """

  use Phoenix.Router

  pipeline :api do
    plug :accepts, ["json"]
    plug PrismaticMcpCluster.Plug.Auth
    plug PrismaticMcpCluster.Plug.RequestLogging
  end

  pipeline :health do
    plug :accepts, ["json", "text"]
  end

  scope "/", PrismaticMcpCluster do
    pipe_through :health

    get "/health", HealthController, :health
    get "/ready", HealthController, :ready
    get "/metrics", MetricsController, :metrics
  end

  scope "/api/v1", PrismaticMcpCluster do
    pipe_through :api

    # MCP HTTP endpoints
    post "/mcp", MCPController, :handle_request
    get "/mcp/tools", MCPController, :list_tools
    post "/mcp/tools/:name", MCPController, :call_tool
    get "/mcp/resources", MCPController, :list_resources
    get "/mcp/resources/*path", MCPController, :read_resource
    get "/mcp/prompts", MCPController, :list_prompts
    get "/mcp/prompts/:name", MCPController, :get_prompt

    # Cluster management endpoints
    get "/cluster/nodes", ClusterController, :list_nodes
    get "/cluster/topology", ClusterController, :topology
    get "/cluster/stats", ClusterController, :stats

    # Session management endpoints
    post "/sessions", SessionController, :create
    get "/sessions", SessionController, :list
    get "/sessions/:id", SessionController, :get
    delete "/sessions/:id", SessionController, :delete
  end

  # Catch-all for unknown routes
  match _ do
    send_resp(conn, 404, "Not Found")
  end
end


defmodule PrismaticMcpCluster.MCPSocket do
  @moduledoc """
  WebSocket handler for persistent MCP connections.
  """

  use Phoenix.Socket

  require Logger

  alias PrismaticMcpCluster.{Protocol, SessionManager}

  def connect(_params, socket, _connect_info) do
    # Generate session ID for this WebSocket connection
    session_id = generate_session_id()

    # Create MCP session
    case SessionManager.create_session(session_id, ["websocket"], %{
      transport: :websocket,
      connected_at: DateTime.utc_now()
    }) do
      {:ok, ^session_id, node} ->
        Logger.info("WebSocket MCP session #{session_id} created on node #{node}")

        socket = socket
                 |> assign(:session_id, session_id)
                 |> assign(:node, node)
                 |> assign(:authenticated, false)

        {:ok, socket}

      {:error, reason} ->
        Logger.error("Failed to create WebSocket session: #{inspect(reason)}")
        :error
    end
  end

  def id(socket), do: "mcp_session:#{socket.assigns.session_id}"

  def handle_in("mcp_request", %{"data" => request_data}, socket) do
    session_id = socket.assigns.session_id

    # Update session activity
    SessionManager.update_activity(session_id)

    # Handle MCP request
    response = Protocol.handle_message(request_data, session_id)

    # Send response back
    {:reply, {:ok, %{"data" => response}}, socket}
  end

  def handle_in("ping", %{"timestamp" => timestamp}, socket) do
    response = %{
      "timestamp" => timestamp,
      "server_time" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "session_id" => socket.assigns.session_id
    }

    {:reply, {:ok, response}, socket}
  end

  def handle_in(event, payload, socket) do
    Logger.warning("Unhandled WebSocket event: #{event} with payload: #{inspect(payload)}")
    {:noreply, socket}
  end

  def handle_info({:notification, type, data}, socket) do
    # Handle server-to-client notifications
    notification = %{
      "type" => type,
      "data" => data,
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
    }

    push(socket, "notification", notification)
    {:noreply, socket}
  end

  def terminate(reason, socket) do
    session_id = socket.assigns[:session_id]

    if session_id do
      Logger.info("WebSocket session #{session_id} terminated: #{inspect(reason)}")
      SessionManager.close_session(session_id)
    end

    :ok
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
  end
end


defmodule PrismaticMcpCluster.MCPController do
  @moduledoc """
  HTTP controller for MCP operations.
  """

  use Phoenix.Controller

  alias PrismaticMcpCluster.{Protocol, SessionManager, ToolRegistry}

  def handle_request(conn, %{"data" => request_data}) do
    # Get or create session for this HTTP request
    session_id = get_session_id(conn)

    # Handle MCP request
    response = Protocol.handle_message(request_data, session_id)

    json(conn, %{data: response})
  end

  def list_tools(conn, _params) do
    tools = ToolRegistry.list_tools()
    json(conn, %{tools: tools})
  end

  def call_tool(conn, %{"name" => tool_name} = params) do
    session_id = get_session_id(conn)
    arguments = params["arguments"] || %{}

    case ToolRegistry.execute_tool(tool_name, arguments, session_id) do
      {:ok, result} ->
        json(conn, %{success: true, result: result})

      {:error, reason} ->
        conn
        |> put_status(400)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  def list_resources(conn, _params) do
    resources = PrismaticMcpCluster.ResourceManager.list_resources()
    json(conn, %{resources: resources})
  end

  def read_resource(conn, %{"path" => path}) do
    session_id = get_session_id(conn)
    uri = "/" <> Enum.join(path, "/")

    case PrismaticMcpCluster.ResourceManager.read_resource(uri, session_id) do
      {:ok, content} ->
        json(conn, %{success: true, content: content})

      {:error, reason} ->
        conn
        |> put_status(404)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  def list_prompts(conn, _params) do
    prompts = PrismaticMcpCluster.PromptRegistry.list_prompts()
    json(conn, %{prompts: prompts})
  end

  def get_prompt(conn, %{"name" => name} = params) do
    arguments = params["arguments"] || %{}

    case PrismaticMcpCluster.PromptRegistry.get_prompt(name, arguments) do
      {:ok, prompt_data} ->
        json(conn, %{success: true, prompt: prompt_data})

      {:error, reason} ->
        conn
        |> put_status(404)
        |> json(%{success: false, error: inspect(reason)})
    end
  end

  defp get_session_id(conn) do
    # Try to get session ID from headers, cookies, or create new one
    case get_req_header(conn, "x-mcp-session-id") do
      [session_id] ->
        session_id

      _ ->
        # Create new HTTP session
        session_id = generate_session_id()

        case SessionManager.create_session(session_id, ["http"], %{
          transport: :http,
          user_agent: get_req_header(conn, "user-agent") |> List.first(),
          remote_ip: get_remote_ip(conn)
        }) do
          {:ok, ^session_id, _node} ->
            session_id

          {:error, _reason} ->
            # Fallback to temporary session
            "temp_" <> generate_session_id()
        end
    end
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
  end

  defp get_remote_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [ip] -> ip
      _ ->
        case conn.remote_ip do
          {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}"
          ip -> inspect(ip)
        end
    end
  end
end


defmodule PrismaticMcpCluster.HealthController do
  @moduledoc """
  Health check endpoints for monitoring and load balancers.
  """

  use Phoenix.Controller

  alias PrismaticMcpCluster.{Cluster, NodeRegistry}

  def health(conn, _params) do
    health_status = get_health_status()

    status_code = case health_status.status do
      :healthy -> 200
      :degraded -> 200
      :unhealthy -> 503
    end

    conn
    |> put_status(status_code)
    |> json(health_status)
  end

  def ready(conn, _params) do
    # Simple readiness check
    case Cluster.health() do
      %{status: status} when status in [:healthy, :degraded] ->
        json(conn, %{status: "ready"})

      _ ->
        conn
        |> put_status(503)
        |> json(%{status: "not ready"})
    end
  end

  def metrics(conn, _params) do
    metrics = get_metrics()
    json(conn, metrics)
  end

  defp get_health_status do
    cluster_health = Cluster.health()
    node_count = length(NodeRegistry.healthy_nodes())

    %{
      status: cluster_health.status,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      node: Node.self(),
      cluster: %{
        total_nodes: cluster_health.cluster_size,
        healthy_nodes: node_count,
        registry_health: cluster_health.registry_health,
        supervisor_health: cluster_health.supervisor_health
      },
      issues: cluster_health.issues
    }
  end

  defp get_metrics do
    %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      node: Node.self(),
      cluster: Cluster.stats(),
      sessions: %{
        total: length(SessionManager.list_sessions()),
        by_transport: get_session_metrics()
      },
      system: %{
        memory: :erlang.memory(),
        processes: :erlang.system_info(:process_count),
        ports: :erlang.system_info(:port_count),
        uptime: :erlang.statistics(:wall_clock) |> elem(0)
      }
    }
  end

  defp get_session_metrics do
    SessionManager.list_sessions()
    |> Enum.group_by(& &1.metadata["transport"])
    |> Enum.map(fn {transport, sessions} ->
      {transport || "unknown", length(sessions)}
    end)
    |> Map.new()
  end
end


defmodule PrismaticMcpCluster.Plug.Auth do
  @moduledoc """
  Authentication plug for MCP API endpoints.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    # Simple API key authentication (in production, use more robust auth)
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        validate_token(conn, token)

      _ ->
        # For now, allow all requests (development mode)
        # In production, implement proper authentication
        conn
    end
  end

  defp validate_token(conn, token) do
    # Implement proper token validation here
    # For now, accept any non-empty token
    if String.length(token) > 0 do
      conn
    else
      conn
      |> put_status(401)
      |> Phoenix.Controller.json(%{error: "Invalid token"})
      |> halt()
    end
  end
end


defmodule PrismaticMcpCluster.Plug.RequestLogging do
  @moduledoc """
  Request logging plug for MCP operations.
  """

  require Logger
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    start_time = :erlang.monotonic_time()

    Plug.Conn.register_before_send(conn, fn conn ->
      duration = :erlang.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      Logger.info([
        "MCP ",
        conn.method,
        " ",
        conn.request_path,
        " responded with ",
        Integer.to_string(conn.status),
        " in ",
        Integer.to_string(duration_ms),
        "ms"
      ])

      # Emit telemetry
      :telemetry.execute(
        [:prismatic_mcp_cluster, :http, :request, :stop],
        %{duration: duration_ms},
        %{
          method: conn.method,
          path: conn.request_path,
          status: conn.status
        }
      )

      conn
    end)
  end
end