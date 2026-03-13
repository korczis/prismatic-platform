defmodule PrismaticStats.Application do
  @moduledoc """
  Dynamic Platform Statistics Application.

  Provides real-time, data-driven platform metrics following NMND/NWB principles.
  Eliminates all hardcoded statistics through ETS-based registry system.
  """

  use Application

  def start(_type, _args) do
    children = [
      {PrismaticStats.Registry, []},
      {PrismaticStats.FileWatcher, []},
      {PrismaticStats.Validator, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticStats.Supervisor]
    Supervisor.start_link(children, opts)
  end
end