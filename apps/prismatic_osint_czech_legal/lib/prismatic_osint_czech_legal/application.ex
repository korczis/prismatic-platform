defmodule PrismaticOsintCzechLegal.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    children = [
      # Runs each adapter call of `PrismaticOsintCzechLegal.Domain`, so an adapter that raises,
      # exits or hangs is reported as an unread source instead of crashing the search
      # (GitLab #2127).
      {Task.Supervisor, name: PrismaticOsintCzechLegal.TaskSupervisor}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticOsintCzechLegal.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
