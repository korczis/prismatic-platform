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
      {Phoenix.PubSub, name: Prismatic.PubSub},
      # LLM Chat Session infrastructure (commented out until module is implemented)
      # {Registry, keys: :unique, name: Prismatic.LLM.ChatSessionRegistry},
      # Prismatic.LLM.ChatSessionSupervisor
      # Start a worker by calling: Prismatic.Worker.start_link(arg)
      # {Prismatic.Worker, arg}
    ]

    # Start periodic cleanup for chat sessions (commented out until module is implemented)
    # Prismatic.LLM.ChatSessionSupervisor.start_cleanup_task(
    #   cleanup_interval_minutes: 30,
    #   max_idle_minutes: 60
    # )

    Supervisor.start_link(children, strategy: :one_for_one, name: Prismatic.Supervisor)
  end
end
