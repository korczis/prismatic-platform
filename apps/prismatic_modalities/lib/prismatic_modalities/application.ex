defmodule PrismaticModalities.Application do
  @moduledoc false

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticModalities.Application.start(arg_1, arg_1)
    result

    iex> PrismaticModalities.Application.start(arg_2, arg_2)
    result

    iex> PrismaticModalities.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      {PrismaticModalities.Registry, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticModalities.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
