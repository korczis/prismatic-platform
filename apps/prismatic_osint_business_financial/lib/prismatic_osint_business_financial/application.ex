defmodule PrismaticOsintBusinessFinancial.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

iex> PrismaticOsintBusinessFinancial.Application.start(arg_1, arg_1)
    result

iex> PrismaticOsintBusinessFinancial.Application.start(arg_2, arg_2)
    result

iex> PrismaticOsintBusinessFinancial.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      # Starts a worker by calling: PrismaticOsintBusinessFinancial.Worker.start_link(arg)
      # {PrismaticOsintBusinessFinancial.Worker, arg}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticOsintBusinessFinancial.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
