defmodule PrismaticReSources.Application do
  @moduledoc """
  OTP application for `:prismatic_re_sources`.

  The real-estate market-data sources in this app are stateless HTTP clients
  (Tesla + hackney connection pool). No long-running process state is required,
  so the supervision tree starts with an empty child list. Should a future
  source need a rate-limiter GenServer or a cache, add it here.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = []

    opts = [strategy: :one_for_one, name: PrismaticReSources.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
