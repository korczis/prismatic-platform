defmodule AIAD.InjectionCoordinatorIntegrationTest do
  use ExUnit.Case, async: false

  alias AIAD.InjectionCoordinator

  @moduletag :integration
  @moduletag timeout: 60_000

  describe "inject/2 - end-to-end integration (no database)" do
    setup do
      # Create temp directory for test project
      tmp_dir = System.tmp_dir!() |> Path.join("aiad-test-#{:rand.uniform(999_999)}")
      File.mkdir_p!(tmp_dir)

      on_exit(fn ->
        File.rm_rf!(tmp_dir)
      end)

      {:ok, tmp_dir: tmp_dir}
    end

    test "dry-run injection works end-to-end", %{tmp_dir: tmp_dir} do
      # Create minimal Node.js project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Run dry-run injection
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)

      # Verify report structure
      assert report.success == true
      assert report.dry_run == true
      assert is_map(report.analysis)
      assert is_map(report.selection)
      assert is_map(report.deployment)
      assert report.error == nil

      # Verify no files were created (dry-run)
      refute File.exists?(Path.join(tmp_dir, "CLAUDE.md"))
      refute File.exists?(Path.join(tmp_dir, ".aiad/manifest.toml"))
    end

    test "format_report produces readable output", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Run injection
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)

      # Format report
      formatted = InjectionCoordinator.format_report(report)

      # Verify output
      assert is_binary(formatted)
      assert String.contains?(formatted, "AIAD KNOWLEDGE TRANSFER")
      assert String.contains?(formatted, "Project Analysis")
      assert String.contains?(formatted, "Components Selected")
      assert String.length(formatted) > 500
    end

    test "progress callback receives all stages", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Track progress
      test_pid = self()

      progress_fn = fn stage, percentage, _metadata ->
        send(test_pid, {:progress, stage, percentage})
      end

      # Run injection
      assert {:ok, _report} =
               InjectionCoordinator.inject(tmp_dir,
                 dry_run: true,
                 progress: progress_fn
               )

      # Verify progress messages received
      assert_received {:progress, :validation, 100}
      assert_received {:progress, :analysis, 100}
      assert_received {:progress, :selection, 100}
      assert_received {:progress, :complete, 100}
    end

    test "handles different languages correctly", %{tmp_dir: tmp_dir} do
      # Test Python project detection
      python_dir = Path.join(tmp_dir, "python_project")
      File.mkdir_p!(python_dir)
      File.write!(Path.join(python_dir, "requirements.txt"), "django\n")

      assert {:ok, report} = InjectionCoordinator.inject(python_dir, dry_run: true)
      assert report.analysis.language == :python

      # Test Rust project detection
      rust_dir = Path.join(tmp_dir, "rust_project")
      File.mkdir_p!(rust_dir)
      File.write!(Path.join(rust_dir, "Cargo.toml"), "[package]\nname = \"test\"\n")

      assert {:ok, report} = InjectionCoordinator.inject(rust_dir, dry_run: true)
      assert report.analysis.language == :rust
    end

    test "error handling for invalid paths" do
      # Test nonexistent path
      assert {:error, {:validation, reason}} = InjectionCoordinator.inject("/nonexistent/path")
      assert is_binary(reason)
    end

    test "performance is acceptable", %{tmp_dir: tmp_dir} do
      # Create project
      File.mkdir_p!(Path.join(tmp_dir, "src"))
      File.write!(Path.join(tmp_dir, "package.json"), ~s({"name": "test-project"}))

      # Measure execution time
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, report} = InjectionCoordinator.inject(tmp_dir, dry_run: true)
      duration = System.monotonic_time(:millisecond) - start_time

      # Verify performance (< 10s for dry-run)
      assert duration < 10_000
      assert report.total_duration_ms < 10_000
    end
  end
end
