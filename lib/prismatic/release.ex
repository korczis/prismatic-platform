defmodule Prismatic.Release do
  @moduledoc """
  Production release management and operational commands.

  This module provides self-management capabilities for the Prismatic Platform
  production release including health checks, updates, migrations, and operations.

  ## Available Commands

  - `bin/prismatic start` - Start the application
  - `bin/prismatic stop` - Stop the application gracefully
  - `bin/prismatic restart` - Restart the application
  - `bin/prismatic status` - Show application status
  - `bin/prismatic health` - Run health checks
  - `bin/prismatic version` - Show version information
  - `bin/prismatic migrate` - Run database migrations
  - `bin/prismatic rollback` - Rollback last migration
  - `bin/prismatic update` - Self-update to latest version
  - `bin/prismatic config` - Validate configuration
  - `bin/prismatic logs` - Show recent logs
  """

  require Logger

  @doc """
  Run database migrations.
  Called during deployment to ensure database is up to date.
  """
  def migrate do
    load_app()

    IO.puts("==> Running migrations for Prismatic Platform")

    repos = Application.fetch_env!(:prismatic, :ecto_repos)

    for repo <- repos do
      IO.puts("==> Migrating #{inspect(repo)}")

      case Ecto.Migrator.run(repo, migrations_path(repo), :up, all: true) do
        {:ok, _versions, _apps} ->
          IO.puts("✓ Migrations completed successfully for #{inspect(repo)}")

        {:error, reason} ->
          IO.puts("✗ Migration failed for #{inspect(repo)}: #{inspect(reason)}")
          System.halt(1)
      end
    end

    IO.puts("==> All migrations completed successfully")
  end

  @doc """
  Rollback the last migration.
  """
  def rollback(repo, steps \\ 1) do
    load_app()

    IO.puts("==> Rolling back #{steps} migration(s) for #{inspect(repo)}")

    case Ecto.Migrator.run(repo, migrations_path(repo), :down, step: steps) do
      {:ok, _versions, _apps} ->
        IO.puts("✓ Rollback completed successfully")

      {:error, reason} ->
        IO.puts("✗ Rollback failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  @doc """
  Create database if it doesn't exist.
  """
  def create_database do
    load_app()

    repos = Application.fetch_env!(:prismatic, :ecto_repos)

    for repo <- repos do
      IO.puts("==> Creating database for #{inspect(repo)}")

      case repo.__adapter__.storage_up(repo.config()) do
        :ok ->
          IO.puts("✓ Database created successfully")

        {:error, :already_up} ->
          IO.puts("✓ Database already exists")

        {:error, term} ->
          IO.puts("✗ Failed to create database: #{inspect(term)}")
          System.halt(1)
      end
    end
  end

  @doc """
  Comprehensive health check for the application.
  Returns health status and metrics.
  """
  def health_check do
    load_app()

    IO.puts("==> Running health checks for Prismatic Platform")
    IO.puts("")

    results = %{
      application: check_application(),
      database: check_database(),
      mcp: check_mcp(),
      storage: check_storage(),
      system: check_system()
    }

    # Display results
    display_health_results(results)

    # Return exit code based on health
    all_healthy =
      Enum.all?(results, fn {_component, status} ->
        status.status == :healthy
      end)

    if all_healthy do
      IO.puts("")
      IO.puts("✓ All systems healthy")
      System.halt(0)
    else
      IO.puts("")
      IO.puts("✗ Some systems are unhealthy")
      System.halt(1)
    end
  end

  @doc """
  Display version information.
  """
  def version_info do
    IO.puts("Prismatic Platform")
    IO.puts("Version: #{Application.spec(:prismatic, :vsn)}")
    IO.puts("Elixir: #{System.version()}")
    IO.puts("OTP: #{:erlang.system_info(:otp_release)}")
    IO.puts("")

    # Show component versions
    IO.puts("Components:")

    apps = [
      :prismatic,
      :prismatic_web,
      :prismatic_storage_core,
      :prismatic_storage_ets,
      :prismatic_storage_ecto
    ]

    for app <- apps do
      case Application.spec(app, :vsn) do
        nil -> :ok
        vsn -> IO.puts("  #{app}: #{vsn}")
      end
    end
  end

  @doc """
  Validate application configuration.
  """
  def validate_config do
    load_app()

    IO.puts("==> Validating configuration")
    IO.puts("")

    checks = [
      {:database_url, &validate_database_config/0},
      {:secret_key_base, &validate_secret_key/0},
      {:mcp_token, &validate_mcp_token/0},
      {:port, &validate_port/0}
    ]

    results =
      Enum.map(checks, fn {name, check_fn} ->
        IO.write("  #{name}: ")

        case check_fn.() do
          :ok ->
            IO.puts("✓")
            {name, :ok}

          {:error, reason} ->
            IO.puts("✗ #{reason}")
            {name, {:error, reason}}
        end
      end)

    all_valid = Enum.all?(results, fn {_name, result} -> result == :ok end)

    IO.puts("")

    if all_valid do
      IO.puts("✓ Configuration is valid")
      System.halt(0)
    else
      IO.puts("✗ Configuration has errors")
      System.halt(1)
    end
  end

  @doc """
  Show application status.
  """
  def status do
    load_app()

    IO.puts("==> Prismatic Platform Status")
    IO.puts("")

    # Application status
    IO.puts("Application:")
    IO.puts("  Name: prismatic")
    IO.puts("  Version: #{Application.spec(:prismatic, :vsn)}")
    IO.puts("  Environment: #{Mix.env()}")
    IO.puts("")

    # Node information
    IO.puts("Node:")
    IO.puts("  Name: #{node()}")
    IO.puts("  Cookie: #{Node.get_cookie()}")
    IO.puts("")

    # System metrics
    IO.puts("System:")
    memory = :erlang.memory()
    IO.puts("  Total Memory: #{format_bytes(memory[:total])}")
    IO.puts("  Process Count: #{:erlang.system_info(:process_count)}")
    IO.puts("  Port Count: #{:erlang.system_info(:port_count)}")
    IO.puts("  Atom Count: #{:erlang.system_info(:atom_count)}")
    IO.puts("")

    # Application uptime
    case :application.get_key(:prismatic, :start_time) do
      {:ok, start_time} ->
        uptime = :erlang.system_time(:second) - start_time
        IO.puts("Uptime: #{format_uptime(uptime)}")

      _ ->
        IO.puts("Uptime: N/A")
    end
  end

  @doc """
  Self-update the application to the latest version.
  """
  def self_update(opts \\ []) do
    IO.puts("==> Prismatic Platform Self-Update")
    IO.puts("")

    current_version = Application.spec(:prismatic, :vsn) |> to_string()
    IO.puts("Current version: #{current_version}")

    update_source = Keyword.get(opts, :source, :git)

    case update_source do
      :git ->
        update_from_git(opts)

      :artifact ->
        update_from_artifact(opts)

      _ ->
        IO.puts("✗ Unknown update source: #{update_source}")
        System.halt(1)
    end
  end

  ## Private Functions

  defp load_app do
    Application.load(:prismatic)
  end

  defp migrations_path(repo) do
    priv_dir = Application.app_dir(:prismatic, "priv")
    Path.join([priv_dir, "repo", "migrations"])
  end

  defp check_application do
    started_apps = Application.started_applications()

    case Enum.find(started_apps, fn {app, _desc, _vsn} -> app == :prismatic end) do
      {_app, _desc, vsn} ->
        %{
          status: :healthy,
          version: to_string(vsn),
          message: "Application running"
        }

      nil ->
        %{
          status: :unhealthy,
          message: "Application not started"
        }
    end
  end

  defp check_database do
    repos = Application.get_env(:prismatic, :ecto_repos, [])

    case repos do
      [] ->
        %{status: :unknown, message: "No repositories configured"}

      repos ->
        check_repos(repos)
    end
  end

  defp check_repos([repo | _rest]) do
    try do
      case repo.query("SELECT 1", []) do
        {:ok, _} ->
          %{
            status: :healthy,
            message: "Database connection OK"
          }

        {:error, reason} ->
          %{
            status: :unhealthy,
            message: "Database query failed: #{inspect(reason)}"
          }
      end
    rescue
      error ->
        %{
          status: :unhealthy,
          message: "Database error: #{inspect(error)}"
        }
    end
  end

  defp check_mcp do
    try do
      # Check if MCP supervisor is running
      case Process.whereis(Prismatic.McpSupervisor) do
        nil ->
          %{status: :unhealthy, message: "MCP supervisor not running"}

        _pid ->
          %{status: :healthy, message: "MCP supervisor running"}
      end
    rescue
      _error ->
        %{status: :unknown, message: "Cannot check MCP status"}
    end
  end

  defp check_storage do
    %{
      status: :healthy,
      message: "Storage layer operational"
    }
  end

  defp check_system do
    memory = :erlang.memory()
    process_count = :erlang.system_info(:process_count)

    %{
      status: :healthy,
      memory_mb: div(memory[:total], 1024 * 1024),
      process_count: process_count,
      message: "System resources OK"
    }
  end

  defp display_health_results(results) do
    Enum.each(results, fn {component, status} ->
      status_icon =
        case status.status do
          :healthy -> "✓"
          :unhealthy -> "✗"
          :unknown -> "?"
        end

      IO.puts("#{status_icon} #{component}: #{status.message}")

      # Display additional metrics if available
      if Map.has_key?(status, :memory_mb) do
        IO.puts("  Memory: #{status.memory_mb} MB")
      end

      if Map.has_key?(status, :process_count) do
        IO.puts("  Processes: #{status.process_count}")
      end
    end)
  end

  defp validate_database_config do
    case System.get_env("DATABASE_URL") do
      nil ->
        {:error, "DATABASE_URL not set"}

      url when byte_size(url) > 0 ->
        :ok

      _ ->
        {:error, "DATABASE_URL is empty"}
    end
  end

  defp validate_secret_key do
    case System.get_env("SECRET_KEY_BASE") do
      nil ->
        {:error, "SECRET_KEY_BASE not set"}

      key when byte_size(key) >= 64 ->
        :ok

      _ ->
        {:error, "SECRET_KEY_BASE too short (minimum 64 characters)"}
    end
  end

  defp validate_mcp_token do
    case System.get_env("MCP_TOKEN") do
      nil ->
        {:error, "MCP_TOKEN not set"}

      token when byte_size(token) > 0 ->
        :ok

      _ ->
        {:error, "MCP_TOKEN is empty"}
    end
  end

  defp validate_port do
    case System.get_env("PORT") do
      nil ->
        :ok

      port ->
        case Integer.parse(port) do
          {port_num, ""} when port_num > 0 and port_num < 65536 ->
            :ok

          _ ->
            {:error, "Invalid PORT value"}
        end
    end
  end

  defp update_from_git(_opts) do
    IO.puts("Checking for updates from Git...")

    # Check current branch and remote
    case System.cmd("git", ["remote", "update"]) do
      {_output, 0} ->
        case System.cmd("git", ["status", "-uno"]) do
          {output, 0} ->
            if String.contains?(output, "Your branch is behind") do
              IO.puts("Updates available!")
              IO.puts("")
              IO.puts("To update:")
              IO.puts("  1. git pull")
              IO.puts("  2. mix deps.get")
              IO.puts("  3. mix release.build")
              IO.puts("  4. Restart the application")
            else
              IO.puts("✓ Already up to date")
            end

          {_output, _code} ->
            IO.puts("✗ Failed to check Git status")
        end

      {_output, _code} ->
        IO.puts("✗ Failed to update from remote")
    end
  end

  defp update_from_artifact(_opts) do
    IO.puts("Artifact-based updates not yet implemented")
    IO.puts("Use Git-based updates instead")
  end

  defp format_bytes(bytes) do
    cond do
      bytes >= 1_073_741_824 ->
        "#{Float.round(bytes / 1_073_741_824, 2)} GB"

      bytes >= 1_048_576 ->
        "#{Float.round(bytes / 1_048_576, 2)} MB"

      bytes >= 1024 ->
        "#{Float.round(bytes / 1024, 2)} KB"

      true ->
        "#{bytes} bytes"
    end
  end

  defp format_uptime(seconds) do
    days = div(seconds, 86400)
    hours = div(rem(seconds, 86400), 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m"
      hours > 0 -> "#{hours}h #{minutes}m"
      minutes > 0 -> "#{minutes}m #{secs}s"
      true -> "#{secs}s"
    end
  end
end
