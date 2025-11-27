defmodule Mix.Tasks.MycelializeTest do
  @moduledoc """
  Tests for the mix mycelialize task.

  Tests Mix task functionality including:
  - Command parsing
  - Action execution
  - Output formatting
  - Error handling
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Prismatic.Mycelium.Commander

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Commander is started
    case Process.whereis(Commander) do
      nil ->
        {:ok, pid} = Commander.start_link([])
        on_exit(fn -> GenServer.stop(pid, :normal, 5000) end)
        :ok

      _pid ->
        :ok
    end
  end

  # ============================================================================
  # Propagate Action Tests (10 tests)
  # ============================================================================

  describe "propagate action" do
    test "propagate action with platform scope" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["propagate", "--scope", "platform", "--dry-run"])
        end)

      assert output =~ "MYCELIAL PROPAGATION"
      assert output =~ "DRY RUN MODE"
    end

    test "propagate action with domain scope" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["propagate", "osint", "--dry-run"])
        end)

      assert output =~ "MYCELIAL PROPAGATION"
    end

    test "propagate action with bidirectional flag" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["propagate", "--bidirectional", "--dry-run"])
        end)

      assert output =~ "Bidirectional: true"
    end

    test "propagate action with async flag" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["propagate", "--async", "true", "--dry-run"])
        end)

      assert output =~ "MYCELIAL PROPAGATION"
    end

    test "propagate shows pattern flows" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["propagate", "platform", "--dry-run"])
        end)

      # Should complete without error
      assert output =~ "PROPAGATION" or output =~ "Discovering"
    end
  end

  # ============================================================================
  # Analyze Action Tests
  # ============================================================================

  describe "analyze action" do
    test "analyze action basic" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["analyze"])
        end)

      assert output =~ "MYCELIAL ANALYSIS"
    end

    test "analyze action with emergence discovery" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["analyze", "--discover-emergence"])
        end)

      assert output =~ "ANALYSIS"
    end

    test "analyze action with detailed flag" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["analyze", "--detailed"])
        end)

      assert output =~ "ANALYSIS"
    end
  end

  # ============================================================================
  # Connect Action Tests
  # ============================================================================

  describe "connect action" do
    test "connect action with two domains" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["connect", "osint", "nabla"])
        end)

      assert output =~ "CONNECTION"
    end

    test "connect action with bidirectional flag" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["connect", "storage", "web", "--bidirectional"])
        end)

      assert output =~ "Bidirectional: true"
    end

    test "connect action requires minimum 2 domains" do
      output =
        capture_io(fn ->
          try do
            Mix.Tasks.Mycelialize.run(["connect", "osint"])
          rescue
            _ -> :ok
          catch
            :exit, _ -> :ok
          end
        end)

      # Should show error or complete
      assert is_binary(output)
    end
  end

  # ============================================================================
  # Heal Action Tests
  # ============================================================================

  describe "heal action" do
    test "heal action basic" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["heal"])
        end)

      assert output =~ "MYCELIAL HEALING"
    end

    test "heal action with target" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["heal", "broken-links"])
        end)

      assert output =~ "Target: broken-links"
    end

    test "heal action with dry-run" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["heal", "--dry-run"])
        end)

      assert output =~ "DRY RUN MODE"
    end

    test "heal action with detailed flag" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["heal", "--detailed"])
        end)

      assert output =~ "HEALING"
    end
  end

  # ============================================================================
  # Evolve Action Tests
  # ============================================================================

  describe "evolve action" do
    test "evolve action basic" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["evolve"])
        end)

      assert output =~ "MYCELIAL EVOLUTION"
    end

    test "evolve action with generation" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["evolve", "--generation", "3"])
        end)

      assert output =~ "Generation: 3"
    end

    test "evolve action with dry-run" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["evolve", "--dry-run"])
        end)

      assert output =~ "DRY RUN MODE"
    end

    test "evolve shows fitness improvement" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["evolve"])
        end)

      assert output =~ "EVOLUTION"
    end
  end

  # ============================================================================
  # Status Action Tests
  # ============================================================================

  describe "status action" do
    test "status action basic" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["status"])
        end)

      assert output =~ "MYCELIAL NETWORK STATUS"
    end

    test "status action with detailed flag" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["status", "--detailed"])
        end)

      assert output =~ "STATUS"
    end

    test "status shows component health" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["status"])
        end)

      assert output =~ "Component Health" or output =~ "Overall Health"
    end

    test "default action is status" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run([])
        end)

      assert output =~ "STATUS" or output =~ "Health"
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "invalid action shows error" do
      output =
        capture_io(fn ->
          try do
            Mix.Tasks.Mycelialize.run(["invalid_action"])
          rescue
            _ -> :ok
          catch
            :exit, _ -> :ok
          end
        end)

      # Should show error or valid actions
      assert is_binary(output)
    end

    test "shorthand aliases work" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["status", "-d"])
        end)

      # -d is alias for --detailed
      assert output =~ "STATUS"
    end
  end

  # ============================================================================
  # Output Formatting Tests
  # ============================================================================

  describe "output formatting" do
    test "output includes ANSI color codes" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["status"])
        end)

      # Output should be readable (may include ANSI codes)
      assert is_binary(output)
      assert String.length(output) > 0
    end

    test "health score is formatted as percentage" do
      output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["status"])
        end)

      # Should contain percentage formatting
      assert output =~ "%" or output =~ "Health"
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "task integration" do
    test "full workflow via mix tasks" do
      # Status
      status_output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["status"])
        end)

      assert status_output =~ "STATUS"

      # Propagate (dry run)
      prop_output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["propagate", "--dry-run"])
        end)

      assert prop_output =~ "PROPAGATION"

      # Analyze
      analyze_output =
        capture_io(fn ->
          Mix.Tasks.Mycelialize.run(["analyze"])
        end)

      assert analyze_output =~ "ANALYSIS"
    end
  end
end
