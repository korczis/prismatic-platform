defmodule PrismaticApi.Release do
  @moduledoc """
  Release tasks for Prismatic API application.

  Used for running migrations and other release-time tasks.
  """

  @app :prismatic_api

  @spec migrate() :: :ok
  def migrate do
    ensure_started()

    IO.puts("Running migrations for #{@app}...")

    # We don't have migrations for the API service itself,
    # but we ensure the main app database is migrated if needed
    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end

    IO.puts("Migrations completed successfully.")
  end

  @spec rollback(module(), integer()) :: {:ok, term(), term()}
  def rollback(repo, version) do
    ensure_started()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos do
    # Return any repos that the API needs to connect to
    # Currently the API is stateless but may need database access for caching
    Application.get_env(@app, :ecto_repos, [])
  end

  defp ensure_started do
    Application.ensure_all_started(:ssl)
  end

  @doc """
  Pre-warm the endpoint discovery cache by scanning all modules at startup.
  This is called automatically by the application supervisor.
  """
  @spec prewarm_cache() :: :ok
  def prewarm_cache do
    IO.puts("Pre-warming API endpoint cache...")

    # Trigger a scan of all Prismatic modules
    PrismaticApi.Discovery.Registry.rescan()

    # Wait for scan to complete using receive-after pattern
    receive do
    after
      2000 -> :ok
    end

    count = PrismaticApi.Discovery.Registry.count()
    IO.puts("API cache warmed with #{count} endpoints discovered.")
  end

  @doc """
  Health check for deployment verification.
  """
  @spec health_check() :: :ok | :error
  def health_check do
    case PrismaticApi.Discovery.Registry.health() do
      :ok ->
        endpoints = PrismaticApi.Discovery.Registry.count()
        IO.puts("Health check passed. Registry operational with #{endpoints} endpoints.")
        :ok

      :error ->
        IO.puts("Health check failed. Registry not operational.")
        :error
    end
  end
end
