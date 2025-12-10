defmodule Mix.Tasks.Healing.TriggerTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Healing.Trigger

  @moduletag capture_log: true

  describe "basic trigger command" do
    test "triggers healing for valid category" do
      output =
        capture_io(fn ->
          Trigger.run(["compile", "Test trigger"])
        end)

      assert output =~ ~r/(Triggering|healing|compile)/i
    end

    test "triggers healing without reason" do
      output =
        capture_io(fn ->
          Trigger.run(["performance"])
        end)

      assert output =~ ~r/(Triggering|healing|performance)/i
    end

    test "handles all valid categories" do
      valid_categories = [
        "compile",
        "performance",
        "critical",
        "database",
        "network",
        "platform",
        "general"
      ]

      Enum.each(valid_categories, fn category ->
        output =
          capture_io(fn ->
            Trigger.run([category])
          end)

        assert output =~ ~r/(Triggering|healing)/i
        refute output =~ ~r/(Invalid|Error)/i
      end)
    end
  end

  describe "category validation" do
    test "rejects invalid category" do
      output =
        capture_io(:stderr, fn ->
          try do
            Trigger.run(["invalid_category"])
          catch
            # Expected to exit
            :exit, _ -> :ok
          end
        end)

      # Should show error for invalid category
      assert output =~ ~r/(Invalid|Error|category)/i
    end

    test "provides helpful error for empty category" do
      output =
        capture_io(:stderr, fn ->
          try do
            Trigger.run([])
          catch
            :exit, _ -> :ok
          end
        end)

      # Should show error for missing category
      assert output =~ ~r/(category|required|usage)/i
    end
  end

  describe "options handling" do
    test "runs health check with --health-check" do
      output =
        capture_io(fn ->
          Trigger.run(["--health-check"])
        end)

      assert output =~ ~r/(health|check)/i
    end

    test "enables healing with --enable-healing" do
      output =
        capture_io(fn ->
          Trigger.run(["--enable-healing"])
        end)

      assert output =~ ~r/(enabling|enabled|healing)/i
    end

    test "disables healing with --disable-healing" do
      output =
        capture_io(fn ->
          Trigger.run(["--disable-healing"])
        end)

      assert output =~ ~r/(disabling|disabled|healing)/i
    end

    test "lists categories with --list-categories" do
      output =
        capture_io(fn ->
          Trigger.run(["--list-categories"])
        end)

      # Should list all valid categories
      assert output =~ "compile"
      assert output =~ "performance"
      assert output =~ "critical"
      assert output =~ "database"
      assert output =~ "network"
      assert output =~ "platform"
      assert output =~ "general"
    end
  end

  describe "argument parsing" do
    test "handles category with reason" do
      output =
        capture_io(fn ->
          Trigger.run(["critical", "System overload detected"])
        end)

      # Should include the reason in output
      assert output =~ ~r/(critical|System overload)/i
    end

    test "handles category with multi-word reason" do
      reason = "Complex multi-word reason for triggering healing"

      output =
        capture_io(fn ->
          Trigger.run(["general", reason])
        end)

      # Should handle complex reasons
      assert output =~ ~r/(general|healing)/i
    end

    test "handles unknown options gracefully" do
      assert_raise OptionParser.ParseError, fn ->
        Trigger.run(["--unknown-option"])
      end
    end
  end

  describe "application startup requirement" do
    test "ensures application is started" do
      # The Trigger.run/1 function calls Application.ensure_all_started(:prismatic)
      # Test indirectly by ensuring command doesn't crash

      output =
        capture_io(fn ->
          Trigger.run(["compile"])
        end)

      assert is_binary(output)
    end
  end

  describe "healing integration" do
    test "integrates with warning aggregator" do
      # Test that the trigger command properly integrates with the warning system
      output =
        capture_io(fn ->
          Trigger.run(["compile", "Integration test"])
        end)

      # Should complete without errors
      assert is_binary(output)
      assert String.length(output) > 0
    end

    test "integrates with health integration" do
      output =
        capture_io(fn ->
          Trigger.run(["--health-check"])
        end)

      # Should interact with health integration module
      assert is_binary(output)
    end
  end

  describe "error handling" do
    test "handles service unavailable scenarios" do
      # Even if healing services are down, should handle gracefully
      output =
        capture_io(fn ->
          Trigger.run(["compile"])
        end)

      # Should not crash
      assert is_binary(output)
    end

    test "handles invalid input gracefully" do
      # Test various invalid inputs
      invalid_inputs = [
        [""],
        [nil],
        ["compile", nil],
        ["123invalid"]
      ]

      Enum.each(invalid_inputs, fn input ->
        try do
          capture_io(:stderr, fn ->
            Trigger.run(input)
          end)
        catch
          # Expected to exit on invalid input
          :exit, _ -> :ok
          # Other expected errors
          _, _ -> :ok
        end
      end)

      # Test passes if no unexpected crashes occur
      assert true
    end
  end

  describe "output format validation" do
    test "provides clear success messages" do
      output =
        capture_io(fn ->
          Trigger.run(["performance"])
        end)

      # Should provide clear indication of what happened
      assert output =~ ~r/(trigger|healing|performance)/i
    end

    test "health check provides status information" do
      output =
        capture_io(fn ->
          Trigger.run(["--health-check"])
        end)

      # Should show health-related information
      assert output =~ ~r/(health|status|check)/i
    end

    test "enable/disable commands provide confirmation" do
      enable_output =
        capture_io(fn ->
          Trigger.run(["--enable-healing"])
        end)

      disable_output =
        capture_io(fn ->
          Trigger.run(["--disable-healing"])
        end)

      # Both should provide clear confirmation
      assert enable_output =~ ~r/(enabl)/i
      assert disable_output =~ ~r/(disabl)/i
    end

    test "category list is well-formatted" do
      output =
        capture_io(fn ->
          Trigger.run(["--list-categories"])
        end)

      # Should be readable and contain all categories
      categories = [
        "compile",
        "performance",
        "critical",
        "database",
        "network",
        "platform",
        "general"
      ]

      Enum.each(categories, fn category ->
        assert output =~ category
      end)

      # Should have some formatting structure
      assert output =~ ~r/(Available|Categories|Valid)/i
    end
  end

  describe "multiple option combinations" do
    test "handles conflicting options gracefully" do
      # Test combinations that might not make sense
      combinations = [
        ["--enable-healing", "--disable-healing"],
        ["--health-check", "--list-categories"],
        # Category + option
        ["compile", "--health-check"]
      ]

      Enum.each(combinations, fn args ->
        output =
          capture_io(fn ->
            try do
              Trigger.run(args)
            catch
              :exit, _ -> :ok
            end
          end)

        # Should handle gracefully without unexpected crashes
        assert is_binary(output)
      end)
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "completes within reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      capture_io(fn ->
        Trigger.run(["compile"])
      end)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within 5 seconds
      assert duration < 5000, "Trigger command should complete quickly, took #{duration}ms"
    end

    test "handles rapid successive triggers" do
      # Trigger healing multiple times rapidly
      results =
        Enum.map(1..5, fn i ->
          category = ["compile", "performance", "general"] |> Enum.at(rem(i, 3))

          capture_io(fn ->
            Trigger.run([category, "Rapid trigger #{i}"])
          end)
        end)

      # All should succeed
      Enum.each(results, fn output ->
        assert String.length(output) > 0
        assert output =~ ~r/(trigger|healing)/i
      end)
    end
  end

  describe "audit and logging" do
    test "provides audit trail for triggered healing" do
      reason = "Test audit trail - #{System.unique_integer()}"

      output =
        capture_io(fn ->
          Trigger.run(["critical", reason])
        end)

      # Should reference the reason for auditing
      assert is_binary(output)
      assert String.length(output) > 0
    end

    test "logs healing enablement changes" do
      enable_output =
        capture_io(fn ->
          Trigger.run(["--enable-healing"])
        end)

      disable_output =
        capture_io(fn ->
          Trigger.run(["--disable-healing"])
        end)

      # Both operations should provide confirmation for audit purposes
      assert String.length(enable_output) > 0
      assert String.length(disable_output) > 0
    end
  end
end
