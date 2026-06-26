defmodule PrismaticHawkeyeWeb.Application do
  @moduledoc false

  use Application

  require Logger

  # RETIRED: the standalone PrismaticHawkeyeWeb.Endpoint is no longer started.
  #
  # Hawkeye is a headless backend (see HEADLESS_ARCHITECTURE.md); its HTML landing
  # page is now served by the single unified PrismaticWeb endpoint at the
  # configurable `:hawkeye_landing_path` route (default `/hawkeye/landing`).
  #
  # This means PRISMATIC_MODE=hawkeye and START_PRISMATIC_HAWKEYE_WEB no longer
  # start a separate HTTP server. See docs/local-systemd-deployment.md for the
  # rationale and for the deployment that depends on a single Phoenix endpoint.
  @impl true
  def start(_type, _args) do
    Logger.info(
      "[PrismaticHawkeyeWeb] Endpoint RETIRED — served via the single PrismaticWeb endpoint. " <>
        "PRISMATIC_MODE=hawkeye / START_PRISMATIC_HAWKEYE_WEB no longer start a separate server."
    )

    Supervisor.start_link([], strategy: :one_for_one, name: PrismaticHawkeyeWeb.Supervisor)
  end
end
