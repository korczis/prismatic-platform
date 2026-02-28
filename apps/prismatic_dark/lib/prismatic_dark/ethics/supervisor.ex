defmodule PrismaticDark.Ethics.Supervisor do
  @moduledoc """
  Supervisor for ethical constraint monitoring processes.

  Manages continuous ethical monitoring, audit logging, and data integrity
  scanning to ensure educational and ethical compliance.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Continuous constraint monitor
      {PrismaticDark.Ethics.ConstraintMonitor, []},

      # Audit logging service
      {PrismaticDark.Ethics.AuditLogger, []},

      # Data integrity scanner
      {PrismaticDark.Ethics.DataIntegrityScanner, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
