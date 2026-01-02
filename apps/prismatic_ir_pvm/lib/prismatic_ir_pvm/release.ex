defmodule PrismaticIrPvm.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix installed.

  ## Examples

      # Run migrations
      ./bin/prismatic_ir_pvm eval "PrismaticIrPvm.Release.migrate()"

      # Rollback to version
      ./bin/prismatic_ir_pvm eval "PrismaticIrPvm.Release.rollback(PrismaticIrPvm.Repo, 20240101000000)"
  """
  @app :prismatic_ir_pvm

  require Logger

  def migrate do
    load_app()

    for repo <- repos() do
      Logger.info("Running migrations for #{inspect(repo)}")
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end

    Logger.info("Migrations completed successfully")
  end

  @spec rollback(module(), integer() | String.t()) :: term()
  @doc """
  Executes rollback.

    iex> PrismaticIrPvm.Release.rollback(arg_1, arg_1)
    result

    iex> PrismaticIrPvm.Release.rollback(arg_2, arg_2)
    result

    iex> PrismaticIrPvm.Release.rollback(arg_3, arg_3)
    result
  """
  def rollback(repo, version) do
    load_app()
    Logger.info("Rolling back #{inspect(repo)} to version #{version}")
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
    Logger.info("Rollback completed successfully")
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end
end
