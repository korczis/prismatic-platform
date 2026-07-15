defmodule PrismaticWeb.Endpoint do
  @moduledoc """
  Phoenix HTTP/WebSocket entry point for the Prismatic web application.

  This endpoint defines the full request lifecycle for the platform's web
  interface — socket transports, the plug pipeline, session configuration,
  static asset delivery, and development-only conveniences. The module is
  intentionally configuration-dense: it is the single source of truth for
  how external traffic enters the umbrella's web layer.

  ## Socket Transports

  Four socket mounts are exposed, each tuned for a distinct workload:

    * `/socket` — `PrismaticWeb.UserSocket`. Real-time channels for voice
      I/O, chat, and other authenticated user-driven features.
      45 s WebSocket timeout, compression enabled, long-polling disabled.

    * `/socket/visitor` — `PrismaticWeb.VisitorSocket`. Anonymous visitor
      intelligence (analytics / behavioural tracking). 60 s WebSocket
      timeout, `:peer_data` and `:x_headers` exposed via `connect_info`,
      long-polling fallback enabled for restricted networks.

    * `/live` — `Phoenix.LiveView.Socket`. Primary LiveView transport.
      60 s WebSocket timeout (raised from the default 45 s for better
      keepalive on long-lived sessions), compression enabled, 16 MiB
      max frame size for large payloads, `fullsweep_after: 10` to keep
      WebSocket process heaps trim. Long-polling is **disabled in
      `:dev` and `:test`** so any WebSocket failure surfaces immediately
      as a `phx-client-error` disconnect flash rather than being silently
      masked by a transport downgrade; production keeps long-polling as a
      corporate-proxy / restricted-network safety net.

    * `/phoenix/live_reload/socket` — `Phoenix.LiveReloader.Socket`.
      Mounted **only when `code_reloading?` is true** (i.e. `:dev`).
      Compiles to dead code in production.

  ## Plug Pipeline Order & Rationale

  The pipeline is ordered to satisfy specific correctness, security, and
  observability invariants. Reorder only with care:

    1. `PrismaticWeb.Plugs.Log406` — earliest possible logging of 406
       responses so SSE / content-negotiation regressions are visible
       before any other plug can mask them.
    2. `Plug.Static` (`/`) — application assets served from `priv/static`
       with `gzip`/`brotli` pre-compressed siblings (disabled in `:dev`
       because esbuild only rewrites the uncompressed file, which would
       leave a stale `.gz`/`.br` served indefinitely). Versioned (digest)
       requests get a 1-year immutable cache; ETag requests revalidate
       (dev: no-cache; prod: 1 h `must-revalidate`).
    3. `Plug.Static` (`/cases`) — DD case dashboards mounted from the
       umbrella-root `cases/` directory (sibling of `apps/`, `sites/`).
       Every file is publishable; no `only:` restriction. Shared source
       of truth with `sites/promo/static/cases/` via sync script.
    4. `Tidewave` — loaded only when the module is available
       (`Code.ensure_loaded?/1`); optional dev tooling.
    5. **Dev reloaders** (only under `if code_reloading?`) — wrapped by
       `PrismaticWeb.Plugs.DevReloaders` so `DISABLE_DEV_RELOADERS=1`
       short-circuits `Phoenix.CodeReloader`, `Phoenix.LiveReloader`,
       and `Phoenix.Ecto.CheckRepoStatus` per request.
       Profiling (`tools/profile_plugs.exs`, 2026-05-08) showed
       `Phoenix.CodeReloader.reload!` was the dominant ~215 ms/request
       cost in `:dev`. `mix performance.check` sets the env var so the
       performance gate measures real application render cost; manual
       `iex -S mix phx.server` leaves it unset, preserving full
       live-reload UX. The entire `if` block compiles to dead code in
       `:prod`.
    6. `Phoenix.LiveDashboard.RequestLogger` — must precede `Plug.RequestId`
       so the dashboard sees the correlation token.
    7. `Plug.RequestId` + `Plug.Telemetry` — every downstream plug now
       has a stable request id for log correlation and emits
       `[:phoenix, :endpoint, :*]` telemetry spans.
    8. `PrismaticWeb.Plugs.CSPNonce` — **must run before**
       `SecurityHeaders` so the per-request nonce is in `conn.assigns`
       when the CSP header is built and is available to layouts as
       `@csp_nonce`.
    9. `PrismaticWeb.Plugs.SecurityHeaders` — CSP, HSTS, X-Frame-Options,
       etc.
   10. `PrismaticWeb.Plugs.PerformanceMonitor` + `HealthCheck` — early
       observability hooks before body parsing.
   11. `Plug.Parsers` — `:urlencoded`, `:multipart`, `:json` with
       enterprise limits (50 MB max body, 8 MB read buffer, 30 s read
       timeout).
   12. `Plug.MethodOverride` + `Plug.Head` — standard Phoenix shims.
   13. `Plug.Session` (cookie store) — **must run before** anything that
       reads session data.
   14. `PrismaticWeb.Plugs.ExDocStatic` — `/docs` (configurable via
       `Prismatic.DocsPortal.web_path/0`) static documentation. Moved here
       (2026-07-12, was formerly position 8, mounted *before*
       `CSPNonce`/`SecurityHeaders`/`Plug.Session`) so responses carry the
       full security-header set and the plug can read session state — it
       calls `PrismaticWeb.Plugs.Auth.call/2` directly to resolve
       `assigns[:guest?]` for its own auth gate, since `Auth` is normally
       only mounted inside router pipelines, not on the bare endpoint.
       Runs after `Plug.Head` so `HEAD /docs/...` is handled for free
       (rewritten to `GET` upstream, body stripped on the way out).
   15. `PrismaticWeb.Plugs.RateLimiter` — placed **after** the session
       plug so per-user/per-session rate keys are available.
   16. `PrismaticWeb.Router` — terminal dispatch.

  ## Session Configuration

  Sessions are stored in signed cookies (not Redis). Historical context
  (PLAT-3001): a Redis-backed session store caused an infinite loading
  loop when Upstash was unreachable; cookie sessions work reliably and
  Redis can be re-enabled only once connectivity verification and
  graceful fallback are implemented.

  **Security (P0):** `signing_salt` is read from
  `PRISMATIC_SESSION_SIGNING_SALT` at compile time via `System.get_env/2`
  with a dev-only fallback. Production releases **must** set the env var;
  `runtime.exs` validates this at boot. A hardcoded salt in source
  control would let any attacker with repo read access forge session
  cookies.

  Cookie attributes: `same_site: "Lax"`, `max_age: 24 * 60 * 60`
  (24 hours), `secure: Mix.env() == :prod`, `http_only: true`.

  ## Dev vs Prod Binding Strategy

  Binding configuration lives in environment-specific config files
  (`config/dev.exs`, `config/prod.exs`, `config/runtime.exs`), not in
  this module. The endpoint itself is environment-agnostic; the only
  compile-time `Mix.env()` branches in this file gate:

    * dev-only static asset cache headers (`no-cache` revalidation so
      esbuild rebuilds land in the browser immediately);
    * dev-disabled `gzip`/`brotli` pre-compressed asset siblings;
    * `:secure` cookie flag (prod only);
    * `:dev` / `:test` disabling of LiveView long-polling fallback;
    * dev-only mounting of the live-reload socket and reloader plugs.

  All `Mix.env()` references in this module are compile-time and safe
  in releases.

  ## IPv4 / IPv6 Dual-Stack Approach

  Address-family binding (IPv4-only, IPv6-only, or dual-stack) is
  controlled at the Bandit adapter level via `:http`/`:https` options
  in the per-environment endpoint config. `primary_bind_ip/1` is the
  single source of truth for the per-env IP tuple — `config/dev.exs`,
  `config/prod.exs`, and `config/test.exs` read from it rather than
  duplicating the tuples in each file.
  """
  use Phoenix.Endpoint, otp_app: :prismatic_web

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
      # check_origin inherited from endpoint config (prod.exs allows prismatic-prod.fly.dev, prismatic-platform.com)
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
    only: ~w(assets fonts images favicon.ico robots.txt mcp-live-demo.html),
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

  # ExDoc static documentation at Prismatic.DocsPortal.web_path/0 (default
  # /docs). Mounted after CSPNonce/SecurityHeaders/Plug.Session so responses
  # carry the full security-header set and the plug can read session state
  # for its own auth gate (see moduledoc "Plug Pipeline Order & Rationale"
  # above and the plug's own moduledoc for the Auth-ordering rationale).
  plug PrismaticWeb.Plugs.ExDocStatic

  # Rate limiting needs to be after session setup to access session data
  plug PrismaticWeb.Plugs.RateLimiter
  plug PrismaticWeb.Router

  @doc """
  Returns the IP tuple Bandit binds for the given Mix env.

  Single source of truth for the per-env binding decision. Per-env
  config files read from this helper instead of duplicating tuples.

    * `:dev`  → IPv6 wildcard `::` so both `localhost` (resolves to `::1`
      on modern macOS) and `127.0.0.1` reach the listener via dual-stack.
    * `:test` → IPv4 loopback only — test endpoints must never accept
      traffic from outside the host running `mix test`.
    * `:prod` → IPv4 wildcard `0.0.0.0` — production traffic terminates
      at a proxy (Fly.io / nginx) that expects v4.

  Unknown env raises `FunctionClauseError` at the call site, which is
  preferable to a silently-misbound listener that Bandit later rejects
  with a cryptic `einval`.
  """
  @spec primary_bind_ip(:dev | :test | :prod) :: :inet.ip_address()
  def primary_bind_ip(:dev), do: {0, 0, 0, 0, 0, 0, 0, 0}
  def primary_bind_ip(:test), do: {127, 0, 0, 1}
  def primary_bind_ip(:prod), do: {0, 0, 0, 0}
end
