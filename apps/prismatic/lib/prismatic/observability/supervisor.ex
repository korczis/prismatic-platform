defmodule Prismatic.Observability.Supervisor do
  @moduledoc """
  Supervises the observability substrate:

    * `Prismatic.Observability.Writer` — Postgres persistence + PubSub
      fanout
    * `Prismatic.Observability.FileSink` — dev filesystem multiplex

  Strategy: `:one_for_one` — each child handles its own failure
  isolation; restarting one shouldn't take the other down.

  Started after `Prismatic.Supervisors.InfrastructureSupervisor` so
  the Repo and PubSub are guaranteed up. After this supervisor
  starts, `Prismatic.Application` calls
  `Prismatic.Observability.LoggerHandler.attach/1` to wire the
  `:logger` handler.
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Prismatic.Observability.Writer, []},
      {Prismatic.Observability.FileSink, []}
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 5, max_seconds: 30)
  end
end
