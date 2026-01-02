defmodule PrismaticAudit.Application do
  @moduledoc """
  OTP Application for Prismatic Audit Trail System.
  """
  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

iex> PrismaticAudit.Application.start(arg_1, arg_1)
    result

iex> PrismaticAudit.Application.start(arg_2, arg_2)
    result

iex> PrismaticAudit.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      # Version cleanup task (optional background cleanup of old versions)
      # {PrismaticAudit.VersionCleanup, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticAudit.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
