defmodule PrismaticClaude.Application do
  @moduledoc """
  Lightweight supervisor pro .claude bridge. Nezávislé na Prismatic.*.
  """
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: PrismaticClaude.TaskSup},
      {Finch, name: PrismaticClaude.Finch}
    ]

    result = Supervisor.start_link(children, strategy: :one_for_one, name: __MODULE__)

    # Attach Mendel telemetry handler
    PrismaticClaude.Mendel.TelemetryHandler.attach!()

    result
  end
end
