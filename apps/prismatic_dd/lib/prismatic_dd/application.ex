defmodule PrismaticDd.Application do
  @moduledoc """
  Minimal OTP Application for Due Diligence.

  Supervision tree:
  - EntityStore (GenServer) - manages entity persistence
  - GraphStore (GenServer) - manages relationship graph
  - CaseStore (GenServer) - manages case metadata

  All stores are file-backed with ETS cache for fast reads.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Entity storage - persons, companies, etc.
      {PrismaticDd.Entity.Store, name: PrismaticDd.Entity.Store},

      # Graph storage - relationships between entities
      {PrismaticDd.Graph.Store, name: PrismaticDd.Graph.Store},

      # Case storage - case metadata and entity collections
      {PrismaticDd.Case.Store, name: PrismaticDd.Case.Store}
    ]

    opts = [strategy: :one_for_one, name: PrismaticDd.Supervisor]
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
