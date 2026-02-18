defmodule PrismaticHydra.Application do
  @moduledoc """
  OTP Application for PrismaticHydra - Continuous Intelligence Pipeline.

  Manages the supervision tree for the adapter registry, scheduling engine,
  and pipeline orchestration services.
  """

  use Application

  @impl true
  @spec start(Application.start_type(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = [
      {PrismaticHydra.Supervision.PipelineSupervisor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticHydra.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
