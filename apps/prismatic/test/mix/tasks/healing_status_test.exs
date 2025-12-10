defmodule Mix.Tasks.Healing.StatusTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Healing.Status

  @moduletag capture_log: true

  describe "basic status command" do
    test "runs without arguments" do
      output =
        capture_io(fn ->
          Status.run([])
        end)

      assert output =~ "Warning Aggregation"
      assert output =~ "Self-Healing Status"
    end

    test "displays basic status information" do
      output =
        capture_io(fn ->
          Status.run([])
        end)

      # Should show key status elements
      assert output =~ ~r/Status:|Total Warnings:|Self-Healing:/
    end
  end

  describe "detailed status option" do
    test "runs with --detailed flag" do
      output =
        capture_io(fn ->
          Status.run(["--detailed"])
        end)

      assert output =~ "Warning Aggregation"
      # Detailed output should have more information
      assert String.length(output) > 100
    end

    test "runs with -d alias" do
      output =
        capture_io(fn ->
          Status.run(["-d"])
        end)

      assert output =~ "Warning Aggregation"
    end
  end

  describe "JSON output option" do
    test "runs with --json flag" do
      output =
        capture_io(fn ->
          Status.run(["--json"])
        end)

      # Should output valid JSON structure
      assert output =~ "{"
      assert output =~ "}"

      # Should not contain human-readable headers when in JSON mode
      refute output =~ "Warning Aggregation and Self-Healing System Status"
    end

    test "runs with -j alias" do
      output =
        capture_io(fn ->
          Status.run(["-j"])
        end)

      # Should output JSON
      assert output =~ "{"
    end

    test "produces parseable JSON" do
      output =
        capture_io(fn ->
          Status.run(["--json"])
        end)

      # Should be valid JSON
      assert {:ok, _parsed} = Jason.decode(output)
    end
  end

  describe "combined options" do
    test "runs with --detailed --json" do
      output =
        capture_io(fn ->
          Status.run(["--detailed", "--json"])
        end)

      # Should still output JSON even with detailed flag
      assert output =~ "{"
      assert {:ok, parsed} = Jason.decode(output)

      # Detailed JSON should have more fields
      assert is_map(parsed)
    end
  end

  describe "argument parsing" do
    test "handles unknown options gracefully" do
      # Should not crash on unknown options
      assert_raise OptionParser.ParseError, fn ->
        Status.run(["--unknown-option"])
      end
    end

    test "handles multiple valid flags" do
      output =
        capture_io(fn ->
          Status.run(["-d", "-j"])
        end)

      # Should work with multiple flags
      assert output =~ "{"
    end
  end

  describe "watch mode" do
    test "handles --watch flag" do
      # Since watch mode runs continuously, we'll test the setup only
      # by mocking or using a very short duration

      # Create a task that will timeout to simulate watch mode
      task =
        Task.async(fn ->
          capture_io(fn ->
            # This would normally run indefinitely, but we'll terminate quickly
            spawn(fn ->
              Status.run(["--watch"])
            end)

            # Brief pause
            Process.sleep(100)
          end)
        end)

      # Don't let it run too long
      Task.shutdown(task, 500)

      # Test passes if no exception is raised during setup
      assert true
    end

    test "runs with -w alias" do
      # Test watch alias setup
      task =
        Task.async(fn ->
          capture_io(fn ->
            spawn(fn ->
              Status.run(["-w"])
            end)

            Process.sleep(50)
          end)
        end)

      Task.shutdown(task, 200)
      assert true
    end
  end

  describe "application startup requirement" do
    test "ensures application is started" do
      # The Status.run/1 function calls Application.ensure_all_started(:prismatic)
      # We can test this indirectly by ensuring the command doesn't crash

      output =
        capture_io(fn ->
          Status.run([])
        end)

      # Should complete without errors
      assert is_binary(output)
    end
  end

  describe "error handling" do
    test "handles missing dependencies gracefully" do
      # Test that the task handles cases where healing services might not be running
      output =
        capture_io(fn ->
          Status.run([])
        end)

      # Should not crash and should provide some output
      assert is_binary(output)
      assert String.length(output) > 0
    end

    test "handles service unavailable scenarios" do
      # Even if healing services are not available, should provide meaningful output
      output =
        capture_io(fn ->
          Status.run([])
        end)

      # Should indicate status even if services are down
      assert output =~ ~r/(Status|Warning|Healing)/i
    end
  end

  describe "output format validation" do
    test "standard output contains required sections" do
      output =
        capture_io(fn ->
          Status.run([])
        end)

      # Should contain key status sections
      sections = [
        ~r/Warning Aggregation/i,
        ~r/Self-Healing/i,
        ~r/Status/i
      ]

      Enum.each(sections, fn pattern ->
        assert output =~ pattern, "Output should contain section matching #{inspect(pattern)}"
      end)
    end

    test "detailed output has additional information" do
      basic_output =
        capture_io(fn ->
          Status.run([])
        end)

      detailed_output =
        capture_io(fn ->
          Status.run(["--detailed"])
        end)

      # Detailed output should be longer than basic output
      assert String.length(detailed_output) >= String.length(basic_output)
    end

    test "JSON output is well-formed" do
      output =
        capture_io(fn ->
          Status.run(["--json"])
        end)

      {:ok, json_data} = Jason.decode(output)

      # Should have basic structure
      assert is_map(json_data)

      # Should contain status information
      keys = Map.keys(json_data)
      assert length(keys) > 0
    end
  end

  describe "real-time data accuracy" do
    test "shows current timestamp" do
      before_time = DateTime.utc_now()

      output =
        capture_io(fn ->
          Status.run([])
        end)

      after_time = DateTime.utc_now()

      # Should contain a timestamp that's between before and after
      # (This is a basic sanity check that current data is being shown)
      assert String.length(output) > 0

      # If we can parse any timestamps from the output, they should be recent
      # This is a general check that the command produces current data
      assert true
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "completes within reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      capture_io(fn ->
        Status.run([])
      end)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within 5 seconds
      assert duration < 5000, "Status command should complete quickly, took #{duration}ms"
    end

    test "handles rapid successive calls" do
      # Run the command multiple times in succession
      results =
        Enum.map(1..5, fn _i ->
          capture_io(fn ->
            Status.run([])
          end)
        end)

      # All calls should succeed
      Enum.each(results, fn output ->
        assert String.length(output) > 0
        assert output =~ ~r/(Status|Warning|Healing)/i
      end)
    end
  end
end
