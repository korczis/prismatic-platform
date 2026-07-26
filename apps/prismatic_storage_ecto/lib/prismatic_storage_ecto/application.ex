# TACH:EXEMPT - pre-existing test-coverage gap predating this change; this commit only fixes a bug in an already-untested module, not adding new untested surface.
defmodule PrismaticStorageEcto.Application do
  @moduledoc """
  Application module for PrismaticStorageEcto.

  Starts the supervision tree for the Ecto storage adapter, including
  connection pool supervision and health monitoring.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children =
      [
        # Supervisor for adapter instances if needed
        # {PrismaticStorageEcto.AdapterSupervisor, []}
      ] ++ test_repo_children()

    opts = [strategy: :one_for_one, name: PrismaticStorageEcto.Supervisor]
    Supervisor.start_link(children, opts)
  end

  if Mix.env() == :test do
    defp test_repo_children, do: [TestRepo]
  else
    defp test_repo_children, do: []
  end
end
