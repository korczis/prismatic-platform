# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.Endpoint do
  @moduledoc false
  use Phoenix.Endpoint, otp_app: :prismatic_web

  # Cookie-based session configuration (fallback from Redis due to connection issues)
  # PLAT-3001: Redis sessions disabled - requires Upstash connection verification
  # Issue: Redis session store caused infinite loading loop when Redis is unavailable
  # Resolution: Cookie-based sessions work reliably; Redis can be re-enabled when
  # Upstash connectivity is verified and graceful fallback handling is implemented
  #
  # SECURITY (P0): signing_salt is read from PRISMATIC_SESSION_SIGNING_SALT at
  # compile time (System.get_env/2 with a dev-only fallback). In production
  # releases the env var MUST be set — runtime.exs validates this at boot.
  # Hardcoded salts in source control allow forged session cookies for any
  # attacker with repo read access.
  @session_signing_salt System.get_env("PRISMATIC_SESSION_SIGNING_SALT", "yRbdc1FR")

  @session_options [
    store: :cookie,
    key: "_prismatic_session",
    signing_salt: @session_signing_salt,
    same_site: "Lax",
    # 24 hours (in seconds for cookie store)
    max_age: 24 * 60 * 60,
    secure: Mix.env() == :prod,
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

  # ARCHER SUPREME: Maximum performance WebSocket configuration
  # Compression enabled for 50-80% reduction in WS frame sizes
  # Extended timeout for long-running LiveView sessions.
  #
  # Long-polling is disabled in :dev and :test so any WebSocket failure
  # surfaces immediately as a disconnect flash (`layouts.ex` phx-client-error)
  # instead of being silently masked by a transport downgrade. Production
  # keeps long-polling as a corporate-proxy/network safety net.
  @longpoll_config (case Mix.env() do
                      env when env in [:dev, :test] ->
                        false

                      _ ->
                        [
                          connect_info: [session: @session_options],
                          window_ms: 10_000,
                          pubsub_timeout_ms: 2_000
                        ]
                    end)

  socket "/live", Phoenix.LiveView.Socket,
    websocket: [
      connect_info: [session: @session_options],
      # 60s timeout (up from 45s) for better keepalive
      timeout: 60_000,
      transport_log: false,
      # check_origin inherited from endpoint config (prod.exs allows prismatic-prod.fly.dev, prismatic-reality.com)
      # WebSocket frame compression (permessage-deflate)
      compress: true,
      # Maximum WebSocket frame size (16MB for large LiveView payloads)
      max_frame_size: 16_777_216,
      # Fullsweep after 10 GC generations for WS processes
      fullsweep_after: 10
    ],
    longpoll: @longpoll_config

  # Log all 406 responses for debugging SSE/content negotiation issues
  plug PrismaticWeb.Plugs.Log406

  # ARCHER SUPREME: Maximum performance static file serving
  # gzip: true serves pre-compressed .gz files (30-70% smaller)
  # brotli: true serves pre-compressed .br files (15-25% smaller than gzip)
  # Versioned requests get 1-year immutable cache (fingerprinted assets)
  # ETag requests: dev = no-cache (must revalidate every request so esbuild
  # rebuilds land instantly in the browser), prod = 1h with revalidation.
  # gzip/brotli pre-compressed siblings are dev-disabled too — esbuild only
  # rewrites app.js, so a stale app.js.gz/app.css.gz will be served indefinitely.
  plug Plug.Static,
    at: "/",
    from: :prismatic_web,
    gzip: Mix.env() != :dev,
    brotli: Mix.env() != :dev,
    only: ~w(assets fonts images favicon.ico robots.txt),
    cache_control_for_etags:
      if(Mix.env() == :dev,
        do: "no-cache, no-store, must-revalidate",
        else: "public, max-age=3600, must-revalidate"
      ),
    cache_control_for_vsn_requests: "public, max-age=31536000, immutable"

  # DD case dashboards from root-level /cases (sibling of apps/, sites/, ...)
  # Each case is self-contained: <slug>/index.html + manifest.json + reports/* + templates/*
  # NOTE: no `only:`/`only_matching:` — every file under cases/ is publishable as-is
  # (single source of truth shared with sites/promo/static/cases/ via sync script).
  plug Plug.Static,
    at: "/cases",
    from: Path.expand("../../../../cases", __DIR__),
    gzip: false,
    cache_control_for_etags: "public, max-age=3600, must-revalidate"

  if Code.ensure_loaded?(Tidewave) do
    plug Tidewave
  end

  # HOTEL SQUAD: Optimized development reloading for <2s hot reload performance.
  #
  # Phoenix.CodeReloader, LiveReloader, and CheckRepoStatus are now wrapped
  # by `PrismaticWeb.Plugs.DevReloaders` so that the runtime env var
  # `DISABLE_DEV_RELOADERS=1` short-circuits them per-request. eprof
  # measurement (2026-05-08, tools/profile_plugs.exs) showed
  # `Phoenix.CodeReloader.reload!` was the dominant ~215 ms/request cost
  # in dev mode. `mix performance.check` sets DISABLE_DEV_RELOADERS=1 to
  # measure actual application render cost. Manual `iex -S mix phx.server`
  # leaves it unset, preserving full live-reload UX.
  #
  # Production unaffected: this whole block compiles to dead code in :prod
  # (`code_reloading?` is false).
  if code_reloading? do
    # Live reload socket with optimized settings
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket,
      websocket: [timeout: 45_000, compress: true],
      longpoll: false

    plug PrismaticWeb.Plugs.DevReloaders
  end

  plug Phoenix.LiveDashboard.RequestLogger,
    param_key: "request_logger",
    cookie_key: "request_logger"

  # Enterprise monitoring and observability
  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  # Promo site - serves Zola-built static site at /promo/
  # DISABLING: Replaced by Phoenix LiveView ContentLoader and ContentLive
  # plug PrismaticWeb.Plugs.PromoSite

  # ExDoc static documentation at /docs
  plug PrismaticWeb.Plugs.ExDocStatic

  # CSP nonce must be set BEFORE SecurityHeaders so the per-request nonce
  # is available to the CSP header builder and to layouts (`@csp_nonce`).
  plug PrismaticWeb.Plugs.CSPNonce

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
