defmodule PrismaticDd.Application do
  @moduledoc """
  OTP Application for Due Diligence.

  Supervision tree:
  - SourceRegistry (GenServer) - ETS-based source registry for self-registering DD sources
  - Entity.Store (GenServer) - manages entity persistence (legacy ETS)
  - Graph.Store (GenServer) - manages relationship graph (legacy ETS)
  - Case.Store (GenServer) - manages case metadata (legacy ETS)
  - SessionRegistry (Registry) - process registry for investigation sessions
  - SessionSupervisor (DynamicSupervisor) - manages investigation session processes
  - TaskSupervisor (Task.Supervisor) - for async pipeline operations
  - Scheduler (GenServer) - periodic refresh scheduling
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # DD Source Registry - must start first for source registration
      PrismaticDd.SourceRegistry,

      # Entity storage - persons, companies, etc. (legacy ETS store)
      {PrismaticDd.Entity.Store, name: PrismaticDd.Entity.Store},

      # Graph storage - relationships between entities (legacy ETS store)
      {PrismaticDd.Graph.Store, name: PrismaticDd.Graph.Store},

      # Case storage - case metadata and entity collections (legacy ETS store)
      {PrismaticDd.Case.Store, name: PrismaticDd.Case.Store},

      # Session registry for looking up sessions by ID
      {Registry, keys: :unique, name: PrismaticDd.SessionRegistry},

      # Dynamic supervisor for investigation sessions
      PrismaticDd.SessionSupervisor,

      # Task supervisor for async pipeline operations
      {Task.Supervisor, name: PrismaticDd.TaskSupervisor},

      # Scheduler for periodic entity refresh
      PrismaticDd.Scheduler
    ]

    opts = [strategy: :rest_for_one, name: PrismaticDd.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @doc """
  Returns the data directory for persistence.
  """
  @spec data_dir() :: String.t()
  def data_dir do
    Application.get_env(:prismatic_dd, :data_dir) ||
      Path.join(Application.app_dir(:prismatic_dd), "priv/data")
  end
end
