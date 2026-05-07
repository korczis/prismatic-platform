defmodule EvolutionTest.MycelialPropagationTest do
  @moduledoc """
  Comprehensive tests for the Mycelial Propagation system.

  Tests cross-domain pattern propagation and network effects:
  - Pattern discovery and validation
  - Cross-app propagation safety
  - Network effect amplification
  - Propagation metrics and monitoring
  - Rollback and recovery mechanisms
  """

  use ExUnit.Case, async: false

  alias Prismatic.Evolution.PatternLibrary
  alias Prismatic.Mycelium.Propagator

  setup do
    # Start the propagation system
    {:ok, _pid} = Propagator.start_link()
    {:ok, _pid} = PatternLibrary.start_link()

    # Clean state before each test
    Propagator.reset_network()

    :ok
  end

  describe "mycelial network initialization" do
    test "initializes network with all umbrella apps" do
      network = Propagator.get_network_topology()

      assert is_map(network)
      assert Map.has_key?(network, :apps)
      assert Map.has_key?(network, :connections)

      # Should include core apps
      app_names = Map.keys(network.apps)
      assert :prismatic in app_names
      assert :prismatic_web in app_names
      assert :prismatic_core in app_names
    end

    test "maps inter-app dependencies correctly" do
      network = Propagator.get_network_topology()
      connections = network.connections

      # prismatic_web should depend on prismatic
      web_deps = connections[:prismatic_web] || []
      assert :prismatic in web_deps
    end

    test "calculates propagation weights based on usage" do
      weights = Propagator.calculate_propagation_weights()

      assert is_map(weights)
      # Core apps should have higher weights
      assert weights[:prismatic] > weights[:social_vault]
    end
  end

  describe "pattern propagation safety" do
    test "validates safe patterns for propagation" do
      safe_pattern = %{
        type: "syntax-fix",
        risk_level: "low",
        scope: "comment-formatting",
        confidence: 0.95
      }

      assert Propagator.validate_propagation_safety(safe_pattern) == :safe
    end

    test "blocks dangerous patterns from propagation" do
      dangerous_pattern = %{
        type: "business-logic-change",
        risk_level: "high",
        scope: "core-functionality",
        confidence: 0.6
      }

      assert Propagator.validate_propagation_safety(dangerous_pattern) == :blocked
    end

    test "requires review for medium-risk patterns" do
      medium_pattern = %{
        type: "refactoring",
        risk_level: "medium",
        scope: "helper-functions",
        confidence: 0.8
      }

      assert Propagator.validate_propagation_safety(medium_pattern) == :requires_review
    end
  end

  describe "cross-domain propagation" do
    test "propagates comment formatting across all apps" do
      pattern = %{
        type: "comment-fix",
        description: "Add ticket references to TODOs",
        find: ~r/# TODO:/,
        replace: "# TODO(PLAT-001):",
        scope: "comments",
        risk_level: "low"
      }

      # Create test files in multiple apps
      test_files = [
        "apps/prismatic/lib/test_file1.ex",
        "apps/prismatic_web/lib/test_file2.ex",
        "apps/prismatic_core/lib/test_file3.ex"
      ]

      setup_test_files(test_files, "# TODO: Fix this issue\ndefmodule Test do\nend")

      result = Propagator.propagate_pattern(pattern, test_files)

      assert result.success == true
      assert result.files_affected == 3
      assert result.total_changes > 0

      # Verify files were actually changed
      for file <- test_files do
        content = File.read!(file)
        assert String.contains?(content, "TODO(PLAT-001)")
        refute String.contains?(content, "TODO: Fix")
      end

      cleanup_test_files(test_files)
    end

    test "propagates regex fixes across test files" do
      pattern = %{
        type: "regex-fix",
        description: "Fix invalid regex syntax",
        find: ~r/text:\s*\/([^\/]+)\//,
        replace: "text: ~r/\\1/",
        scope: "test-files",
        risk_level: "low"
      }

      test_files = [
        "test/web/invalid_regex_test.ex",
        "test/core/another_regex_test.ex"
      ]

      content_with_invalid_regex = """
      test "validates text format" do
        session
        |> assert_has(css(".delay", text: /\\d+ seconds/))
      end
      """

      setup_test_files(test_files, content_with_invalid_regex)

      result = Propagator.propagate_pattern(pattern, test_files)

      assert result.success == true
      assert result.files_affected == 2

      # Verify regex was fixed
      for file <- test_files do
        content = File.read!(file)
        assert String.contains?(content, "text: ~r/\\d+ seconds/")
        refute String.contains?(content, "text: /\\d+ seconds/")
      end

      cleanup_test_files(test_files)
    end
  end

  describe "network effect amplification" do
    test "measures propagation impact across network" do
      pattern = %{
        type: "style-fix",
        confidence: 0.9,
        estimated_impact: "low"
      }

      # Mock propagation to multiple apps
      apps = [:prismatic, :prismatic_web, :prismatic_core, :prismatic_storage]

      impact = Propagator.calculate_network_impact(pattern, apps)

      assert impact.amplification_factor > 1.0
      assert impact.affected_apps == 4
      assert impact.total_estimated_changes > 0
    end

    test "detects cascade effects in propagation" do
      # A pattern that fixes one issue but enables fixing related issues
      cascade_pattern = %{
        type: "dependency-update",
        enables: ["syntax-modernization", "performance-optimization"],
        confidence: 0.85
      }

      cascade_effects = Propagator.analyze_cascade_potential(cascade_pattern)

      assert cascade_effects.primary_impact > 0
      assert cascade_effects.secondary_effects > 0
      assert cascade_effects.total_amplification > 1.0
    end
  end

  describe "propagation monitoring and metrics" do
    test "tracks propagation success rates" do
      pattern_id = "test-propagation-#{:rand.uniform(1000)}"

      # Simulate successful propagation
      Propagator.record_propagation(pattern_id, %{
        files_affected: 10,
        success_rate: 0.9,
        execution_time_ms: 1500,
        errors: []
      })

      metrics = Propagator.get_propagation_metrics(pattern_id)

      assert metrics.files_affected == 10
      assert metrics.success_rate == 0.9
      assert metrics.execution_time_ms == 1500
      assert metrics.errors == []
    end

    test "aggregates propagation statistics" do
      # Record multiple propagations
      for i <- 1..5 do
        Propagator.record_propagation("batch-test-#{i}", %{
          files_affected: i * 2,
          success_rate: 0.8 + (i * 0.04),  # 0.84 to 1.0
          execution_time_ms: 1000 + (i * 200),
          errors: []
        })
      end

      stats = Propagator.aggregate_propagation_stats("batch-test-")

      assert stats.total_propagations == 5
      assert stats.average_success_rate > 0.9
      assert stats.total_files_affected == 30  # 2+4+6+8+10
      assert stats.average_execution_time > 1000
    end
  end

  describe "rollback and recovery" do
    test "creates rollback point before propagation" do
      pattern = %{type: "test-rollback", description: "Test rollback functionality"}
      test_files = ["test/temp/rollback_test.ex"]

      setup_test_files(test_files, "original content")

      rollback_id = Propagator.create_rollback_point(test_files)

      # Modify files
      File.write!(List.first(test_files), "modified content")

      # Rollback
      result = Propagator.rollback(rollback_id)

      assert result == :ok

      # Verify rollback worked
      content = File.read!(List.first(test_files))
      assert content == "original content"

      cleanup_test_files(test_files)
    end

    test "validates rollback safety" do
      # Mock a rollback with external changes
      rollback_id = "test-rollback-123"

      # Simulate concurrent changes
      Propagator.record_external_change("test/file.ex", DateTime.utc_now())

      safety_check = Propagator.validate_rollback_safety(rollback_id)
      assert safety_check in [:safe, :conflicts_detected, :requires_review]
    end
  end

  describe "integration with quality gates" do
    test "validates propagation results against quality gates" do
      pattern = %{
        type: "quality-improvement",
        expected_outcome: "reduced_warnings"
      }

      test_files = ["test/temp/quality_gate_test.ex"]
      setup_test_files(test_files, "# TODO: incomplete implementation")

      # Mock quality gates check
      pre_propagation_quality = %{warnings: 5, errors: 0}
      post_propagation_quality = %{warnings: 3, errors: 0}

      validation_result = Propagator.validate_quality_improvement(
        pattern,
        pre_propagation_quality,
        post_propagation_quality
      )

      assert validation_result.improvement == true
      assert validation_result.warnings_reduced == 2

      cleanup_test_files(test_files)
    end
  end

  # Helper functions

  defp setup_test_files(file_paths, content) do
    for file_path <- file_paths do
      File.mkdir_p!(Path.dirname(file_path))
      File.write!(file_path, content)
    end
  end

  defp cleanup_test_files(file_paths) do
    for file_path <- file_paths do
      if File.exists?(file_path) do
        File.rm!(file_path)
        # Clean up empty directories
        dir = Path.dirname(file_path)
        if File.dir?(dir) and Enum.empty?(File.ls!(dir)) do
          File.rmdir!(dir)
        end
      end
    end
  end
end
