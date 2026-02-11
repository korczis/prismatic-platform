defmodule PrismaticWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :prismatic_web

  # Cookie-based session configuration (fallback from Redis due to connection issues)
  # PLAT-3001: Redis sessions disabled - requires Upstash connection verification
  # Issue: Redis session store caused infinite loading loop when Redis is unavailable
  # Resolution: Cookie-based sessions work reliably; Redis can be re-enabled when
  # Upstash connectivity is verified and graceful fallback handling is implemented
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

  # Visitor Intelligence socket (anonymous tracking)
  socket "/socket/visitor", PrismaticWeb.VisitorSocket,
    websocket: [
      timeout: 60_000,
      transport_log: false,
      compress: true,
      connect_info: [:peer_data, :x_headers]
    ],
    longpoll: [
      window_ms: 10_000,
      pubsub_timeout_ms: 2_000
    ]

  # Optimized WebSocket configuration for enterprise scale
  # NOTE: check_origin disabled temporarily to diagnose production issues
  # Will use :conn-based check_origin once host config is verified
  socket "/live", Phoenix.LiveView.Socket,
    websocket: [
      connect_info: [session: @session_options],
      timeout: 45_000,
      transport_log: false,
      check_origin: false,
      compress: true
    ],
    longpoll: [
      connect_info: [session: @session_options],
      check_origin: false,
      window_ms: 10_000,
      pubsub_timeout_ms: 2_000
    ]

  # Log all 406 responses for debugging SSE/content negotiation issues
  plug PrismaticWeb.Plugs.Log406

  # High-performance static file serving with enterprise optimizations
  # gzip: true enables serving pre-compressed .gz files when available
  # Versioned requests (with ?vsn= param from phx-track-static) get long-lived cache
  # ETag-based requests get standard caching with revalidation
  plug Plug.Static,
    at: "/",
    from: :prismatic_web,
    gzip: true,
    only: ~w(assets fonts images favicon.ico robots.txt),
    cache_control_for_etags: "public, max-age=3600",
    cache_control_for_vsn_requests: "public, max-age=31536000, immutable"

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
