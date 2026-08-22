defmodule PrismaticConversations.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticConversations.Providers.Registry
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: PrismaticConversations.Supervisor)
  end
end
