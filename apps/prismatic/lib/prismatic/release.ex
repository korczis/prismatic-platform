# SEAL:CODE_EVAL_OK - Standard Phoenix release seed execution
defmodule Prismatic.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix installed.
  """
  require Logger
  @app :prismatic

  @spec migrate() :: term()
  def migrate do
    load_app()

    # Discover all Ecto repos from all loaded applications
    # This ensures that apps like sparkline, hawkeye, etc. are also migrated
    repos =
      Application.loaded_applications()
      |> Enum.flat_map(fn {app, _desc, _vsn} ->
        Application.get_env(app, :ecto_repos, [])
      end)
      |> Enum.uniq()

    Logger.info("Starting migrations for repositories: #{inspect(repos)}")

    results =
      for repo <- repos do
        Logger.info("Migrating repo: #{inspect(repo)}")

        try do
          case Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true)) do
            {:ok, _repo, migrations} ->
              Logger.info(
                "Successfully migrated #{inspect(repo)}: #{length(migrations)} migration(s) applied"
              )

              {:ok, repo, migrations}

            {:error, reason} ->
              Logger.error("Migration failed for #{inspect(repo)}: #{inspect(reason)}")
              {:error, repo, reason}
          end
        rescue
          e ->
            Logger.error("Migration exception for #{inspect(repo)}: #{Exception.message(e)}")

            {:error, repo, e}
        end
      end

    # Report summary
    successes = Enum.count(results, fn r -> elem(r, 0) == :ok end)
    failures = Enum.count(results, fn r -> elem(r, 0) == :error end)

    Logger.info(
      "Migration complete: #{successes} succeeded, #{failures} failed out of #{length(repos)} repos"
    )

    if failures > 0 do
      failed_repos =
        results
        |> Enum.filter(fn r -> elem(r, 0) == :error end)
        |> Enum.map(fn {:error, repo, _reason} -> inspect(repo) end)

      Logger.error("Failed repos: #{Enum.join(failed_repos, ", ")}")
    end

    raise_on_failures!(results)
    results
  end

  @doc false
  # Raises Prismatic.Release.MigrationFailedError if any {:error, repo, reason}
  # tuples exist in results. Returns results unchanged otherwise.
  #
  # This makes `bin/prismatic eval "Prismatic.Release.migrate()"` exit non-zero
  # when one or more repos fail to migrate, so the deploy gate halts instead of
  # silently continuing past a broken schema (issue #1503; ZERO + SEAL pillars).
  @spec raise_on_failures!([tuple()]) :: [tuple()]
  def raise_on_failures!(results) when is_list(results) do
    errors = Enum.filter(results, fn r -> elem(r, 0) == :error end)

    case errors do
      [] ->
        results

      _ ->
        failed =
          Enum.map(errors, fn {:error, repo, reason} ->
            "#{inspect(repo)}: #{inspect(reason)}"
          end)

        raise Prismatic.Release.MigrationFailedError,
          message:
            "Migration failed for #{length(errors)} repo(s): " <>
              Enum.join(failed, "; "),
          failed_repos: Enum.map(errors, fn {:error, repo, _} -> repo end)
    end
  end

  @spec seed() :: term()
  def seed do
    load_app()

    # In a release, the root is usually where the executable is
    # In local dev, it's the project root.
    # We'll try to find it relative to prismatic app's priv dir
    seed_file =
      case :code.priv_dir(:prismatic) do
        {:error, _} -> "priv/repo/seeds.exs"
        path -> Path.join([path, "../../priv/repo/seeds.exs"]) |> Path.expand()
      end

    if File.exists?(seed_file) do
      Logger.info("Running seeds from #{seed_file}...")
      # SEAL:CODE_EVAL_OK — loading seed file from priv directory
      Code.eval_file(seed_file)
    else
      # Try root-relative for release
      release_seed = "/app/priv/repo/seeds.exs"

      if File.exists?(release_seed) do
        Logger.info("Running seeds from #{release_seed}...")
        # SEAL:CODE_EVAL_OK — loading seed file from release path
        Code.eval_file(release_seed)
      else
        Logger.warning("Seed file not found. Checked: #{seed_file} and #{release_seed}")
      end
    end
  end

  @spec rollback(term(), term()) :: term()
  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  @spec check_database_connection() :: :ok | {:error, term()}
  def check_database_connection do
    load_app()

    case repos() do
      [] ->
        Logger.error("No Ecto repos configured for :prismatic application")
        {:error, :no_repos_configured}

      repos_list ->
        repo = List.first(repos_list)

        case Ecto.Migrator.with_repo(repo, fn r ->
               r.query!("SELECT 1")
             end) do
          {:ok, _, _} -> :ok
          {:error, reason} -> {:error, reason}
        end
    end
  rescue
    e ->
      Logger.error("Database connection check failed: #{inspect(e)}")
      {:error, {:exception, e}}
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    # Many platforms require SSL when connecting to the database
    Application.ensure_all_started(:ssl)

    # Load all relevant umbrella apps to discover their repos
    # Each app that has an Ecto repo must be loaded here for migration discovery
    apps_to_load = [
      :prismatic,
      :prismatic_web,
      :prismatic_hawkeye,
      :sparkline,
      :prismatic_ir_pvm,
      :prismatic_storage_ecto
    ]

    for app <- apps_to_load do
      case Application.ensure_loaded(app) do
        :ok ->
          :ok

        {:error, {:already_loaded, ^app}} ->
          :ok

        {:error, reason} ->
          Logger.warning(
            "Could not load application #{inspect(app)}: #{inspect(reason)} - skipping"
          )
      end
    end

    :ok
  end

  @spec create_database() :: :ok | {:error, term()}
  def create_database do
    load_app()

    database_url = System.get_env("DATABASE_URL")

    if database_url do
      uri = URI.parse(database_url)
      target_db = String.trim_leading(uri.path || "/prismatic", "/")

      Logger.info("Checking if database '#{target_db}' exists...")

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

      conn_opts = [
        hostname: uri.host || "localhost",
        port: uri.port || 5432,
        username: username,
        password: password,
        database: "postgres"
      ]

      case Postgrex.start_link(conn_opts) do
        {:ok, conn} ->
          case Postgrex.query(conn, "SELECT 1 FROM pg_database WHERE datname = $1", [target_db]) do
            {:ok, %{num_rows: 0}} ->
              Logger.info("Database '#{target_db}' does not exist, creating...")

              case Postgrex.query(conn, "CREATE DATABASE #{target_db}", []) do
                {:ok, _} ->
                  Logger.info("Database '#{target_db}' created successfully")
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
end

defmodule Prismatic.Release.MigrationFailedError do
  @moduledoc """
  Raised by `Prismatic.Release.migrate/0` when one or more Ecto repos fail to
  migrate. Propagates through `bin/prismatic eval` so the shell wrapper exits
  non-zero, halting deployment per SEAL/ZERO doctrine (issue #1503).
  """
  defexception [:message, :failed_repos]
end
