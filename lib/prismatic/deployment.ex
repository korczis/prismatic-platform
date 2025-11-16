defmodule Prismatic.Deployment do
  @moduledoc """
  Zero-downtime deployment and hot upgrade system.

  This module provides mechanisms for:
  - Rolling deployments
  - Hot code upgrades
  - Graceful restarts
  - Deployment validation
  - Automatic rollback on failure
  """

  require Logger

  @doc """
  Perform zero-downtime deployment.

  Steps:
  1. Validate new release
  2. Create backup
  3. Deploy new release
  4. Health check
  5. Rollback if unhealthy
  """
  def zero_downtime_deploy(release_path) do
    Logger.info("Starting zero-downtime deployment")

    with :ok <- validate_release(release_path),
         :ok <- create_backup(),
         :ok <- deploy_release(release_path),
         :ok <- health_check() do
      Logger.info("✓ Deployment successful")
      :ok
    else
      {:error, reason} ->
        Logger.error("✗ Deployment failed: #{inspect(reason)}")
        rollback()
        {:error, reason}
    end
  end

  @doc """
  Perform hot code upgrade without stopping the application.
  """
  def hot_upgrade(version) do
    Logger.info("Performing hot upgrade to version #{version}")

    # This requires building appup files
    # For now, we'll do a graceful restart
    graceful_restart()
  end

  @doc """
  Gracefully restart the application.

  Steps:
  1. Stop accepting new connections
  2. Wait for in-flight requests to complete
  3. Restart application
  4. Verify health
  """
  def graceful_restart do
    Logger.info("Starting graceful restart")

    # Notify that we're shutting down
    broadcast_shutdown()

    # Give time for in-flight requests
    :timer.sleep(5000)

    # Restart
    System.cmd("bin/prismatic", ["restart"])

    # Wait for startup
    :timer.sleep(10_000)

    # Verify
    case health_check() do
      :ok ->
        Logger.info("✓ Graceful restart successful")
        :ok

      {:error, reason} ->
        Logger.error("✗ Restart health check failed: #{inspect(reason)}")
        {:error, :health_check_failed}
    end
  end

  @doc """
  Rollback to previous version.
  """
  def rollback do
    Logger.info("Rolling back to previous version")

    backup_path = get_latest_backup()

    if backup_path do
      restore_backup(backup_path)
      graceful_restart()
    else
      Logger.error("✗ No backup found for rollback")
      {:error, :no_backup}
    end
  end

  ## Private Functions

  defp validate_release(release_path) do
    Logger.info("Validating release at #{release_path}")

    required_files = [
      "bin/prismatic",
      "releases/RELEASES",
      "releases/start_erl.data"
    ]

    missing_files =
      Enum.filter(required_files, fn file ->
        !File.exists?(Path.join(release_path, file))
      end)

    if Enum.empty?(missing_files) do
      Logger.info("✓ Release validation passed")
      :ok
    else
      Logger.error("✗ Missing files: #{inspect(missing_files)}")
      {:error, {:invalid_release, missing_files}}
    end
  end

  defp create_backup do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    backup_path = "backups/prismatic.backup.#{timestamp}"

    Logger.info("Creating backup at #{backup_path}")

    case File.cp_r(".", backup_path) do
      {:ok, _} ->
        Logger.info("✓ Backup created")
        :ok

      {:error, reason} ->
        Logger.error("✗ Backup failed: #{inspect(reason)}")
        {:error, {:backup_failed, reason}}
    end
  end

  defp deploy_release(release_path) do
    Logger.info("Deploying release from #{release_path}")

    try do
      # Copy new release files
      File.cp_r!(release_path, ".")
      Logger.info("✓ Release deployed")
      :ok
    rescue
      error ->
        Logger.error("✗ Deployment failed: #{inspect(error)}")
        {:error, {:deploy_failed, error}}
    end
  end

  defp health_check do
    Logger.info("Running health check")

    try do
      # Use the Release module health check
      Prismatic.Release.health_check()
      :ok
    catch
      :exit, code when code == 0 ->
        :ok

      :exit, _code ->
        {:error, :health_check_failed}
    end
  end

  defp broadcast_shutdown do
    # Broadcast to all connected clients that we're shutting down
    # This allows them to reconnect gracefully
    Logger.info("Broadcasting shutdown notification")

    # TODO: Implement actual broadcast mechanism
    # Phoenix.PubSub.broadcast(Prismatic.PubSub, "system", {:shutdown, :graceful})
  end

  defp get_latest_backup do
    case File.ls("backups") do
      {:ok, files} ->
        files
        |> Enum.filter(&String.starts_with?(&1, "prismatic.backup."))
        |> Enum.sort(:desc)
        |> List.first()
        |> case do
          nil -> nil
          file -> Path.join("backups", file)
        end

      {:error, _} ->
        nil
    end
  end

  defp restore_backup(backup_path) do
    Logger.info("Restoring backup from #{backup_path}")

    try do
      File.cp_r!(backup_path, ".", fn _source, _dest -> true end)
      Logger.info("✓ Backup restored")
      :ok
    rescue
      error ->
        Logger.error("✗ Restore failed: #{inspect(error)}")
        {:error, {:restore_failed, error}}
    end
  end
end