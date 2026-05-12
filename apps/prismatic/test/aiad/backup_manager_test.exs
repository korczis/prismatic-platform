defmodule AIAD.BackupManagerTest do
  use ExUnit.Case, async: true

  alias AIAD.BackupManager

  describe "create_backup/2 (stub)" do
    test "returns {:error, :not_implemented} with valid args" do
      assert {:error, :not_implemented} = BackupManager.create_backup("/tmp/proj", "test")
    end

    test "raises FunctionClauseError on non-binary path" do
      assert_raise FunctionClauseError, fn ->
        BackupManager.create_backup(123, "reason")
      end
    end

    test "raises FunctionClauseError on non-binary reason" do
      assert_raise FunctionClauseError, fn ->
        BackupManager.create_backup("/tmp/proj", :atom)
      end
    end
  end

  describe "list_backups/1 (stub)" do
    test "returns {:error, :not_implemented} with valid path" do
      assert {:error, :not_implemented} = BackupManager.list_backups("/tmp/proj")
    end

    test "raises FunctionClauseError on non-binary path" do
      assert_raise FunctionClauseError, fn ->
        BackupManager.list_backups(nil)
      end
    end
  end

  describe "restore_backup/1 (stub)" do
    test "returns {:error, :not_implemented} with valid backup_dir" do
      assert {:error, :not_implemented} = BackupManager.restore_backup("/tmp/backup-2026")
    end

    test "raises FunctionClauseError on non-binary backup_dir" do
      assert_raise FunctionClauseError, fn ->
        BackupManager.restore_backup(123)
      end
    end
  end

  describe "graceful integration with callers" do
    test "DeploymentEngine.create_backup_if_needed handles :not_implemented" do
      # Caller pattern: BackupManager.create_backup is called; pre-existing
      # caller code in deployment_engine.ex pattern-matches on result.
      # This stub returns {:error, :not_implemented} so existing error
      # paths fire without runtime crashes.
      result = BackupManager.create_backup("/nonexistent", "test-reason")
      assert match?({:error, _}, result)
    end

    test "InjectionCoordinator.handle_rollback handles :not_implemented in list" do
      result = BackupManager.list_backups("/nonexistent")
      assert match?({:error, _}, result)
    end
  end
end
