defmodule PrismaticLean.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

  ## Examples

      iex> {:ok, _pid} = PrismaticLean.Application.start(:normal, [])
      iex> is_pid(_pid)
      true

  """
  def start(_type, _args) do
    children = [
      # Starts a worker by calling: PrismaticLean.Worker.start_link(arg)
      # {PrismaticLean.Worker, arg}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticLean.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
