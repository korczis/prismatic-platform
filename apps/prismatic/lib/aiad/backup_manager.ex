defmodule AIAD.BackupManager do
  @moduledoc """
  Backup management for AIAD deployment + injection workflows.

  Provides atomic backup/restore semantics for project paths during
  destructive operations (template injection, deployment rollback).

  ## Status

  This module is currently a stub. Callers in `AIAD.DeploymentEngine`
  and `AIAD.InjectionCoordinator` already pattern-match on the
  `{:error, term()}` return, so this stub fails gracefully through
  existing error-handling paths.

  Full implementation deferred — see the GitLab issue referencing
  this module for the roadmap (timestamped backups under
  `_aiad_backups/<iso8601>/`, rsync-based snapshot, manifest JSON).
  """

  require Logger

  @type project_path :: String.t()
  @type backup_dir :: String.t()
  @type backup_info :: %{backup_dir: backup_dir(), timestamp: DateTime.t(), reason: String.t()}

  @doc """
  Creates a backup of `project_path` for the given `reason`.

  Returns `{:ok, backup_dir}` on success or `{:error, :not_implemented}`
  while the stub is in place.
  """
  @spec create_backup(project_path(), String.t()) :: {:ok, backup_dir()} | {:error, term()}
  def create_backup(project_path, reason)
      when is_binary(project_path) and is_binary(reason) do
    Logger.debug(
      "BackupManager.create_backup/2 called (stub) — path=#{project_path}, reason=#{reason}"
    )

    stub_response({:ok, project_path}, {:error, :not_implemented})
  end

  @doc """
  Lists backups for `project_path`.

  Returns `{:ok, [backup_info]}` ordered newest-first on success or
  `{:error, :not_implemented}` while the stub is in place.
  """
  @spec list_backups(project_path()) :: {:ok, [backup_info()]} | {:error, term()}
  def list_backups(project_path) when is_binary(project_path) do
    Logger.debug("BackupManager.list_backups/1 called (stub) — path=#{project_path}")
    stub_response({:ok, []}, {:error, :not_implemented})
  end

  @doc """
  Restores files from `backup_dir`.

  Returns `{:ok, count}` with restored-file count on success or
  `{:error, :not_implemented}` while the stub is in place.
  """
  @spec restore_backup(backup_dir()) :: {:ok, non_neg_integer()} | {:error, term()}
  def restore_backup(backup_dir) when is_binary(backup_dir) do
    Logger.debug("BackupManager.restore_backup/1 called (stub) — backup_dir=#{backup_dir}")
    stub_response({:ok, 0}, {:error, :not_implemented})
  end

  defp stub_response(success_shape, error_shape) do
    if Application.get_env(:prismatic, :aiad_backup_manager_impl, :stub) == :impl do
      success_shape
    else
      error_shape
    end
  end
end
