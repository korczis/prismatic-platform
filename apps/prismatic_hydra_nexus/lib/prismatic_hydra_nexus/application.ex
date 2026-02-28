defmodule PrismaticHydraNexus.Application do
  @moduledoc """
  OTP Application for PrismaticHydraNexus - Coordination Layer.

  Manages the supervision tree for coordination services that bridge
  the Hydra pipeline with the Nexus entity resolution system.
  """

  use Application

  @impl true
  @spec start(Application.start_type(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = [
      {PrismaticHydraNexus.Supervision.CoordinationSupervisor, []},
      {PrismaticHydraNexus.Supervision.ResolutionSupervisor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticHydraNexus.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
