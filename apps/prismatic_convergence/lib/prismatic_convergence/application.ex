defmodule PrismaticConvergence.Application do
  @moduledoc """
  OTP Application for Prismatic Convergence.

  Supervision tree:

      PrismaticConvergence.Application
      └── PrismaticConvergence.Supervisor (:one_for_one)
          ├── PrismaticConvergence.Telemetry
          └── PrismaticConvergence.PipelineSupervisor (DynamicSupervisor)

  The PipelineSupervisor manages on-demand pipeline processes that are
  started dynamically as convergence jobs are triggered.
  """

  use Application

  @impl true
  @spec start(Application.start_type(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = [
      # Telemetry event handlers
      PrismaticConvergence.Telemetry,

      # DynamicSupervisor for on-demand pipeline processes
      {DynamicSupervisor,
       strategy: :one_for_one, name: PrismaticConvergence.PipelineSupervisor}
    ]

    opts = [strategy: :one_for_one, name: PrismaticConvergence.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  @spec stop(term()) :: :ok
  def stop(_state) do
    :ok
  end
end
