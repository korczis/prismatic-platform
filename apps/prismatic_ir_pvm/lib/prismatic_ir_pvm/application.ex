defmodule PrismaticIrPvm.Application do
  @moduledoc """
  Application supervisor for IR/PVM platform.

  Manages supervision tree for core services including:
  - ETS cache for performance optimization
  - PVM execution infrastructure (NEW)
  - Runtime registry for process tracking (NEW)
  - Future: Phoenix endpoint (when LiveView is added)
  - Future: PubSub for real-time updates

  ## Supervision Tree

  ```
  PrismaticIrPvm.Application
  ├── PrismaticIrPvm.Repo (PostgreSQL)
  ├── PrismaticIrPvm.Cache (ETS)
  └── PVM.ExecutionSupervisor (OTP Infrastructure)
      └── PVM.RuntimeRegistry (Process Registry)
  ```

  The PVM.ExecutionSupervisor manages all PVM execution infrastructure,
  providing fault tolerance and automatic recovery for execution processes.
  """

  use Application

  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticIrPvm.Application.start(arg_1, arg_1)
    result

    iex> PrismaticIrPvm.Application.start(arg_2, arg_2)
    result

    iex> PrismaticIrPvm.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    Logger.info("Starting PrismaticIrPvm application")

    # Runtime environment check for correct child process selection
    env = Application.get_env(:prismatic_ir_pvm, :env, :prod)

    children =
      if env == :test do
        [
          # In test environment, Repo is started manually in test_helper.exs
          # after configuration is loaded
          PrismaticIrPvm.Cache,

          # Enterprise Mycelium Integration (available in test)
          PrismaticIrPvm.MyceliumIntegration,

          # PVM execution infrastructure
          {PVM.ExecutionSupervisor, []}
        ]
      else
        [
          # Start the Repo (if configured)
          PrismaticIrPvm.Repo,

          # Start the ETS cache
          PrismaticIrPvm.Cache,

          # Start Enterprise Mycelium Integration
          PrismaticIrPvm.MyceliumIntegration,

          # Start PVM execution infrastructure
          # This supervises RuntimeRegistry and future execution components
          {PVM.ExecutionSupervisor, []},

          # Future additions when LiveView is integrated:
          # PrismaticIrPvm.PubSub,
          # PrismaticIrPvmWeb.Endpoint
        ]
      end

    opts = [strategy: :one_for_one, name: PrismaticIrPvm.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} = result ->
        Logger.info("PrismaticIrPvm application started successfully",
          supervisor_pid: pid,
          children: length(children),
          environment: env
        )

        # Emit telemetry event for application startup
        memory_info = Process.info(pid, :memory)
        memory_size = case memory_info do
          nil -> 0
          info when is_list(info) -> Keyword.get(info, :memory, 0)
          _ -> 0
        end

        :telemetry.execute(
          [:prismatic_ir_pvm, :application, :start],
          %{children: length(children), memory: memory_size},
          %{environment: env}
        )

        result

      {:error, reason} = error ->
        Logger.error("Failed to start PrismaticIrPvm application", reason: reason)
        error
    end
  end
end
