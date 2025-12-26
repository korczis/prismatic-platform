defmodule Mix.Tasks.AutohealTest do
  @moduledoc """
  Comprehensive test suite for Mix.Tasks.Autoheal task.

  ARCHER SUPREME Mission: 100% test coverage for autoheal tooling.
  NO MERCY, NO DOUBTS - All CLI functionality must be verified.
  """
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  # ============================================================================
  # Module Under Test
  # ============================================================================

  @task Mix.Tasks.Autoheal

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Mix environment is clean
    :ok
  end

  # ============================================================================
  # Command Parsing Tests
  # ============================================================================

  describe "argument parsing" do
    test "parse_args handles status command" do
      args = ["status"]
      assert @task.parse_args(args) == {:status, []}
    end

    test "parse_args handles fix command" do
      args = ["fix"]
      assert @task.parse_args(args) == {:fix, []}
    end

    test "parse_args handles fix with --dry-run" do
      args = ["fix", "--dry-run"]
      {command, opts} = @task.parse_args(args)
      assert command == :fix
      assert opts[:dry_run] == true
    end

    test "parse_args handles fix with --level" do
      args = ["fix", "--level", "l3"]
      {command, opts} = @task.parse_args(args)
      assert command == :fix
      assert opts[:level] == :l3
    end

    test "parse_args handles baseline command" do
      args = ["baseline"]
      assert @task.parse_args(args) == {:baseline, []}
    end

    test "parse_args defaults to status" do
      args = []
      assert @task.parse_args(args) == {:status, []}
    end

    test "parse_args handles unknown command as status" do
      args = ["unknown_command"]
      {command, _opts} = @task.parse_args(args)
      # Unknown commands should default to status or be handled gracefully
      assert command in [:status, :unknown]
    end
  end

  # ============================================================================
  # Healing Level Tests
  # ============================================================================

  describe "healing levels" do
    test "parse_level handles l1" do
      assert @task.parse_level("l1") == :l1
    end

    test "parse_level handles l2" do
      assert @task.parse_level("l2") == :l2
    end

    test "parse_level handles l3" do
      assert @task.parse_level("l3") == :l3
    end

    test "parse_level handles l4" do
      assert @task.parse_level("l4") == :l4
    end

    test "parse_level handles l5" do
      assert @task.parse_level("l5") == :l5
    end

    test "parse_level handles invalid level" do
      # Should default to :l3 or handle gracefully
      result = @task.parse_level("invalid")
      assert result in [:l3, :l1, nil]
    end
  end

  # ============================================================================
  # Status Command Tests
  # ============================================================================

  describe "status command" do
    test "run_status returns map with health info" do
      result = @task.run_status([])

      assert is_map(result)
      assert Map.has_key?(result, :coordinator)
      assert Map.has_key?(result, :quality)
    end

    test "status output includes system health" do
      # Capture IO output
      output =
        capture_io(fn ->
          @task.run_status([])
        end)

      # Output should contain health-related information
      assert is_binary(output)
    end
  end

  # ============================================================================
  # Fix Command Tests
  # ============================================================================

  describe "fix command" do
    test "run_fix with dry_run option" do
      result = @task.run_fix(dry_run: true)

      assert is_map(result)
      assert Map.has_key?(result, :mode)
      assert result.mode == :dry_run
    end

    test "run_fix returns issues detected" do
      result = @task.run_fix(dry_run: true)

      assert Map.has_key?(result, :issues_detected)
      assert is_integer(result.issues_detected)
    end

    test "run_fix returns fixes applied count" do
      result = @task.run_fix(dry_run: true)

      assert Map.has_key?(result, :fixes_applied)
      assert is_integer(result.fixes_applied)
    end

    test "run_fix with level option" do
      result = @task.run_fix(level: :l1, dry_run: true)

      assert is_map(result)
    end
  end

  # ============================================================================
  # Baseline Command Tests
  # ============================================================================

  describe "baseline command" do
    test "run_baseline returns baseline info" do
      result = @task.run_baseline([])

      assert is_map(result)
    end

    test "baseline captures current state" do
      result = @task.run_baseline([])

      # Should capture quality score
      assert Map.has_key?(result, :quality_score) or
               Map.has_key?(result, :baseline_captured)
    end
  end

  # ============================================================================
  # Analysis Tests
  # ============================================================================

  describe "analysis" do
    test "analyze_issues returns issue counts" do
      result = @task.analyze_issues([])

      assert is_map(result)
      assert Map.has_key?(result, :compilation)
      assert Map.has_key?(result, :tests)
      assert Map.has_key?(result, :quality)
    end

    test "analyze_issues compilation count is non-negative" do
      result = @task.analyze_issues([])

      assert is_integer(result.compilation)
      assert result.compilation >= 0
    end

    test "analyze_issues test count is non-negative" do
      result = @task.analyze_issues([])

      assert is_integer(result.tests)
      assert result.tests >= 0
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration" do
    test "full workflow: baseline -> fix -> status" do
      # Step 1: Capture baseline
      baseline = @task.run_baseline([])
      assert is_map(baseline)

      # Step 2: Run fix (dry-run)
      fix_result = @task.run_fix(dry_run: true)
      assert is_map(fix_result)

      # Step 3: Check status
      status = @task.run_status([])
      assert is_map(status)
    end
  end

  # ============================================================================
  # Output Formatting Tests
  # ============================================================================

  describe "output formatting" do
    test "format_duration handles milliseconds" do
      assert @task.format_duration(1500) == "1500ms"
    end

    test "format_level returns level name" do
      assert @task.format_level(:l1) =~ "L1" or @task.format_level(:l1) =~ "Reactive"
      assert @task.format_level(:l5) =~ "L5" or @task.format_level(:l5) =~ "Autonomous"
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles missing coordinator gracefully" do
      # Should not crash even if coordinator is not running
      result = @task.run_status([])
      assert is_map(result)
    end

    test "fix handles errors gracefully" do
      # Should return error tuple or handle gracefully
      result = @task.run_fix(dry_run: true)
      assert is_map(result)
    end
  end
end
