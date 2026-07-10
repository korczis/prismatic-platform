defmodule PrismaticWeb.HawkeyeLandingPageController do
  @moduledoc """
  Serves the Hawkeye Visitor Intelligence **HTML landing page** from the single
  unified PrismaticWeb endpoint.

  Context: the standalone `PrismaticHawkeyeWeb.Endpoint` has been retired (it no
  longer starts — see `apps/prismatic_hawkeye_web/lib/prismatic_hawkeye_web/application.ex`
  and `docs/local-systemd-deployment.md`). Its landing page is folded here so a
  single Phoenix endpoint serves everything on one port.

  This controller is intentionally distinct from `PrismaticWeb.HawkeyeLandingController`,
  which deliberately returns a headless JSON "no UI" response per the
  HEADLESS_ARCHITECTURE decision. We do not overwrite that contract; this is an
  additive HTML route mounted at the configurable `:hawkeye_landing_path`
  (default `/hawkeye/landing`).

  Rendered with `layout: false` so the page does not inherit the platform
  application chrome; the `:root` layout from the `:browser` pipeline still
  supplies the HTML document shell and compiled assets.
  """
  use PrismaticWeb, :controller

  @doc """
  GET `<hawkeye_landing_path>` — renders the Hawkeye HTML landing page.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    render(conn, :index, layout: false)
  end
end
