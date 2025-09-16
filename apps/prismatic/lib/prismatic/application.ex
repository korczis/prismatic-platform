defmodule Prismatic.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Prismatic.Repo,
      {DNSCluster, query: Application.get_env(:prismatic, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Prismatic.PubSub}
      # Start a worker by calling: Prismatic.Worker.start_link(arg)
      # {Prismatic.Worker, arg}
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: Prismatic.Supervisor)
  end
end
