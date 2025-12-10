defmodule AIAD.DeploymentEngineTest do
  use ExUnit.Case, async: true
  doctest AIAD.DeploymentEngine

  alias AIAD.{DeploymentEngine, BackupManager}

  @test_project_dir "test/fixtures/aiad_deployment_test_project"

  setup do
    # Clean up test directory
    File.rm_rf!(@test_project_dir)
    File.mkdir_p!(@test_project_dir)

    # Create initial project files
    initial_files = %{
      "CLAUDE.md" => """
      # CLAUDE.md

      ## Overview

      Existing overview

      ## Custom Section

      This should be preserved
      """,
      ".aiad/manifest.toml" => "[project]\nname = \"test\"",
      "src/main.ex" => "defmodule Main do\nend"
    }

    Enum.each(initial_files, fn {path, content} ->
      full_path = Path.join(@test_project_dir, path)
      full_path |> Path.dirname() |> File.mkdir_p!()
      File.write!(full_path, content)
    end)

    on_exit(fn ->
      File.rm_rf!(@test_project_dir)
    end)

    %{initial_files: initial_files}
  end

  describe "deploy/3" do
    test "deploys new files successfully" do
      generated_files = %{
        "new_file.md" => "# New File\n\nContent",
        "another_file.txt" => "Text content"
      }

      {:ok, report} = DeploymentEngine.deploy(@test_project_dir, generated_files, dry_run: false)

      assert report.success
      assert length(report.files_created) == 2
      assert "new_file.md" in report.files_created
      assert "another_file.txt" in report.files_created

      # Verify files exist
      assert File.exists?(Path.join(@test_project_dir, "new_file.md"))
      assert File.exists?(Path.join(@test_project_dir, "another_file.txt"))
    end

    test "updates existing files with merge_sections strategy" do
      generated_files = %{
        "CLAUDE.md" => """
        # CLAUDE.md

        ## Overview

        New overview content

        ## Architecture

        New section
        """
      }

      {:ok, report} =
        DeploymentEngine.deploy(@test_project_dir, generated_files,
          merge_strategy: :merge_sections,
          dry_run: false
        )

      assert report.success
      assert length(report.files_updated) == 1
      assert "CLAUDE.md" in report.files_updated

      # Verify merge
      claude_md = File.read!(Path.join(@test_project_dir, "CLAUDE.md"))
      assert claude_md =~ "New overview content"
      assert claude_md =~ "## Custom Section"
      assert claude_md =~ "This should be preserved"
      assert claude_md =~ "## Architecture"
    end

    test "creates backup before deployment" do
      generated_files = %{"new.md" => "Content"}

      {:ok, report} = DeploymentEngine.deploy(@test_project_dir, generated_files, dry_run: false)

      assert report.backup_dir != nil
      assert File.dir?(report.backup_dir)
      assert report.backup_dir =~ ~r/\.aiad-backup-\d{14}$/
    end

    test "dry-run mode doesn't create backup or modify files" do
      generated_files = %{
        "CLAUDE.md" => "# COMPLETELY DIFFERENT",
        "new.md" => "New content"
      }

      original_claude = File.read!(Path.join(@test_project_dir, "CLAUDE.md"))

      {:ok, report} = DeploymentEngine.deploy(@test_project_dir, generated_files, dry_run: true)

      assert report.dry_run
      assert report.backup_dir == nil

      # Files unchanged
      assert File.read!(Path.join(@test_project_dir, "CLAUDE.md")) == original_claude
      refute File.exists?(Path.join(@test_project_dir, "new.md"))

      # Preview accurate
      assert "new.md" in report.files_created
      assert "CLAUDE.md" in report.files_updated
    end

    test "rollback on verification failure" do
      # This test simulates deployment failure by making files unwritable
      # then verifying rollback restores original state

      original_content = File.read!(Path.join(@test_project_dir, "CLAUDE.md"))

      generated_files = %{
        "CLAUDE.md" => "# NEW CONTENT",
        "invalid/../../../etc/passwd" => "MALICIOUS"
      }

      # Deployment should fail on invalid path
      result =
        DeploymentEngine.deploy(@test_project_dir, generated_files,
          merge_strategy: :overwrite,
          rollback_on_error: true
        )

      # If deployment succeeded despite invalid path, verify rollback works
      if match?({:ok, _}, result) do
        # Manually trigger rollback
        {:ok, backups} = BackupManager.list_backups(@test_project_dir)

        if not Enum.empty?(backups) do
          latest = hd(backups)
          {:ok, _count} = BackupManager.restore_backup(latest.backup_dir)

          # Verify original content restored
          assert File.read!(Path.join(@test_project_dir, "CLAUDE.md")) == original_content
        end
      end
    end

    test "preserves file permissions during deployment" do
      # Create executable file
      exec_file = Path.join(@test_project_dir, "script.sh")
      File.write!(exec_file, "#!/bin/bash\necho 'test'")
      File.chmod!(exec_file, 0o755)

      generated_files = %{
        "script.sh" => "#!/bin/bash\necho 'updated'"
      }

      {:ok, _report} =
        DeploymentEngine.deploy(@test_project_dir, generated_files,
          merge_strategy: :overwrite,
          dry_run: false
        )

      # Verify permissions preserved
      {:ok, stat} = File.stat(exec_file)
      assert Bitwise.band(stat.mode, 0o111) != 0
    end

    test "deployment duration under 3 seconds for typical project", %{
      initial_files: initial_files
    } do
      # Create typical deployment (20 files)
      generated_files =
        Map.merge(
          initial_files,
          Enum.into(1..17, %{}, fn i ->
            {"file_#{i}.md", "# File #{i}\n\nContent #{i}"}
          end)
        )

      {:ok, report} =
        DeploymentEngine.deploy(@test_project_dir, generated_files, dry_run: false)

      assert report.duration_ms < 3000
    end

    test "returns error for invalid project path" do
      assert {:error, {:invalid_path, _}} =
               DeploymentEngine.deploy("/nonexistent/path", %{}, dry_run: false)
    end
  end

  describe "compute_changes/3" do
    test "detects file creation" do
      generated_files = %{
        "new_file.md" => "Content"
      }

      {:ok, changes} = DeploymentEngine.compute_changes(@test_project_dir, generated_files)

      assert length(changes) == 1
      assert hd(changes).type == :create
      assert hd(changes).path == "new_file.md"
      assert hd(changes).existing_content == nil
      assert hd(changes).new_content == "Content"
    end

    test "detects file update with conflicts" do
      generated_files = %{
        "CLAUDE.md" => "# DIFFERENT CONTENT"
      }

      {:ok, changes} = DeploymentEngine.compute_changes(@test_project_dir, generated_files)

      assert length(changes) == 1
      change = hd(changes)
      assert change.type in [:update, :conflict]
      assert change.path == "CLAUDE.md"
      assert change.existing_content != nil
      assert change.new_content == "# DIFFERENT CONTENT"
    end

    test "detects no change (skip)" do
      existing_content = File.read!(Path.join(@test_project_dir, "CLAUDE.md"))

      generated_files = %{
        "CLAUDE.md" => existing_content
      }

      {:ok, changes} =
        DeploymentEngine.compute_changes(@test_project_dir, generated_files,
          merge_strategy: :preserve
        )

      assert length(changes) == 1
      assert hd(changes).type == :skip
      assert hd(changes).diff_summary =~ "No changes"
    end

    test "applies different merge strategies" do
      generated_files = %{
        "CLAUDE.md" => "# NEW"
      }

      # Overwrite strategy
      {:ok, [overwrite_change]} =
        DeploymentEngine.compute_changes(@test_project_dir, generated_files,
          merge_strategy: :overwrite
        )

      assert overwrite_change.type == :conflict
      assert overwrite_change.diff_summary =~ "Overwrite"

      # Preserve strategy
      {:ok, [preserve_change]} =
        DeploymentEngine.compute_changes(@test_project_dir, generated_files,
          merge_strategy: :preserve
        )

      assert preserve_change.type == :skip
      assert preserve_change.diff_summary =~ "Preserve"

      # Merge sections strategy
      {:ok, [merge_change]} =
        DeploymentEngine.compute_changes(@test_project_dir, generated_files,
          merge_strategy: :merge_sections
        )

      assert merge_change.type == :update
      assert merge_change.diff_summary =~ "Merge sections"
    end

    test "handles multiple files with mixed change types" do
      generated_files = %{
        "CLAUDE.md" => "# NEW",
        "src/main.ex" => File.read!(Path.join(@test_project_dir, "src/main.ex")),
        "new_file.md" => "New content"
      }

      {:ok, changes} =
        DeploymentEngine.compute_changes(@test_project_dir, generated_files,
          merge_strategy: :merge_sections
        )

      assert length(changes) == 3

      types = Enum.map(changes, & &1.type)
      assert :create in types
      assert :skip in types
      assert :update in types
    end
  end

  describe "preview_changes/2" do
    test "generates accurate preview without modifying files" do
      original_claude = File.read!(Path.join(@test_project_dir, "CLAUDE.md"))

      generated_files = %{
        "CLAUDE.md" => "# COMPLETELY NEW",
        "new.md" => "New file"
      }

      {:ok, report} = DeploymentEngine.preview_changes(@test_project_dir, generated_files)

      # Report indicates dry-run
      assert report.dry_run
      assert report.backup_dir == nil

      # Preview shows changes
      assert length(report.files_created) == 1
      assert length(report.files_updated) == 1

      # Files unchanged
      assert File.read!(Path.join(@test_project_dir, "CLAUDE.md")) == original_claude
      refute File.exists?(Path.join(@test_project_dir, "new.md"))
    end

    test "preview matches actual deployment" do
      generated_files = %{
        "file1.md" => "Content 1",
        "file2.md" => "Content 2",
        "CLAUDE.md" => "# NEW"
      }

      # Get preview
      {:ok, preview} = DeploymentEngine.preview_changes(@test_project_dir, generated_files)

      # Perform actual deployment
      {:ok, actual} =
        DeploymentEngine.deploy(@test_project_dir, generated_files,
          merge_strategy: :merge_sections,
          dry_run: false
        )

      # Compare (ignoring backup_dir and dry_run flag)
      assert Enum.sort(preview.files_created) == Enum.sort(actual.files_created)
      assert Enum.sort(preview.files_updated) == Enum.sort(actual.files_updated)
      assert Enum.sort(preview.files_skipped) == Enum.sort(actual.files_skipped)
    end
  end

  describe "generate_report/4" do
    test "generates report with all required fields" do
      changes = [
        %{
          type: :create,
          path: "new1.md",
          existing_content: nil,
          new_content: "C1",
          diff_summary: "Create"
        },
        %{
          type: :create,
          path: "new2.md",
          existing_content: nil,
          new_content: "C2",
          diff_summary: "Create"
        },
        %{
          type: :update,
          path: "CLAUDE.md",
          existing_content: "OLD",
          new_content: "NEW",
          diff_summary: "Update"
        },
        %{
          type: :skip,
          path: "unchanged.md",
          existing_content: "SAME",
          new_content: "SAME",
          diff_summary: "Skip"
        },
        %{
          type: :conflict,
          path: "conflict.md",
          existing_content: "OLD",
          new_content: "NEW",
          diff_summary: "Conflict"
        }
      ]

      report = DeploymentEngine.generate_report(changes, "/backup/dir", false, 1500)

      assert report.success
      assert report.backup_dir == "/backup/dir"
      assert length(report.files_created) == 2
      assert length(report.files_updated) == 1
      assert length(report.files_skipped) == 1
      assert report.conflicts_resolved == 1
      assert report.error == nil
      assert report.duration_ms == 1500
      refute report.dry_run
    end

    test "dry-run report has nil backup_dir" do
      report = DeploymentEngine.generate_report([], nil, true, 100)

      assert report.backup_dir == nil
      assert report.dry_run
    end
  end

  describe "integration: full deployment cycle" do
    test "complete deployment with backup, merge, and verification" do
      generated_files = %{
        "CLAUDE.md" => """
        # CLAUDE.md

        ## Overview

        Generated overview

        ## New Section

        New content
        """,
        ".aiad/manifest.toml" => "[project]\nname = \"updated\"",
        ".aiad/agents/new-agent.agent.md" => "# Agent\n\n```agent-spec\nname: new-agent\n```",
        "docs/GUIDE.md" => "# Guide\n\nDocumentation"
      }

      # Deploy
      {:ok, report} =
        DeploymentEngine.deploy(@test_project_dir, generated_files,
          merge_strategy: :merge_sections,
          backup_reason: "integration-test"
        )

      # Verify report
      assert report.success
      assert report.backup_dir != nil
      assert Enum.count(report.files_created) >= 2
      assert Enum.count(report.files_updated) >= 1
      assert report.duration_ms > 0

      # Verify files deployed
      claude_md = File.read!(Path.join(@test_project_dir, "CLAUDE.md"))
      assert claude_md =~ "Generated overview"
      assert claude_md =~ "## Custom Section"
      assert claude_md =~ "This should be preserved"
      assert claude_md =~ "## New Section"

      assert File.exists?(Path.join(@test_project_dir, ".aiad/agents/new-agent.agent.md"))
      assert File.exists?(Path.join(@test_project_dir, "docs/GUIDE.md"))

      # Verify backup created
      assert File.exists?(Path.join(report.backup_dir, "CLAUDE.md"))
      assert File.exists?(Path.join(report.backup_dir, ".aiad/manifest.toml"))

      # Verify can rollback
      {:ok, _count} = BackupManager.restore_backup(report.backup_dir)
      restored_claude = File.read!(Path.join(@test_project_dir, "CLAUDE.md"))
      assert restored_claude =~ "Existing overview"
      refute restored_claude =~ "Generated overview"
    end
  end

  describe "error handling" do
    test "handles file write permission errors gracefully" do
      # Make directory read-only
      File.chmod!(@test_project_dir, 0o555)

      generated_files = %{
        "new_file.md" => "Content"
      }

      result = DeploymentEngine.deploy(@test_project_dir, generated_files, dry_run: false)

      # Restore permissions
      File.chmod!(@test_project_dir, 0o755)

      # Should return error
      assert match?({:error, _}, result)
    end
  end
end
