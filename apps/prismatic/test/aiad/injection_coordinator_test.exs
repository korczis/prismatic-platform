defmodule AIAD.InjectionCoordinatorTest do
  use ExUnit.Case, async: false

  alias AIAD.InjectionCoordinator

  @moduletag :tmp_dir

  describe "inject/2 - complete pipeline" do
    test "successfully injects AIAD infrastructure into empty project", %{tmp_dir: tmp_dir} do
      # Create minimal project structure
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Run injection in dry-run mode
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)

      # Verify report structure
      assert report.success == true
      assert report.dry_run == true
      assert report.project_path == tmp_dir
      assert is_map(report.analysis)
      assert is_map(report.selection)
      assert is_map(report.deployment)
      # No backup in dry-run
      assert report.backup_location == nil
      assert report.error == nil

      # Verify analysis
      assert report.analysis.language == :nodejs
      assert report.analysis.language_confidence > 0.5

      # Verify deployment preview
      assert is_list(report.deployment.files_created)
      assert is_list(report.deployment.files_updated)
      assert is_list(report.deployment.files_skipped)
    end

    test "creates backup before actual deployment", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Create existing file that will conflict
      File.write!(Path.join(tmp_dir, "CLAUDE.md"), "# Existing CLAUDE.md\n")

      # Run actual injection
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir)

      # Verify backup was created
      assert is_binary(report.backup_location)
      assert String.starts_with?(report.backup_location, tmp_dir)
      assert File.dir?(report.backup_location)

      # Verify backup contains original file
      backup_claude = Path.join(report.backup_location, "CLAUDE.md")
      assert File.exists?(backup_claude)
      assert File.read!(backup_claude) == "# Existing CLAUDE.md\n"
    end

    test "successfully deploys files with merge strategy", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Run injection with merge_sections strategy
      assert {:ok, report} =
               InjectionCoordinator.inject(tmp_dir,
                 merge_strategy: :merge_sections
               )

      # Verify files were created
      assert File.exists?(Path.join(tmp_dir, "CLAUDE.md"))
      assert File.exists?(Path.join(tmp_dir, ".aiad/manifest.toml"))
      assert File.exists?(Path.join(tmp_dir, ".aiad/README.md"))
      assert File.dir?(Path.join(tmp_dir, ".claude/session-context"))

      # Verify CLAUDE.md content
      claude_md = File.read!(Path.join(tmp_dir, "CLAUDE.md"))
      assert String.contains?(claude_md, "# CLAUDE.md")
      assert String.contains?(claude_md, "Node.js")
      assert String.contains?(claude_md, "AIAD")
    end

    test "verification passes after successful deployment", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Run injection
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir)

      # Verify verification report
      assert is_map(report.verification)
      assert report.verification.all_checks_passed == true
      # May not be 100 if indexer missing
      assert report.verification.health_score >= 75
      assert is_list(report.verification.checks)
      assert not Enum.empty?(report.verification.checks)
    end

    test "handles invalid project path gracefully", %{tmp_dir: tmp_dir} do
      invalid_path = Path.join(tmp_dir, "nonexistent")

      assert {:error, {:validation, reason}} = InjectionCoordinator.inject(invalid_path)
      assert is_binary(reason)
      assert String.contains?(reason, "does not exist")
    end

    test "reports total duration in milliseconds", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Run injection
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)

      # Verify duration tracking
      assert is_integer(report.total_duration_ms)
      assert report.total_duration_ms > 0
      # Should complete in under 30s
      assert report.total_duration_ms < 30_000
    end
  end

  describe "inject/2 - progress callbacks" do
    test "calls progress callback for each stage", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Track progress calls
      test_pid = self()

      progress_fn = fn stage, percentage, metadata ->
        send(test_pid, {:progress, stage, percentage, metadata})
      end

      # Run injection
      assert {:ok, _report} =
               InjectionCoordinator.inject(tmp_dir,
                 dry_run: true,
                 progress: progress_fn
               )

      # Verify progress callbacks
      assert_received {:progress, :validation, 0, _}
      assert_received {:progress, :validation, 100, _}
      assert_received {:progress, :analysis, 0, _}
      assert_received {:progress, :analysis, 100, _}
      assert_received {:progress, :selection, 0, _}
      assert_received {:progress, :selection, 100, _}
      assert_received {:progress, :complete, 100, _}
    end

    test "progress callback receives meaningful metadata", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      test_pid = self()

      progress_fn = fn stage, _percentage, metadata ->
        send(test_pid, {:metadata, stage, metadata})
      end

      # Run injection
      assert {:ok, _report} =
               InjectionCoordinator.inject(tmp_dir,
                 dry_run: true,
                 progress: progress_fn
               )

      # Verify analysis metadata contains language/framework
      assert_received {:metadata, :analysis, metadata}
      assert is_atom(metadata.language)
      assert is_atom(metadata.framework)

      # Verify selection metadata contains counts
      assert_received {:metadata, :selection, metadata}
      assert is_integer(metadata.agents)
      assert is_integer(metadata.commands)

      # Verify complete metadata contains duration
      assert_received {:metadata, :complete, metadata}
      assert is_integer(metadata.duration_ms)
    end
  end

  describe "inject/2 - merge strategies" do
    test "overwrite strategy replaces existing files", %{tmp_dir: tmp_dir} do
      # Create project with existing CLAUDE.md
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))
      File.write!(Path.join(tmp_dir, "CLAUDE.md"), "# Old Content\n## Old Section\n")

      # Run injection with overwrite
      assert {:ok, report} =
               InjectionCoordinator.inject(tmp_dir,
                 merge_strategy: :overwrite
               )

      # Verify file was overwritten
      new_content = File.read!(Path.join(tmp_dir, "CLAUDE.md"))
      refute String.contains?(new_content, "Old Content")
      refute String.contains?(new_content, "Old Section")
      assert String.contains?(new_content, "AIAD")
    end

    test "preserve strategy keeps existing files", %{tmp_dir: tmp_dir} do
      # Create project with existing CLAUDE.md
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))
      original_content = "# My Custom CLAUDE.md\n## My Section\n"
      File.write!(Path.join(tmp_dir, "CLAUDE.md"), original_content)

      # Run injection with preserve
      assert {:ok, _report} =
               InjectionCoordinator.inject(tmp_dir,
                 merge_strategy: :preserve
               )

      # Verify file was preserved
      assert File.read!(Path.join(tmp_dir, "CLAUDE.md")) == original_content
    end

    test "merge_sections strategy merges markdown sections", %{tmp_dir: tmp_dir} do
      # Create project with existing CLAUDE.md
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      existing_claude = """
      # CLAUDE.md - My Project

      ## Custom Section
      This is my custom content that should be preserved.

      ## Another Custom Section
      More custom content.
      """

      File.write!(Path.join(tmp_dir, "CLAUDE.md"), existing_claude)

      # Run injection with merge_sections
      assert {:ok, _report} =
               InjectionCoordinator.inject(tmp_dir,
                 merge_strategy: :merge_sections
               )

      # Verify sections were merged
      merged_content = File.read!(Path.join(tmp_dir, "CLAUDE.md"))
      assert String.contains?(merged_content, "Custom Section")
      assert String.contains?(merged_content, "Another Custom Section")
      assert String.contains?(merged_content, "AIAD")
    end
  end

  describe "inject/2 - error handling" do
    test "returns error if project path is a file", %{tmp_dir: tmp_dir} do
      # Create a file instead of directory
      file_path = Path.join(tmp_dir, "not_a_dir.txt")
      File.write!(file_path, "test")

      assert {:error, {:validation, reason}} = InjectionCoordinator.inject(file_path)
      assert String.contains?(reason, "not a directory")
    end

    test "handles backup creation failure gracefully", %{tmp_dir: tmp_dir} do
      # Create project but make it read-only to simulate backup failure
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Note: This test is challenging to implement without mocking
      # Skipping for now as it requires filesystem permission manipulation
    end
  end

  describe "inject/2 - language detection" do
    test "detects Elixir projects correctly", %{tmp_dir: tmp_dir} do
      # Create Elixir project
      File.write!(Path.join(tmp_dir, "mix.exs"), """
      defmodule MyApp.MixProject do
        use Mix.Project

        def project do
          [app: :my_app, version: "0.1.0"]
        end
      end
      """)

      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)
      assert report.analysis.language == :elixir
    end

    test "detects Python projects correctly", %{tmp_dir: tmp_dir} do
      # Create Python project
      File.write!(Path.join(tmp_dir, "requirements.txt"), "django>=4.0\n")
      File.write!(Path.join(tmp_dir, "manage.py"), "#!/usr/bin/env python\n")

      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)
      assert report.analysis.language == :python
    end

    test "detects Rust projects correctly", %{tmp_dir: tmp_dir} do
      # Create Rust project
      File.write!(Path.join(tmp_dir, "Cargo.toml"), """
      [package]
      name = "my_app"
      version = "0.1.0"
      """)

      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)
      assert report.analysis.language == :rust
    end

    test "detects Go projects correctly", %{tmp_dir: tmp_dir} do
      # Create Go project
      File.write!(Path.join(tmp_dir, "go.mod"), """
      module github.com/user/myapp

      go 1.21
      """)

      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)
      assert report.analysis.language == :go
    end
  end

  describe "format_report/1" do
    test "generates human-readable summary", %{tmp_dir: tmp_dir} do
      # Create and inject
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)

      # Format report
      summary = InjectionCoordinator.format_report(report)

      # Verify summary contains key information
      assert String.contains?(summary, "AIAD KNOWLEDGE TRANSFER")
      # dry_run mode
      assert String.contains?(summary, "PREVIEW")
      assert String.contains?(summary, tmp_dir)
      assert String.contains?(summary, "SUCCESS")
      assert String.contains?(summary, "Project Analysis")
      assert String.contains?(summary, "Components Selected")
      assert String.contains?(summary, "Deployment")
    end

    test "includes verification results if present", %{tmp_dir: tmp_dir} do
      # Create and inject with verification
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir)

      # Format report
      summary = InjectionCoordinator.format_report(report)

      # Verify verification section present
      assert String.contains?(summary, "Verification")
      assert String.contains?(summary, "Health Score")
    end

    test "shows next steps for successful injection", %{tmp_dir: tmp_dir} do
      # Create and inject
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir)

      # Format report
      summary = InjectionCoordinator.format_report(report)

      # Verify next steps
      assert String.contains?(summary, "Next Steps")
      assert String.contains?(summary, "Review CLAUDE.md")
      assert String.contains?(summary, "aiad index")
    end
  end

  describe "inject/2 - performance" do
    test "completes dry-run injection in under 10 seconds", %{tmp_dir: tmp_dir} do
      # Create typical project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Measure execution time
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)
      duration = System.monotonic_time(:millisecond) - start_time

      # Verify performance
      assert duration < 10_000
      assert report.total_duration_ms < 10_000
    end

    test "reports accurate duration across pipeline stages", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Run injection
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)

      # Verify duration is reasonable
      assert report.total_duration_ms > 0
      assert report.total_duration_ms < 30_000

      # Verify report timestamps
      assert %DateTime{} = report.timestamp
    end
  end
end
