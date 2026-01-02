defmodule PrismaticLogicProlog.Application do
  @moduledoc """
  OTP Application for PrismaticLogicProlog.

  Starts the supervision tree for Prolog engine components.
  """

  use Application

  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticLogicProlog.Application.start(arg_1, arg_1)
    result

    iex> PrismaticLogicProlog.Application.start(arg_2, arg_2)
    result

    iex> PrismaticLogicProlog.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      # Knowledge base registry for named instances
      {Registry, keys: :unique, name: PrismaticLogicProlog.Registry}
    ]

    opts = [strategy: :one_for_one, name: PrismaticLogicProlog.Supervisor]

    Logger.info("Starting PrismaticLogicProlog application")

    Supervisor.start_link(children, opts)
  end
end
