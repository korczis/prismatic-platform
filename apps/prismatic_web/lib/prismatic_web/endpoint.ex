defmodule PrismaticWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :prismatic_web

  # Cookie-based session configuration (fallback from Redis due to connection issues)
  # TODO(PLAT-3001): Re-enable Redis sessions when Upstash connection is fixed
  # Redis session store caused infinite loading loop when Redis is unavailable
  @session_options [
    store: :cookie,
    key: "_prismatic_session",
    signing_salt: "yRbdc1FR",
    same_site: "Lax",
    # 24 hours (in seconds for cookie store)
    max_age: 24 * 60 * 60,
    secure: System.get_env("MIX_ENV") != "dev",
    http_only: true
  ]

  # Real-time channels socket (Voice I/O, Chat, etc.)
  socket "/socket", PrismaticWeb.UserSocket,
    websocket: [
      timeout: 45_000,
      transport_log: false,
      compress: true
    ],
    longpoll: false

  # Explicit check_origin list for production (prismatic-prod.fly.dev)
  @check_origin_list [
    "https://prismatic-prod.fly.dev",
    "//prismatic-prod.fly.dev",
    "https://prismatic.fly.dev",
    "//prismatic.fly.dev"
  ]

  # Optimized WebSocket configuration for enterprise scale
  socket "/live", Phoenix.LiveView.Socket,
    websocket: [
      connect_info: [session: @session_options],
      timeout: 45_000,
      transport_log: false,
      check_origin: @check_origin_list,
      compress: true
    ],
    longpoll: [
      connect_info: [session: @session_options],
      check_origin: @check_origin_list,
      window_ms: 10_000,
      pubsub_timeout_ms: 2_000
    ]

  # Log all 406 responses for debugging SSE/content negotiation issues
  plug PrismaticWeb.Plugs.Log406

  # High-performance static file serving with enterprise optimizations
  plug Plug.Static,
    at: "/",
    from: :prismatic_web,
    gzip: false,
    only: ~w(assets fonts images favicon.ico robots.txt),
    cache_control_for_etags: "no-cache, no-store, must-revalidate",
    cache_control_for_vsn_requests: "no-cache, no-store, must-revalidate"

  if Code.ensure_loaded?(Tidewave) do
    plug Tidewave
  end

  # Code reloading can be explicitly enabled under the
  # :code_reloader configuration of your endpoint.
  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :prismatic_web
  end

  plug Phoenix.LiveDashboard.RequestLogger,
    param_key: "request_logger",
    cookie_key: "request_logger"

  # Enterprise monitoring and observability
  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  # Security headers
  plug PrismaticWeb.Plugs.SecurityHeaders

  # Performance monitoring middleware
  plug PrismaticWeb.Plugs.PerformanceMonitor
  plug PrismaticWeb.Plugs.HealthCheck

  # Optimized request parsing with enterprise limits
  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library(),
    # 50MB max request size
    length: 50_000_000,
    # 8MB read buffer
    read_length: 8_000_000,
    # 30 seconds timeout
    read_timeout: 30_000

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  # Rate limiting needs to be after session setup to access session data
  plug PrismaticWeb.Plugs.RateLimiter
  plug PrismaticWeb.Router
end
