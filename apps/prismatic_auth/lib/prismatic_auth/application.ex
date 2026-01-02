defmodule PrismaticAuth.Application do
  @moduledoc """
  OTP Application for Prismatic Authorization Engine.

  Starts the enforcer supervision tree and default enforcer.
  """
  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

iex> PrismaticAuth.Application.start(arg_1, arg_1)
    result

iex> PrismaticAuth.Application.start(arg_2, arg_2)
    result

iex> PrismaticAuth.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      # Enforcer registry for named enforcers
      {Registry, keys: :unique, name: PrismaticAuth.EnforcerRegistry},
      # Enforcer supervisor for dynamic enforcer management
      PrismaticAuth.Enforcer.Supervisor,
      # Default enforcer (started after supervisor)
      {PrismaticAuth.Enforcer.Server,
       name: {:via, Registry, {PrismaticAuth.EnforcerRegistry, :default}}, adapter: :ets}
    ]

    opts = [strategy: :one_for_one, name: PrismaticAuth.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
