defmodule PrismaticNexus.Application do
  @moduledoc """
  OTP Application for PrismaticNexus - Unified Entity Resolution.

  Manages the supervision tree for entity resolution services including
  the entity store, resolution pipeline, and telemetry reporting.
  """

  use Application

  @impl true
  @spec start(Application.start_type(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = [
      {PrismaticNexus.Supervision.EntitySupervisor, []},
      {PrismaticNexus.Supervision.ResolutionSupervisor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticNexus.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
