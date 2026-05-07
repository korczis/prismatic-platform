defmodule PrismaticKernel.Application do
  @moduledoc """
  The PrismaticKernel Application.

  This application provides the self-healing kernel functionality for the Prismatic Platform.
  It monitors system health, detects issues, and can automatically apply fixes based on
  configured operational modes.

  ## Supervised Components

  - **Registry**: Kernel process registry for component lookup
  - **PubSub**: Real-time communication for health status updates
  - **Health Monitor**: Core diagnostic and monitoring system
  - **Operation Manager**: Manages kernel operations and state
  - **Telemetry**: Event collection and metrics

  ## Startup Order

  Components are started in dependency order:
  1. Registry (foundation for other components)
  2. PubSub (required for real-time communication)
  3. Health Monitor (core diagnostic system)
  4. Operation Manager (orchestrates kernel operations)
  5. Telemetry setup (monitoring and metrics)

  ## Operational Modes

  - **AUTO**: Automatically detect and fix issues
  - **ASSIST**: Generate fixes but require approval
  - **DRIVE**: User-guided fix selection and application
  """

  use Application

  require Logger

  @impl true
  @spec start(term(), term()) :: term()
  def start(_type, _args) do
    # ARCHER SUPREME HAWKEYE_MODE: Skip kernel system in lightweight mode
    if System.get_env("PRISMATIC_MODE") == "hawkeye" do
      Logger.info("HAWKEYE_MODE: Skipping PrismaticKernel - not needed for Visitor Intelligence")
      # Return minimal supervisor instead of :ignore to keep Mix happy
      Supervisor.start_link([], strategy: :one_for_one, name: PrismaticKernel.Supervisor)
    else
      Logger.info("Starting PrismaticKernel Application")

    children = [
      # Core registry for kernel processes
      {Registry, keys: :unique, name: PrismaticKernel.Registry},

      # PubSub for real-time health status updates
      {Phoenix.PubSub, name: PrismaticKernel.PubSub},

      # ETS cache for kernel state and diagnostics
      Supervisor.child_spec(
        {Task, fn ->
          :ets.new(PrismaticKernel.Cache, [:named_table, :public, :set, {:read_concurrency, true}, {:write_concurrency, true}])
          :ok
        end},
        id: :ets_cache_init
      )
    ] ++ maybe_health_monitor() ++ [

      # Operation Manager - orchestrates kernel operations
      PrismaticKernel.Operations.Manager,

      # Core Kernel Components
      PrismaticKernel.Core.ModeManager,
      PrismaticKernel.Core.DecisionEngine,
      PrismaticKernel.Core.SafetyController,
      PrismaticKernel.Core.Kernel,

      # ADR System
      PrismaticKernel.ADR.Manager,

      # AI Platform Integration System
      Prismatic.Kernel.AiPlatform,
      Prismatic.Kernel.AiPlatform.PromptGenerator,
      Prismatic.Kernel.AiPlatform.AgentDeployer,
      Prismatic.Kernel.AiPlatform.BlackboardSync,
      Prismatic.Kernel.AiPlatform.LlmOptimizer,
      Prismatic.Kernel.AiPlatform.SocietyCoordinator,

      # Telemetry setup task
      Supervisor.child_spec(
        {Task, fn -> setup_telemetry() end},
        id: :telemetry_setup
      )
    ]

    opts = [strategy: :one_for_one, name: PrismaticKernel.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("PrismaticKernel Application started successfully")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start PrismaticKernel Application: #{inspect(reason)}")
        {:error, reason}
    end
    end
  end

  @impl true
  @spec stop(term()) :: term()
  def stop(_state) do
    Logger.info("Stopping PrismaticKernel Application")
    :ok
  end

  @doc """
  Returns the process registry for PrismaticKernel.
  """
  @spec registry() :: Registry.registry()
  def registry, do: PrismaticKernel.Registry

  @doc """
  Returns the PubSub server for real-time updates.
  """
  @spec pubsub() :: atom()
  def pubsub, do: PrismaticKernel.PubSub

  @doc """
  Returns the ETS cache for kernel state.
  """
  @spec cache() :: atom()
  def cache, do: PrismaticKernel.Cache

  @doc """
  Returns the supervisor for PrismaticKernel.
  """
  @spec supervisor() :: Supervisor.supervisor()
  def supervisor, do: PrismaticKernel.Supervisor

  # Health Monitor periodically spawns `mix compile` / `mix test --max-failures 5`
  # / `mix credo --strict` / `mix sobelow` / `mix hex.outdated` / `mix hex.audit`
  # via System.cmd/2 (see PrismaticKernel.Health.Diagnostics). Each subprocess
  # holds the `_build/<env>` lock for seconds-to-minutes; combined with Phoenix's
  # CodeReloader.Server (GenServer.call(..., :infinity, 5_000)) this deadlocks every
  # dynamic HTTP request in dev. Default true so prod/staging keep the full
  # self-healing kernel feature; set `:health_monitor_enabled, false` in
  # config/dev.exs and config/test.exs.
  defp maybe_health_monitor do
    if Application.get_env(:prismatic_kernel, :health_monitor_enabled, true) do
      [PrismaticKernel.Health.Monitor]
    else
      Logger.info(
        "[PrismaticKernel] Health Monitor disabled via config (:health_monitor_enabled false). " <>
          "Mix-subprocess diagnostics inactive — set true in prod/staging."
      )

      []
    end
  end

  defp setup_telemetry do
    # Attach telemetry handlers for kernel events
    :telemetry.attach_many(
      "prismatic-kernel-telemetry",
      [
        [:prismatic_kernel, :health_check, :start],
        [:prismatic_kernel, :health_check, :stop],
        [:prismatic_kernel, :health_check, :exception],
        [:prismatic_kernel, :operation, :start],
        [:prismatic_kernel, :operation, :stop],
        [:prismatic_kernel, :operation, :exception],
        [:prismatic_kernel, :diagnostic, :completed],
        [:prismatic_kernel, :fix, :applied],
        [:prismatic_kernel, :rollback, :executed]
      ],
      &__MODULE__.handle_telemetry_event/4,
      nil
    )

    Logger.info("Telemetry handlers attached for kernel system")
  end

  def handle_telemetry_event(event_name, measurements, metadata, _config) do
    # Log telemetry events and broadcast via PubSub for real-time updates
    Logger.debug(
      "Kernel telemetry event: #{inspect(event_name)} | " <>
      "Measurements: #{inspect(measurements)} | " <>
      "Metadata: #{inspect(metadata)}"
    )

    # Broadcast health status updates via PubSub
    case event_name do
      [:prismatic_kernel, :health_check, :stop] ->
        Phoenix.PubSub.broadcast(
          PrismaticKernel.PubSub,
          "kernel:health",
          {:health_check_completed, measurements, metadata}
        )

      [:prismatic_kernel, :operation, :stop] ->
        Phoenix.PubSub.broadcast(
          PrismaticKernel.PubSub,
          "kernel:operations",
          {:operation_completed, measurements, metadata}
        )

      _ ->
        :ok
    end
  end
end
