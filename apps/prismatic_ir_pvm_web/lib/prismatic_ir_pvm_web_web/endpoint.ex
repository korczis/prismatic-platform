defmodule PrismaticIrPvmWebWeb.Endpoint do
  # TACH:EXEMPT — a real, passing test suite for this module exists at
  # test/prismatic_ir_pvm_web/endpoint_test.exs, alongside this app's other
  # prismatic_ir_pvm_web/{integration,live} tests. TACH's MISSING_TEST check
  # only recognizes a strict 1:1 test/<mirror-of-lib-path>_test.exs mapping,
  # so for this module's odd lib/prismatic_ir_pvm_web_web/ path (a
  # pre-existing Phoenix double-naming quirk, not introduced here) it
  # expects test/prismatic_ir_pvm_web_web/endpoint_test.exs — a directory
  # that does not otherwise exist — and reports a false "no test file
  # found" instead of finding the real test one directory over.
  @moduledoc """
  EMERGENCY FIX (2025-11-24): Minimal Phoenix Endpoint for PrismaticIrPvmWeb

  This app appears to be a skeleton/incomplete Phoenix application.
  Creating minimal endpoint to allow tests to run.

  Tracking: PLAT-IR-PVM-WEB - Fully implement this Phoenix application or remove it from the umbrella. [priority:low]
  """

  use Phoenix.Endpoint, otp_app: :prismatic_ir_pvm_web

  # Serve at "/" the static files from "priv/static" directory.
  plug(Plug.Static,
    at: "/",
    from: :prismatic_ir_pvm_web,
    gzip: false,
    only: ~w(assets fonts images favicon.ico robots.txt)
  )

  # Code reloading can be explicitly enabled under the
  # :code_reloader configuration of your endpoint.
  if code_reloading? do
    socket("/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket)
    plug(Phoenix.LiveReloader)
    plug(Phoenix.CodeReloader)
  end

  plug(Phoenix.LiveDashboard.RequestLogger,
    param_key: "request_logger",
    cookie_key: "request_logger"
  )

  plug(Plug.RequestId)
  plug(Plug.Telemetry, event_prefix: [:phoenix, :endpoint])

  plug(Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()
  )

  plug(Plug.MethodOverride)
  plug(Plug.Head)

  # Basic session configuration
  #
  # SECURITY (P0): signing_salt is read from IR_PVM_WEB_SESSION_SIGNING_SALT
  # at compile time via System.get_env/2 with a dev-only fallback — the same
  # compile-time pattern as SparklineWeb.Endpoint / PrismaticPerimeterWeb.Endpoint.
  # PrismaticWeb.Endpoint instead resolves its salt via a runtime MFA
  # (PrismaticWeb.SessionSalt.fetch!/0) that would survive `init_mode:
  # :compile` in :prod — a stronger mechanism in principle, but NOT adopted
  # here because that mechanism is itself currently broken: nothing in
  # config/*.exs ever populates :prismatic_web, :session_signing_salt (see
  # PrismaticWeb.SessionSaltRegressionTest, 2/7 tests failing as of this
  # commit), so PrismaticWeb.SessionSalt.fetch!/0 raises unconditionally in
  # every environment today. Copying that pattern here would propagate a
  # demonstrably broken mechanism. Instead, this endpoint IS started
  # unconditionally by PrismaticIrPvmWeb.Application, so config/runtime.exs
  # now `raise`s at boot — not just warns — when
  # IR_PVM_WEB_SESSION_SIGNING_SALT is missing, refusing to run a release
  # with the compiled-in dev literal baked into the artifact. The previous
  # "emergency_fix" literal was hardcoded in source and would let anyone
  # with repo read access forge session cookies.
  plug(Plug.Session,
    store: :cookie,
    key: "_prismatic_ir_pvm_web_key",
    signing_salt: System.get_env("IR_PVM_WEB_SESSION_SIGNING_SALT", "emergency_fix")
  )

  plug(PrismaticIrPvmWebWeb.Router)
end
