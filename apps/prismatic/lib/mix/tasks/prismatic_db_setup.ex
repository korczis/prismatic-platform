defmodule Mix.Tasks.Prismatic.Db.Setup do
  @moduledoc """
  Creates prismatic database and enables TimescaleDB extension.
  Run before migrations on Fly.io deployment.
  """
  use Mix.Task
  require Logger

  @shortdoc "Sets up Prismatic database with TimescaleDB"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(_args) do
    # Start required applications
    {:ok, _} = Application.ensure_all_started(:postgrex)

    # Get database URL and parse it
    database_url = System.fetch_env!("DATABASE_URL")
    uri = URI.parse(database_url)

    # Extract connection details
    [username, password] = String.split(uri.userinfo || "postgres:", ":")
    host = uri.host || "localhost"
    port = uri.port || 5432

    Logger.info("Connecting to PostgreSQL at #{host}:#{port} as #{username}")

    # Connect to postgres database
    {:ok, conn} =
      Postgrex.start_link(
        hostname: host,
        port: port,
        username: username,
        password: password,
        database: "postgres"
      )

    # Create prismatic database if it doesn't exist
    case Postgrex.query(conn, "SELECT 1 FROM pg_database WHERE datname = 'prismatic'", []) do
      {:ok, %{num_rows: 0}} ->
        Logger.info("Creating prismatic database...")
        Postgrex.query!(conn, "CREATE DATABASE prismatic", [])
        Logger.info("Database created successfully")

      {:ok, _} ->
        Logger.info("Database 'prismatic' already exists")

      {:error, error} ->
        Logger.error("Failed to check database: #{inspect(error)}")
        System.halt(1)
    end

    # Close connection to postgres
    GenServer.stop(conn)

    # Connect to prismatic database
    {:ok, prismatic_conn} =
      Postgrex.start_link(
        hostname: host,
        port: port,
        username: username,
        password: password,
        database: "prismatic"
      )

    # Enable extensions
    extensions = [
      {"timescaledb", "TimescaleDB"},
      {"uuid-ossp", "UUID generation"},
      {"pg_stat_statements", "Query statistics"}
    ]

    Enum.each(extensions, fn {ext, name} ->
      Logger.info("Enabling #{name} extension...")

      case Postgrex.query(prismatic_conn, "CREATE EXTENSION IF NOT EXISTS \"#{ext}\" CASCADE", []) do
        {:ok, _} -> Logger.info("Extension #{name} enabled")
        {:error, error} -> Logger.warning("Could not enable #{name}: #{inspect(error)}")
      end
    end)

    # Close connection
    GenServer.stop(prismatic_conn)

    Logger.info("Database setup complete!")
  end
end
