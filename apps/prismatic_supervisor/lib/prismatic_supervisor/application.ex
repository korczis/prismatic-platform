defmodule PrismaticSupervisor.Application do
  @moduledoc """
  OTP Application for PrismaticSupervisor.

  Compositional supervision with dependency-aware startup.
  Currently starts a minimal supervisor while full implementation is in progress.
  """

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    Logger.info("[PrismaticSupervisor] Starting application...")

    children = []

    opts = [strategy: :one_for_one, name: PrismaticSupervisor.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  @spec stop(term()) :: :ok
  def stop(_state) do
    Logger.info("[PrismaticSupervisor] Stopping application...")
    :ok
  end
end
