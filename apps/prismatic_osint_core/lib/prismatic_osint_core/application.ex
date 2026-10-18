defmodule PrismaticOsintCore.Application do
  @moduledoc """
  OTP Application for PrismaticOsintCore.

  This application provides the core OSINT investigation infrastructure including:
  - Universal circuit breaker for fault tolerance
  - Investigation orchestration and coordination
  - Rate limiting for external API calls
  - Source behaviour definitions
  - Finding schema management

  ## Supervision Tree

  ```
  PrismaticOsintCore.Supervisor
  ├── Registry (CircuitBreakerRegistry) - Global circuit breaker registry
  ├── CircuitBreakerSupervisor - Dynamic supervisor for circuit breakers
  └── Investigation.Supervisor
      ├── Registry (investigation_registry)
      ├── Registry (rate_limiter_registry)
      ├── DynamicSupervisor (investigation_dynamic)
      └── Task.Supervisor (investigation_tasks)
  ```

  `PrismaticOsintCore.Infrastructure.RateLimiter` is not in this tree. It runs
  under `Prismatic.Supervisors.OSINTSupervisor`, because this application starts
  no children when `:auto_start` is false (dev and test), and a second owner of
  its `:osint_rate_limits` table is refused at `init/1` (GitLab #2102).
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    cond do
      System.get_env("PRISMATIC_MODE") == "hawkeye" ->
        Logger.debug(
          "HAWKEYE_MODE: Skipping PrismaticOsintCore - not needed for Visitor Intelligence"
        )

        # Return minimal supervisor instead of :ignore to keep Mix happy
        Supervisor.start_link([], strategy: :one_for_one, name: PrismaticOsintCore.Supervisor)

      not auto_start_enabled?() ->
        Logger.info(
          "[PrismaticOsintCore] Skipping auto-start (set START_PRISMATIC_OSINT_CORE=true or " <>
            "config :prismatic_osint_core, :auto_start, true to enable)"
        )

        Supervisor.start_link([], strategy: :one_for_one, name: PrismaticOsintCore.Supervisor)

      true ->
        start_supervised()
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_OSINT_CORE") == "true" or
      Application.get_env(:prismatic_osint_core, :auto_start, true) == true
  end

  defp start_supervised do
    children = build_pubsub_spec() ++ core_children()

    Logger.debug("Starting PrismaticOsintCore application with #{length(children)} children")

    opts = [strategy: :one_for_one, name: PrismaticOsintCore.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Mirrors `Prismatic.Application.build_pubsub_spec/0` — both apps share the
  # `Prismatic.PubSub` named instance, so whichever app boots second must skip
  # starting it. Without this guard, `prismatic_osint_core` crashes its boot
  # tree with `:already_started` whenever `prismatic` boots first.
  defp build_pubsub_spec do
    case Process.whereis(Prismatic.PubSub) do
      nil -> [{Phoenix.PubSub, name: Prismatic.PubSub}]
      _pid -> []
    end
  end

  defp core_children do
    [
      # Task supervisor for async tool execution
      {Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor},

      # Tool Registry - Self-registering OSINT tool metadata store
      PrismaticOsintCore.ToolRegistry,

      # Tool Run Store - Execution history tracking
      PrismaticOsintCore.ToolRunStore,

      # Circuit Breaker Registry - Global process registry for circuit breakers
      {Registry,
       keys: :unique, name: PrismaticOsintCore.CircuitBreakerRegistry, meta: [breakers: []]},

      # Circuit Breaker Supervisor - Dynamic supervisor for all circuit breakers
      PrismaticOsintCore.CircuitBreakerSupervisor,

      # Investigation subsystem supervisor - manages investigation orchestration
      PrismaticOsintCore.Investigation.Supervisor
    ]
  end
end
