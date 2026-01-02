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
  @doc """
  Executes start.

iex> PrismaticStorage.DuckDB.Application.start(arg_1, arg_1)
    result

iex> PrismaticStorage.DuckDB.Application.start(arg_2, arg_2)
    result

iex> PrismaticStorage.DuckDB.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      {PrismaticStorage.DuckDB.ConnectionPool, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticStorage.DuckDB.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
