defmodule AIAD.BackupManagerTest do
  use ExUnit.Case, async: true

  describe "create_backup/2" do
    test "returns {:ok, backup_dir} with placeholder path" do
      assert {:ok, backup_dir} = AIAD.BackupManager.create_backup("/some/path", "test_reason")
      assert is_binary(backup_dir)
      assert String.starts_with?(backup_dir, "/tmp/aiad_stub_backup_")
    end

    test "returns unique placeholder paths across calls" do
      {:ok, dir1} = AIAD.BackupManager.create_backup("/path1", "reason1")
      # Wait briefly so timestamp changes
      Process.sleep(1100)
      {:ok, dir2} = AIAD.BackupManager.create_backup("/path2", "reason2")
      assert dir1 != dir2
    end

    test "accepts any string for project_path and reason" do
      assert {:ok, _} = AIAD.BackupManager.create_backup("", "")
      assert {:ok, _} = AIAD.BackupManager.create_backup("/x", "y")
    end
  end

  describe "restore_backup/1" do
    test "returns {:ok, 0} for any backup_dir" do
      assert {:ok, 0} = AIAD.BackupManager.restore_backup("/some/backup/dir")
    end

    test "accepts any binary as backup_dir" do
      assert {:ok, 0} = AIAD.BackupManager.restore_backup("")
      assert {:ok, 0} = AIAD.BackupManager.restore_backup("/tmp/x")
    end
  end

  describe "list_backups/1" do
    test "returns empty list" do
      assert [] = AIAD.BackupManager.list_backups("/any/path")
    end

    test "accepts any binary as project_path" do
      assert [] = AIAD.BackupManager.list_backups("")
    end
  end

  describe "delete_backup/1" do
    test "returns :ok" do
      assert :ok = AIAD.BackupManager.delete_backup("/any/backup")
    end

    test "accepts any binary as backup_dir" do
      assert :ok = AIAD.BackupManager.delete_backup("")
    end
  end

  describe "stub contract (caller compatibility)" do
    test "create_backup result matches caller pattern {:ok, _}" do
      # InjectionCoordinator pattern: {:ok, backup_dir} = create_backup(path, reason)
      result = AIAD.BackupManager.create_backup("/x", "y")
      assert match?({:ok, _}, result)
    end

    test "restore_backup result matches caller pattern {:ok, _}" do
      # InjectionCoordinator/DeploymentEngine pattern: {:ok, count} <- restore_backup(dir)
      result = AIAD.BackupManager.restore_backup("/x")
      assert match?({:ok, _}, result)
    end
  end
end
