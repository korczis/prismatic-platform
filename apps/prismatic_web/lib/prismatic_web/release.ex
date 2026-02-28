defmodule PrismaticWeb.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix
  installed.
  """
  require Logger

  @app :prismatic_web

  @spec create_database() :: {:ok, term()} | {:error, term()}
  def create_database do
    load_app()

    # Get the database URL from config
    database_url = System.get_env("DATABASE_URL")

    if database_url do
      # Parse the DATABASE_URL to get the database name
      uri = URI.parse(database_url)

      # Extract the target database name
      target_db = String.trim_leading(uri.path || "/prismatic", "/")

      Logger.info("Checking if database '#{target_db}' exists...")

      # Parse userinfo
      {username, password} =
        case uri.userinfo do
          nil ->
            {"postgres", nil}

          userinfo ->
            case String.split(userinfo, ":") do
              [user, pass] -> {user, pass}
              [user] -> {user, nil}
            end
        end

      # Connect to postgres database (not the target database)
      conn_opts = [
        hostname: uri.host || "localhost",
        port: uri.port || 5432,
        username: username,
        password: password,
        database: "postgres"
      ]

      # Connect to postgres database and create the target database if it doesn't exist
      case Postgrex.start_link(conn_opts) do
        {:ok, conn} ->
          # Check if database exists
          case Postgrex.query(
                 conn,
                 "SELECT 1 FROM pg_database WHERE datname = $1",
                 [target_db]
               ) do
            {:ok, %{num_rows: 0}} ->
              Logger.info("Database '#{target_db}' does not exist, creating...")

              case Postgrex.query(conn, "CREATE DATABASE #{target_db}", []) do
                {:ok, _} ->
                  Logger.info("Database '#{target_db}' created successfully")
                  GenServer.stop(conn)
                  :ok

                {:error, %{postgres: %{code: :duplicate_database}}} ->
                  Logger.info("Database '#{target_db}' already exists")
                  GenServer.stop(conn)
                  :ok

                {:error, error} ->
                  Logger.error("Failed to create database '#{target_db}': #{inspect(error)}")
                  GenServer.stop(conn)
                  {:error, error}
              end

            {:ok, _} ->
              Logger.info("Database '#{target_db}' already exists")
              GenServer.stop(conn)
              :ok

            {:error, error} ->
              Logger.error("Failed to check database existence: #{inspect(error)}")
              GenServer.stop(conn)
              {:error, error}
          end

        {:error, error} ->
          Logger.error("Failed to connect to postgres database: #{inspect(error)}")
          {:error, error}
      end
    else
      Logger.warning("DATABASE_URL not set, skipping database creation")
      :ok
    end
  end

  @spec migrate() :: term()
  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  @spec rollback(term(), term()) :: term()
  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    # Start required dependencies for database operations
    Application.ensure_all_started(:crypto)
    Application.ensure_all_started(:ssl)
    Application.ensure_all_started(:postgrex)
    Application.ensure_loaded(@app)
  end
end
