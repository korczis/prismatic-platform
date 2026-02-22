defmodule PrismaticStorage.DuckDB.Application do
  @moduledoc """
  DuckDB storage adapter application for Prismatic Platform knowledge management.

  Provides high-performance analytical storage for:
  - Agent definitions (191+ agents)
  - Command specifications (56+ commands)
  - Workflow definitions (39+ workflows)
  - Documentation (1,733+ docs)
  - Session context
  - TODOs and reports

  ## Performance Characteristics
  - Multi-threaded parallel query execution
  - Columnar storage with vectorized execution
  - OLAP-optimized for analytical queries
  - PostgreSQL-compatible SQL syntax
  - Native JSON support with full-text search
  """

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    children =
      if Application.get_env(:prismatic_storage_duckdb, :disabled, false) do
        []
      else
        [PrismaticStorage.DuckDB.ConnectionPool]
      end

    opts = [strategy: :one_for_one, name: PrismaticStorage.DuckDB.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
