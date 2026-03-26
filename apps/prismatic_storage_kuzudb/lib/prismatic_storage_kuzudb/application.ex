defmodule PrismaticStorageKuzudb.Application do
  @moduledoc """
  Application module for PrismaticStorageKuzudb.

  Starts the supervision tree for the KuzuDB storage adapter, including
  connection pool supervision, health monitoring, and graph database setup.

  ## Production Status

  KuzuDB has been **disabled in production since 2025-12-03**. The kuzu_nif
  NIF driver requires GLIBC 2.38, but the production Docker image (Debian
  bookworm-slim) provides only GLIBC 2.36. When disabled, this application
  starts an empty supervisor to satisfy the OTP application contract.

  ## Configuration

  The application is disabled by default. To enable, set the environment variable:

      KUZU_ENABLED=true mix phx.server

  When `KUZU_ENABLED` is not set or is any value other than `"true"`, the
  application starts an empty supervisor with no children.
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    # EMERGENCY FIX (2025-12-03): Make KuzuDB optional via environment variable
    # Production crash: kuzu_nif requires GLIBC 2.38, but Debian bookworm-slim provides 2.36
    # Error: "version `GLIBC_2.38' not found"
    # Solution: Check KUZU_ENABLED env var before starting (default: disabled in production)
    kuzu_enabled = System.get_env("KUZU_ENABLED", "false") == "true"
    
    if kuzu_enabled do
      Logger.info("[PrismaticStorageKuzudb] Starting KuzuDB adapter (KUZU_ENABLED=true)")
      start_supervisor()
    else
      Logger.debug("[PrismaticStorageKuzudb] KuzuDB adapter disabled (KUZU_ENABLED=#{System.get_env("KUZU_ENABLED", "false")})")
      Logger.debug("[PrismaticStorageKuzudb] To enable: Set KUZU_ENABLED=true environment variable")
      
      # Return empty supervisor to satisfy OTP application contract
      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticStorageKuzudb.Supervisor)
    end
  end

  defp start_supervisor do
    children = [
      {PrismaticStorageKuzudb.ConnectionPool, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticStorageKuzudb.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
