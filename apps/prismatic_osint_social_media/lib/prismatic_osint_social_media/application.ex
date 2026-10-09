defmodule PrismaticOsintSocialMedia.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  alias PrismaticOsintSocialMedia.NodeMac

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    children = [
      PrismaticOsintSocialMedia.AuditLedger
    ]

    opts = [strategy: :one_for_one, name: PrismaticOsintSocialMedia.Supervisor]

    # The node key and instance token, before any child can issue or verify an
    # execution grant or a NodeMac. Raises, failing the start, when it cannot.
    init_then_start(&NodeMac.init!/0, fn -> Supervisor.start_link(children, opts) end)
  end

  @doc false
  # Runs `init` (which must return :ok or raise) and only then `start`, so a
  # failed init never starts the supervisor.
  @spec init_then_start((-> :ok), (-> result)) :: result when result: term()
  def init_then_start(init, start) do
    :ok = init.()
    start.()
  end
end
