defmodule PrismaticMycelialNx.Application do
  @moduledoc """
  OTP Application for Prismatic Mycelial NX.

  Starts and supervises the core components:
  - Cache Store (ETS-backed by default)
  - Component Registry
  - Telemetry handlers

  ## Supervision Tree

  ```
  PrismaticMycelialNx.Application (Supervisor)
    PrismaticMycelialNx.Cache.Store (GenServer)
    PrismaticMycelialNx.Meta.Registry (GenServer)
    PrismaticMycelialNx.Telemetry.Handler (Task)
  ```

  ## Configuration

  Configure via application environment:

      config :prismatic_mycelial_nx,
        cache: [
          backend: PrismaticMycelialNx.Cache.Backend.ETS,
          default_ttl: :timer.minutes(30)
        ]
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[PrismaticMycelialNx] Starting application")

    # Store startup time
    Application.put_env(:prismatic_mycelial_nx, :started_at, DateTime.utc_now())

    children = [
      # Cache Store
      {PrismaticMycelialNx.Cache.Store, name: PrismaticMycelialNx.Cache.Store},

      # Component Registry
      {PrismaticMycelialNx.Meta.Registry, name: PrismaticMycelialNx.Meta.Registry},

      # Telemetry handler attachment
      {Task, fn -> attach_telemetry_handlers() end}
    ]

    opts = [strategy: :one_for_one, name: PrismaticMycelialNx.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticMycelialNx] Application started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[PrismaticMycelialNx] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[PrismaticMycelialNx] Application stopping")
    :ok
  end

  defp attach_telemetry_handlers do
    events = [
      [:prismatic_mycelial_nx, :cache, :hit],
      [:prismatic_mycelial_nx, :cache, :miss],
      [:prismatic_mycelial_nx, :cache, :put],
      [:prismatic_mycelial_nx, :cache, :delete],
      [:prismatic_mycelial_nx, :graph, :add_node],
      [:prismatic_mycelial_nx, :graph, :topological_sort],
      [:prismatic_mycelial_nx, :affected, :detect],
      [:prismatic_mycelial_nx, :flow, :map_cached],
      [:prismatic_mycelial_nx, :broadway, :message, :processed]
    ]

    :telemetry.attach_many(
      "prismatic-mycelial-nx-handler",
      events,
      &PrismaticMycelialNx.Telemetry.Handler.handle_event/4,
      nil
    )
  end
end
