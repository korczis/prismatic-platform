defmodule AIAD.BackupManager do
  @moduledoc """
  Backup management for AIAD deployment + injection workflows.

  Provides atomic backup/restore semantics for project paths during
  destructive operations (template injection, deployment rollback).

  ## Status

  This module is currently a stub. Callers in `AIAD.DeploymentEngine`
  and `AIAD.InjectionCoordinator` pattern-match on `{:ok, _}` results,
  so this stub returns no-op success values to prevent caller crashes
  while real backup logic is deferred.

  Full implementation deferred — see GitLab issue #1704 for the roadmap
  (timestamped backups under `_aiad_backups/<iso8601>/`, rsync-based
  snapshot, manifest JSON).
  """

  require Logger

  @type project_path :: String.t()
  @type backup_dir :: String.t()
  @type backup_info :: %{backup_dir: backup_dir(), timestamp: DateTime.t(), reason: String.t()}

  @doc """
  Creates a backup of `project_path` for the given `reason`.

  **Status**: Stub implementation — returns a no-op success with a placeholder
  path so callers can pattern-match `{:ok, _}` without crashing. Real backup
  logic deferred. See GitLab issue #1704.
  """
  @spec create_backup(project_path, String.t()) :: {:ok, backup_dir} | {:error, term()}
  def create_backup(project_path, reason) do
    Logger.debug("AIAD.BackupManager stub: create_backup(#{project_path}, #{reason})")
    {:ok, "/tmp/aiad_stub_backup_#{System.os_time(:second)}"}
  end

  @doc """
  Restores a backup from `backup_dir`.

  **Status**: Stub implementation — returns `{:ok, 0}` (zero files restored).
  Matches the arity used by callers in DeploymentEngine and InjectionCoordinator.
  """
  @spec restore_backup(backup_dir) :: {:ok, non_neg_integer()} | {:error, term()}
  def restore_backup(backup_dir) do
    Logger.debug("AIAD.BackupManager stub: restore_backup(#{backup_dir})")
    {:ok, 0}
  end

  @doc """
  Lists all backups for a given project path.

  **Status**: Stub implementation — returns empty list.
  """
  @spec list_backups(project_path) :: [backup_info()]
  def list_backups(_project_path) do
    []
  end

  @doc """
  Deletes a backup.

  **Status**: Stub implementation — returns `:ok` (no-op).
  """
  @spec delete_backup(backup_dir) :: :ok | {:error, term()}
  def delete_backup(_backup_dir) do
    :ok
  end
end
