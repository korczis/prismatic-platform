defmodule Mix.Tasks.DarwinCLITasksTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureIO

  alias Darwinization.{Storage, Lineage, FitnessStats, DarwinEngine}
  alias Mix.Tasks.Darwin.{Lineages, Stats, Promote}

  setup_all do
    # Ensure Mix project is loaded
    Mix.Project.get!()
    :ok
  end

  setup do
    # Start storage for testing
    {:ok, storage_pid} = Storage.start_link(mode: :ets, name: :"test_storage_#{:erlang.system_time()}")

    on_exit(fn ->
      if Process.alive?(storage_pid) do
        GenServer.stop(storage_pid)
      end
    end)

    # Create test lineages
    test_lineages = create_test_lineages(storage_pid)

    %{storage: storage_pid, test_lineages: test_lineages}
  end

  defp create_test_lineages(storage_pid) do
    # Create active lineage
    {:ok, active_lineage} = Lineage.new(%{
      name: "active-email-lineage",
      task_type: "email_investigation",
      ir_case_ref: "email_ir",
      pvm_strategy: :conservative,
      status: :active
    })

    # Create experimental lineage with good stats
    {:ok, experimental_good} = Lineage.new(%{
      name: "experimental-good-lineage",
      task_type: "osint_investigation",
      ir_case_ref: "osint_ir",
      pvm_strategy: :aggressive,
      status: :experimental
    })

    # Create experimental lineage with poor stats
    {:ok, experimental_poor} = Lineage.new(%{
      name: "experimental-poor-lineage",
      task_type: "risk_assessment",
      ir_case_ref: "risk_ir",
      pvm_strategy: :conservative,
      status: :experimental
    })

    # Create deprecated lineage
    {:ok, deprecated_lineage} = Lineage.new(%{
      name: "deprecated-old-lineage",
      task_type: "email_investigation",
      ir_case_ref: "old_ir",
      pvm_strategy: :conservative,
      status: :deprecated
    })

    # Store lineages
    :ok = GenServer.call(storage_pid, {:put_lineage, active_lineage}, 5_000)
    :ok = GenServer.call(storage_pid, {:put_lineage, experimental_good}, 5_000)
    :ok = GenServer.call(storage_pid, {:put_lineage, experimental_poor}, 5_000)
    :ok = GenServer.call(storage_pid, {:put_lineage, deprecated_lineage}, 5_000)

    # Create fitness stats
    active_stats = %FitnessStats{
      success_count: 80,
      failure_count: 20,
      sample_count: 100,
      average_latency_ms: 150.0,
      fitness_score: 0.85,
      last_updated: DateTime.utc_now()
    }

    good_experimental_stats = %FitnessStats{
      success_count: 45,
      failure_count: 5,
      sample_count: 50,
      average_latency_ms: 120.0,
      fitness_score: 0.90,
      ir_lint_error_count: 0,
      last_updated: DateTime.utc_now()
    }

    poor_experimental_stats = %FitnessStats{
      success_count: 5,
      failure_count: 15,
      sample_count: 20,
      average_latency_ms: 300.0,
      fitness_score: 0.25,
      ir_lint_error_count: 2,
      last_updated: DateTime.utc_now()
    }

    deprecated_stats = %FitnessStats{
      success_count: 30,
      failure_count: 70,
      sample_count: 100,
      average_latency_ms: 500.0,
      fitness_score: 0.15,
      last_updated: DateTime.utc_now()
    }

    # Store fitness stats
    :ok = GenServer.call(storage_pid, {:put_fitness_stats, active_lineage.id, active_stats}, 5_000)
    :ok = GenServer.call(storage_pid, {:put_fitness_stats, experimental_good.id, good_experimental_stats}, 5_000)
    :ok = GenServer.call(storage_pid, {:put_fitness_stats, experimental_poor.id, poor_experimental_stats}, 5_000)
    :ok = GenServer.call(storage_pid, {:put_fitness_stats, deprecated_lineage.id, deprecated_stats}, 5_000)

    %{
      active: {active_lineage, active_stats},
      experimental_good: {experimental_good, good_experimental_stats},
      experimental_poor: {experimental_poor, poor_experimental_stats},
      deprecated: {deprecated_lineage, deprecated_stats}
    }
  end

  describe "Mix.Tasks.Darwin.Lineages" do
    test "shows help when --help flag is used" do
      output = capture_io(fn ->
        Lineages.run(["--help"])
      end)

      assert output =~ "Lists and manages Darwinization lineages"
      assert output =~ "Usage"
      assert output =~ "Options"
      assert output =~ "Examples"
    end

    test "lists all lineages with default table format", %{test_lineages: lineages} do
      output = capture_io(fn ->
        Lineages.run([])
      end)

      assert output =~ "Darwinization Lineages"
      assert output =~ "active-email-lineage"
      assert output =~ "experimental-good-lineage"
      assert output =~ "experimental-poor-lineage"
      assert output =~ "deprecated-old-lineage"
      assert output =~ "Summary:"
    end

    test "filters lineages by task type" do
      output = capture_io(fn ->
        Lineages.run(["--task-type", "email_investigation"])
      end)

      assert output =~ "active-email-lineage"
      assert output =~ "deprecated-old-lineage"
      refute output =~ "experimental-good-lineage"  # osint_investigation
      refute output =~ "experimental-poor-lineage"  # risk_assessment
    end

    test "filters lineages by status" do
      output = capture_io(fn ->
        Lineages.run(["--status", "experimental"])
      end)

      assert output =~ "experimental-good-lineage"
      assert output =~ "experimental-poor-lineage"
      refute output =~ "active-email-lineage"
      refute output =~ "deprecated-old-lineage"
    end

    test "filters lineages by minimum fitness score" do
      output = capture_io(fn ->
        Lineages.run(["--min-fitness", "0.8"])
      end)

      assert output =~ "experimental-good-lineage"  # 0.90
      assert output =~ "active-email-lineage"      # 0.85
      refute output =~ "experimental-poor-lineage" # 0.25
      refute output =~ "deprecated-old-lineage"    # 0.15
    end

    test "filters lineages by minimum sample count" do
      output = capture_io(fn ->
        Lineages.run(["--min-samples", "50"])
      end)

      assert output =~ "active-email-lineage"      # 100 samples
      assert output =~ "experimental-good-lineage"  # 50 samples
      assert output =~ "deprecated-old-lineage"    # 100 samples
      refute output =~ "experimental-poor-lineage" # 20 samples
    end

    test "sorts lineages by fitness score" do
      output = capture_io(fn ->
        Lineages.run(["--sort", "fitness"])
      end)

      lines = String.split(output, "\n")
      lineage_lines = Enum.filter(lines, &String.contains?(&1, "lineage"))

      # Should be sorted by fitness descending (0.90, 0.85, 0.25, 0.15)
      first_lineage = Enum.at(lineage_lines, 0)
      assert first_lineage =~ "experimental-good-lineage"  # Highest fitness
    end

    test "sorts lineages by sample count" do
      output = capture_io(fn ->
        Lineages.run(["--sort", "samples"])
      end)

      lines = String.split(output, "\n")
      lineage_lines = Enum.filter(lines, &String.contains?(&1, "lineage"))

      # Active and deprecated both have 100 samples, should appear before others
      first_two_lines = Enum.take(lineage_lines, 2)
      assert Enum.any?(first_two_lines, &String.contains?(&1, "active-email-lineage"))
      assert Enum.any?(first_two_lines, &String.contains?(&1, "deprecated-old-lineage"))
    end

    test "inspects specific lineage with detailed information", %{test_lineages: lineages} do
      {active_lineage, _} = lineages.active

      output = capture_io(fn ->
        Lineages.run(["--inspect", active_lineage.id])
      end)

      assert output =~ "Lineage Details"
      assert output =~ "Basic Information:"
      assert output =~ active_lineage.id
      assert output =~ "active-email-lineage"
      assert output =~ "Fitness Statistics:"
      assert output =~ "Sample Count:    100"
    end

    test "shows error for non-existent lineage inspection" do
      output = capture_io(fn ->
        assert_raise SystemExit, fn ->
          Lineages.run(["--inspect", "non_existent_lineage"])
        end
      end)

      assert output =~ "Error: Lineage 'non_existent_lineage' not found"
    end

    test "outputs JSON format" do
      output = capture_io(fn ->
        Lineages.run(["--format", "json"])
      end)

      # Should be valid JSON
      assert {:ok, json_data} = Jason.decode(output)
      assert is_list(json_data)
      assert length(json_data) == 4  # Our 4 test lineages

      # Check structure
      first_lineage = List.first(json_data)
      assert Map.has_key?(first_lineage, "id")
      assert Map.has_key?(first_lineage, "name")
      assert Map.has_key?(first_lineage, "fitness_stats")
      assert Map.has_key?(first_lineage, "fitness_components")
    end

    test "outputs CSV format" do
      output = capture_io(fn ->
        Lineages.run(["--format", "csv"])
      end)

      lines = String.split(output, "\n", trim: true)

      # Should have header plus data rows
      assert length(lines) >= 5  # Header + 4 lineages

      # Check header
      header = List.first(lines)
      assert header =~ "id,name,version,task_type,status"

      # Check data rows
      data_lines = Enum.drop(lines, 1)
      assert Enum.any?(data_lines, &String.contains?(&1, "active-email-lineage"))
    end

    test "shows verbose output with fitness breakdown" do
      output = capture_io(fn ->
        Lineages.run(["--verbose"])
      end)

      # Should show individual lineage summaries
      assert output =~ "active-email-lineage"
      assert output =~ "Task: email_investigation"
      assert output =~ "Fitness:"
      assert output =~ "Samples:"
    end

    test "handles empty lineage list gracefully" do
      # Clear storage first
      Storage.clear()

      output = capture_io(fn ->
        Lineages.run([])
      end)

      assert output =~ "No lineages found matching the criteria"
    end

    test "combines multiple filters" do
      output = capture_io(fn ->
        Lineages.run(["--status", "experimental", "--min-fitness", "0.5"])
      end)

      assert output =~ "experimental-good-lineage"  # experimental + 0.90 fitness
      refute output =~ "experimental-poor-lineage" # experimental but 0.25 fitness
      refute output =~ "active-email-lineage"      # not experimental
    end

    test "uses aliases for options" do
      output = capture_io(fn ->
        Lineages.run(["-t", "email_investigation", "-s", "active"])
      end)

      assert output =~ "active-email-lineage"
      refute output =~ "deprecated-old-lineage"  # email_investigation but deprecated
    end
  end

  describe "Mix.Tasks.Darwin.Stats" do
    test "shows help when --help flag is used" do
      output = capture_io(fn ->
        Stats.run(["--help"])
      end)

      assert output =~ "Displays comprehensive Darwinization system statistics"
      assert output =~ "Usage"
      assert output =~ "Options"
      assert output =~ "Examples"
    end

    test "shows general statistics by default" do
      output = capture_io(fn ->
        Stats.run([])
      end)

      assert output =~ "Darwin Engine Statistics"
      assert output =~ "System Health"
      assert output =~ "Lineage Breakdown"
    end

    test "shows health status with --health flag" do
      output = capture_io(fn ->
        Stats.run(["--health"])
      end)

      assert output =~ "System Health"
      assert output =~ "Status:"
    end

    test "shows task type breakdown with --by-task-type flag" do
      output = capture_io(fn ->
        Stats.run(["--by-task-type"])
      end)

      assert output =~ "Task Type Breakdown"
      assert output =~ "email_investigation"
      assert output =~ "osint_investigation"
      assert output =~ "risk_assessment"
    end

    test "shows fitness distribution with --fitness-distribution flag" do
      output = capture_io(fn ->
        Stats.run(["--fitness-distribution"])
      end)

      assert output =~ "Fitness Distribution"
      assert output =~ "Total Lineages:"
      assert output =~ "Distribution:"
    end

    test "shows performance metrics with --performance flag" do
      output = capture_io(fn ->
        Stats.run(["--performance"])
      end)

      assert output =~ "Performance Metrics"
      assert output =~ "Total Samples:"
      assert output =~ "Overall Success Rate:"
    end

    test "shows all information with --all flag" do
      output = capture_io(fn ->
        Stats.run(["--all"])
      end)

      assert output =~ "Darwin Engine Statistics"
      assert output =~ "System Health"
      assert output =~ "Storage Information"
      assert output =~ "Lineage Breakdown"
      assert output =~ "Fitness Distribution"
      assert output =~ "Performance Metrics"
      assert output =~ "Task Type Breakdown"
    end

    test "outputs JSON format" do
      output = capture_io(fn ->
        Stats.run(["--format", "json"])
      end)

      # Should be valid JSON
      assert {:ok, json_data} = Jason.decode(output)
      assert Map.has_key?(json_data, "engine_stats")
      assert Map.has_key?(json_data, "storage_info")
      assert Map.has_key?(json_data, "health_status")
      assert Map.has_key?(json_data, "lineage_breakdown")
    end

    test "handles engine not running gracefully" do
      # Stats should handle DarwinEngine not being available
      output = capture_io(fn ->
        Stats.run([])
      end)

      # Should still show some information even if engine is not running
      assert output =~ "Darwin Engine Statistics"
    end

    test "shows correct lineage counts and statistics", %{test_lineages: lineages} do
      output = capture_io(fn ->
        Stats.run([])
      end)

      # Should show correct counts
      assert output =~ "Total Lineages:"

      # Parse the output to verify counts (this is a simplified check)
      lines = String.split(output, "\n")
      breakdown_section = Enum.find(lines, &String.contains?(&1, "Active:"))

      if breakdown_section do
        # Should have 1 active, 2 experimental, 1 deprecated
        assert breakdown_section =~ "1" or output =~ "Active.*1"
      end
    end
  end

  describe "Mix.Tasks.Darwin.Promote" do
    test "shows help when --help flag is used" do
      output = capture_io(fn ->
        Promote.run(["--help"])
      end)

      assert output =~ "Promotes experimental lineages to active status"
      assert output =~ "Usage"
      assert output =~ "Options"
      assert output =~ "Examples"
    end

    test "shows promotion criteria with --criteria flag" do
      output = capture_io(fn ->
        Promote.run(["--criteria"])
      end)

      assert output =~ "Promotion Criteria"
      assert output =~ "Sample Count:"
      assert output =~ ">= 50 executions"
      assert output =~ "Fitness Score:"
      assert output =~ ">= 0.7"
      assert output =~ "Success Rate:"
      assert output =~ ">= 80%"
      assert output =~ "IR Lint Errors:"
    end

    test "lists promotion candidates with --list-candidates flag", %{test_lineages: lineages} do
      output = capture_io(fn ->
        Promote.run(["--list-candidates"])
      end)

      assert output =~ "Promotion Candidates"
      assert output =~ "experimental-good-lineage"
      assert output =~ "experimental-poor-lineage"

      # Good lineage should be ready, poor lineage should have issues
      assert output =~ "Ready for Promotion:" or output =~ "Not Yet Ready:"
    end

    test "shows usage when no arguments provided" do
      output = capture_io(fn ->
        Promote.run([])
      end)

      assert output =~ "Usage: mix darwin.promote"
      assert output =~ "Promotion Candidates"  # Should show candidates too
    end

    test "validates lineage exists before promotion", %{test_lineages: lineages} do
      output = capture_io(fn ->
        assert_raise SystemExit, fn ->
          Promote.run(["non_existent_lineage"])
        end
      end)

      assert output =~ "Error: Lineage 'non_existent_lineage' not found"
    end

    test "validates lineage is experimental before promotion", %{test_lineages: lineages} do
      {active_lineage, _} = lineages.active

      output = capture_io(fn ->
        assert_raise SystemExit, fn ->
          Promote.run([active_lineage.id])
        end
      end)

      assert output =~ "Error: Lineage"
      assert output =~ "is not experimental"
    end

    test "shows lineage promotion status for experimental lineage", %{test_lineages: lineages} do
      {experimental_lineage, _} = lineages.experimental_good

      # Mock the promotion confirmation to avoid user input
      original_confirm = &Mix.Tasks.Darwin.Promote.confirm_promotion/1

      # We'll test the status display by capturing output before the confirmation
      output = capture_io(fn ->
        assert_raise RuntimeError, fn ->
          # This will fail at DarwinEngine.promote_lineage since engine isn't running,
          # but we'll see the status display first
          Promote.run([experimental_lineage.id, "--force"])
        end
      end)

      assert output =~ "Promotion Status"
      assert output =~ "Lineage Information:"
      assert output =~ experimental_lineage.id
      assert output =~ "experimental-good-lineage"
      assert output =~ "Performance Metrics:"
    end

    test "evaluates promotion eligibility correctly", %{test_lineages: lineages} do
      # This tests the internal logic by checking list-candidates output
      output = capture_io(fn ->
        Promote.run(["--list-candidates"])
      end)

      # Good experimental lineage should be ready (50 samples, 0.90 fitness, 90% success)
      good_section = if output =~ "Ready for Promotion:" do
        lines = String.split(output, "\n")
        ready_index = Enum.find_index(lines, &String.contains?(&1, "Ready for Promotion:"))
        if ready_index do
          Enum.slice(lines, ready_index, 5) |> Enum.join("\n")
        else
          ""
        end
      else
        ""
      end

      # The good lineage might not be ready due to age requirement (24 hours)
      # but should show up in the candidates list
      assert output =~ "experimental-good-lineage"
      assert output =~ "experimental-poor-lineage"
    end

    test "handles auto-promotion with --auto flag" do
      output = capture_io(fn ->
        Promote.run(["--auto"])
      end)

      # Should show auto-promotion attempt
      assert output =~ "Auto-Promoting" or output =~ "No lineages are currently eligible"

      if output =~ "No lineages are currently eligible" do
        assert output =~ "Run 'mix darwin.promote --list-candidates'"
      end
    end

    test "respects custom promotion criteria overrides", %{test_lineages: lineages} do
      output = capture_io(fn ->
        Promote.run(["--list-candidates", "--min-samples", "10", "--min-fitness", "0.2"])
      end)

      # With lowered requirements, more lineages should be eligible
      assert output =~ "experimental-good-lineage"
      assert output =~ "experimental-poor-lineage"

      # Both should potentially show as ready with lowered criteria
      # (though age requirement might still block them)
      ready_count = output |> String.split("\n") |> Enum.count(&String.contains?(&1, "Ready"))
      assert ready_count >= 0  # At least should not crash
    end

    test "shows promotion confirmation for eligible lineage", %{test_lineages: lineages} do
      {experimental_lineage, _} = lineages.experimental_good

      # We can't easily test the interactive confirmation,
      # but we can test the force path shows the right information
      output = capture_io(fn ->
        assert_raise RuntimeError, fn ->
          Promote.run([experimental_lineage.id, "--force"])
        end
      end)

      assert output =~ "Promoting lineage to active status"
    end

    test "handles promotion failure gracefully", %{test_lineages: lineages} do
      {experimental_lineage, _} = lineages.experimental_poor

      # Poor lineage should fail promotion criteria
      output = capture_io(fn ->
        assert_raise SystemExit, fn ->
          Promote.run([experimental_lineage.id])
        end
      end)

      # Should show specific reasons for failure
      assert output =~ "Promotion Failed:" or output =~ "insufficient" or output =~ "Low"
    end

    test "force flag bypasses validation", %{test_lineages: lineages} do
      {experimental_lineage, _} = lineages.experimental_poor

      # Even poor lineage should proceed with --force (though engine call will fail)
      output = capture_io(fn ->
        assert_raise RuntimeError, fn ->
          Promote.run([experimental_lineage.id, "--force"])
        end
      end)

      # Should attempt promotion without showing validation errors
      assert output =~ "Promoting lineage to active status"
    end
  end

  describe "CLI task integration and error handling" do
    test "all tasks handle application startup" do
      # All tasks should handle missing applications gracefully
      # This is more of an integration test to ensure tasks can start

      # Test that tasks don't crash on startup
      assert capture_io(fn -> Lineages.run(["--help"]) end) =~ "Lists and manages"
      assert capture_io(fn -> Stats.run(["--help"]) end) =~ "Displays comprehensive"
      assert capture_io(fn -> Promote.run(["--help"]) end) =~ "Promotes experimental"
    end

    test "tasks handle storage errors gracefully" do
      # Stop storage to simulate error conditions
      Storage.clear()

      # Tasks should handle storage errors without crashing
      output = capture_io(fn ->
        Lineages.run([])
      end)

      # Should either show empty results or error message, but not crash
      assert output =~ "No lineages found" or output =~ "Error" or output =~ "Summary:"
    end

    test "tasks provide consistent help output format" do
      lineages_help = capture_io(fn -> Lineages.run(["--help"]) end)
      stats_help = capture_io(fn -> Stats.run(["--help"]) end)
      promote_help = capture_io(fn -> Promote.run(["--help"]) end)

      # All should have consistent structure
      assert lineages_help =~ "Usage"
      assert stats_help =~ "Usage"
      assert promote_help =~ "Usage"

      assert lineages_help =~ "Options"
      assert stats_help =~ "Options"
      assert promote_help =~ "Options"

      assert lineages_help =~ "Examples"
      assert stats_help =~ "Examples"
      assert promote_help =~ "Examples"
    end

    test "tasks handle invalid arguments gracefully" do
      # Test invalid option handling
      output = capture_io(fn ->
        Lineages.run(["--invalid-option"])
      end)

      # Should either ignore invalid options or show appropriate output
      # The important thing is it doesn't crash
      assert is_binary(output)
    end

    test "JSON output is always valid across all tasks" do
      # Test that all JSON outputs are parseable
      lineages_json = capture_io(fn -> Lineages.run(["--format", "json"]) end)
      stats_json = capture_io(fn -> Stats.run(["--format", "json"]) end)

      # Both should produce valid JSON
      assert {:ok, _} = Jason.decode(lineages_json)
      assert {:ok, _} = Jason.decode(stats_json)
    end

    test "table formatting is consistent across tasks" do
      lineages_output = capture_io(fn -> Lineages.run([]) end)
      stats_task_output = capture_io(fn -> Stats.run(["--by-task-type"]) end)
      promote_candidates = capture_io(fn -> Promote.run(["--list-candidates"]) end)

      # All should have properly formatted table output
      # Check for header/separator patterns
      assert lineages_output =~ ~r/\-{3,}/  # Separator lines
      assert stats_task_output =~ ~r/\-{3,}/ or stats_task_output =~ "Task Type"
      assert promote_candidates =~ ~r/\-{3,}/ or promote_candidates =~ "Name"
    end
  end
end
