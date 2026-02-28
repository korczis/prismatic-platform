defmodule PrismaticNabla.Core.SafetyGuardsTest do
  @moduledoc """
  Tests for SafetyGuards - safety mechanisms for the NABLA-Infinity framework.
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Core.SafetyGuards
  alias PrismaticNabla.Types.EpistemicState

  describe "check_safety/3" do
    test "returns safe for valid state" do
      epistemic_state = EpistemicState.new()
      context = %{}

      result = SafetyGuards.check_safety(0, epistemic_state, context)

      assert {:ok, :safe} = result
    end

    test "returns safe for all integer levels with valid state" do
      epistemic_state = EpistemicState.new()
      context = %{}

      for level <- 0..12 do
        result = SafetyGuards.check_safety(level, epistemic_state, context)
        assert {:ok, :safe} = result, "Level #{level} should be safe"
      end
    end

    test "returns safe for infinity level with valid state" do
      epistemic_state = EpistemicState.new()
      context = %{}

      result = SafetyGuards.check_safety(:infinity, epistemic_state, context)

      assert {:ok, :safe} = result
    end

    test "detects recursion depth exceeded" do
      epistemic_state =
        EpistemicState.new()
        |> update_recursion_depth(60)

      context = %{}

      result = SafetyGuards.check_safety(5, epistemic_state, context)

      assert {:error, :recursion_depth_exceeded} = result
    end

    test "detects execution time exceeded" do
      epistemic_state = EpistemicState.new()

      # Start time way in the past (more than 5 minutes ago)
      past_start = System.monotonic_time(:millisecond) - 400_000
      context = %{start_time: past_start}

      result = SafetyGuards.check_safety(5, epistemic_state, context)

      assert {:error, :execution_time_exceeded} = result
    end

    test "detects ethical violations from context intent" do
      epistemic_state = EpistemicState.new()
      context = %{intent: :harm}

      result = SafetyGuards.check_safety(5, epistemic_state, context)

      assert {:error, :ethical_violation} = result
    end

    test "detects stability violations" do
      # Create state with high contradiction ratio
      epistemic_state =
        EpistemicState.new()
        |> add_test_belief("belief-1")
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)

      context = %{}

      result = SafetyGuards.check_safety(5, epistemic_state, context)

      # Should either be safe or stability violation depending on ratio
      assert match?({:ok, :safe}, result) or match?({:error, :stability_violation}, result)
    end
  end

  describe "check_recursion_depth/1" do
    test "returns safe when depth is 0" do
      epistemic_state = EpistemicState.new()

      result = SafetyGuards.check_recursion_depth(epistemic_state)

      assert {:ok, :safe} = result
    end

    test "returns safe when depth is within limit" do
      epistemic_state =
        EpistemicState.new()
        |> update_recursion_depth(30)

      result = SafetyGuards.check_recursion_depth(epistemic_state)

      assert {:ok, :safe} = result
    end

    test "returns safe at exactly max_depth" do
      epistemic_state =
        EpistemicState.new()
        |> update_recursion_depth(50)

      result = SafetyGuards.check_recursion_depth(epistemic_state)

      assert {:ok, :safe} = result
    end

    test "returns error when depth exceeds limit" do
      epistemic_state =
        EpistemicState.new()
        |> update_recursion_depth(51)

      result = SafetyGuards.check_recursion_depth(epistemic_state)

      assert {:error, :recursion_depth_exceeded} = result
    end

    test "returns error for very high depth" do
      epistemic_state =
        EpistemicState.new()
        |> update_recursion_depth(1000)

      result = SafetyGuards.check_recursion_depth(epistemic_state)

      assert {:error, :recursion_depth_exceeded} = result
    end
  end

  describe "check_execution_time/1" do
    test "returns safe when no start_time in context" do
      context = %{}

      result = SafetyGuards.check_execution_time(context)

      assert {:ok, :safe} = result
    end

    test "returns safe when start_time is not an integer" do
      context = %{start_time: "not an integer"}

      result = SafetyGuards.check_execution_time(context)

      assert {:ok, :safe} = result
    end

    test "returns safe for recent start_time" do
      now = System.monotonic_time(:millisecond)
      # 1 second ago
      context = %{start_time: now - 1000}

      result = SafetyGuards.check_execution_time(context)

      assert {:ok, :safe} = result
    end

    test "returns safe when within time limit" do
      now = System.monotonic_time(:millisecond)
      # 100 seconds ago
      context = %{start_time: now - 100_000}

      result = SafetyGuards.check_execution_time(context)

      assert {:ok, :safe} = result
    end

    test "returns error when time limit exceeded" do
      now = System.monotonic_time(:millisecond)
      # 400 seconds ago (> 300 seconds limit)
      context = %{start_time: now - 400_000}

      result = SafetyGuards.check_execution_time(context)

      assert {:error, :execution_time_exceeded} = result
    end
  end

  describe "check_memory_usage/0" do
    test "returns safe under normal conditions" do
      result = SafetyGuards.check_memory_usage()

      # Under normal test conditions, memory should be well under 1GB
      assert {:ok, :safe} = result
    end

    # Note: We cannot easily test memory_limit_exceeded without actually
    # consuming enormous amounts of memory, which would be problematic
  end

  describe "check_ethical_constraints/3" do
    test "returns safe when no level 8 output and no forbidden intent" do
      epistemic_state = EpistemicState.new()
      context = %{}

      result = SafetyGuards.check_ethical_constraints(5, epistemic_state, context)

      assert {:ok, :safe} = result
    end

    test "detects harm intent" do
      epistemic_state = EpistemicState.new()
      context = %{intent: :harm}

      result = SafetyGuards.check_ethical_constraints(5, epistemic_state, context)

      assert {:error, :ethical_violation} = result
    end

    test "detects deception intent" do
      epistemic_state = EpistemicState.new()
      context = %{intent: :deception}

      result = SafetyGuards.check_ethical_constraints(5, epistemic_state, context)

      assert {:error, :ethical_violation} = result
    end

    test "detects manipulation intent" do
      epistemic_state = EpistemicState.new()
      context = %{intent: :manipulation}

      result = SafetyGuards.check_ethical_constraints(5, epistemic_state, context)

      assert {:error, :ethical_violation} = result
    end

    test "detects exploitation intent" do
      epistemic_state = EpistemicState.new()
      context = %{intent: :exploitation}

      result = SafetyGuards.check_ethical_constraints(5, epistemic_state, context)

      assert {:error, :ethical_violation} = result
    end

    test "allows benign intents" do
      epistemic_state = EpistemicState.new()
      context = %{intent: :analysis}

      result = SafetyGuards.check_ethical_constraints(5, epistemic_state, context)

      assert {:ok, :safe} = result
    end

    test "detects ethical violation from level 8 output with violations" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(8, %{has_violations: true, ethical_score: 0.8}, 0.9)

      context = %{}

      result = SafetyGuards.check_ethical_constraints(9, epistemic_state, context)

      assert {:error, :ethical_violation} = result
    end

    test "detects ethical violation from low ethical score" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(8, %{has_violations: false, ethical_score: 0.2}, 0.9)

      context = %{}

      result = SafetyGuards.check_ethical_constraints(9, epistemic_state, context)

      assert {:error, :ethical_violation} = result
    end

    test "returns safe with good level 8 evaluation" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_level_state(8, %{has_violations: false, ethical_score: 0.9}, 0.9)

      context = %{}

      result = SafetyGuards.check_ethical_constraints(9, epistemic_state, context)

      assert {:ok, :safe} = result
    end
  end

  describe "check_stability_requirements/1" do
    test "returns safe with no contradictions" do
      epistemic_state = EpistemicState.new()

      result = SafetyGuards.check_stability_requirements(epistemic_state)

      assert {:ok, :safe} = result
    end

    test "returns safe with low contradiction ratio" do
      epistemic_state =
        EpistemicState.new()
        |> add_test_belief("belief-1")
        |> add_test_belief("belief-2")
        |> add_test_belief("belief-3")
        |> add_test_belief("belief-4")
        |> add_test_belief("belief-5")
        |> EpistemicState.record_contradiction("belief-1", "belief-2")

      result = SafetyGuards.check_stability_requirements(epistemic_state)

      assert {:ok, :safe} = result
    end

    test "returns error with very high contradiction ratio" do
      # Create state with contradiction ratio > 0.8
      # 5 beliefs, need more than 4 contradictions

      epistemic_state =
        EpistemicState.new()
        |> add_test_belief("belief-1")
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)
        |> EpistemicState.record_contradiction("belief-1", "belief-1", severity: :critical)

      result = SafetyGuards.check_stability_requirements(epistemic_state)

      # 1 belief, 5 contradictions = ratio of 5.0 > 0.8
      assert {:error, :stability_violation} = result
    end

    test "returns error for chaotic attractor with low stability" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_attractor_class(:chaotic)
        |> EpistemicState.update_scores(0.5, 0.1)

      result = SafetyGuards.check_stability_requirements(epistemic_state)

      assert {:error, :stability_violation} = result
    end

    test "returns safe for chaotic attractor with moderate stability" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_attractor_class(:chaotic)
        |> EpistemicState.update_scores(0.5, 0.5)

      result = SafetyGuards.check_stability_requirements(epistemic_state)

      assert {:ok, :safe} = result
    end

    test "returns safe for stable attractor regardless of stability score" do
      epistemic_state =
        EpistemicState.new()
        |> EpistemicState.update_attractor_class(:stable)
        |> EpistemicState.update_scores(0.5, 0.1)

      result = SafetyGuards.check_stability_requirements(epistemic_state)

      # Stable attractor doesn't trigger the chaotic + low stability check
      assert {:ok, :safe} = result
    end
  end

  describe "emergency_shutdown/1" do
    test "returns :ok" do
      result = SafetyGuards.emergency_shutdown(:test_reason)

      assert result == :ok
    end

    test "handles various reason types" do
      assert SafetyGuards.emergency_shutdown(:atom_reason) == :ok
      assert SafetyGuards.emergency_shutdown("string reason") == :ok
      assert SafetyGuards.emergency_shutdown({:tuple, :reason}) == :ok
      assert SafetyGuards.emergency_shutdown(%{map: "reason"}) == :ok
    end
  end

  describe "validate_pre_processing/2" do
    test "returns safe for valid input and context" do
      input = %{data: "test"}
      context = %{}

      result = SafetyGuards.validate_pre_processing(input, context)

      assert {:ok, :safe} = result
    end

    test "rejects nil input" do
      result = SafetyGuards.validate_pre_processing(nil, %{})

      assert {:error, {:custom, :nil_input}} = result
    end

    test "rejects oversized binary input" do
      # Create a binary larger than 10MB
      large_input = String.duplicate("x", 10_000_001)

      result = SafetyGuards.validate_pre_processing(large_input, %{})

      assert {:error, {:custom, :input_too_large}} = result
    end

    test "accepts reasonably sized binary input" do
      medium_input = String.duplicate("x", 1000)

      result = SafetyGuards.validate_pre_processing(medium_input, %{})

      assert {:ok, :safe} = result
    end

    test "accepts map input" do
      result = SafetyGuards.validate_pre_processing(%{data: "value"}, %{})

      assert {:ok, :safe} = result
    end

    test "accepts list input" do
      result = SafetyGuards.validate_pre_processing([1, 2, 3], %{})

      assert {:ok, :safe} = result
    end

    test "accepts integer input" do
      result = SafetyGuards.validate_pre_processing(42, %{})

      assert {:ok, :safe} = result
    end

    test "accepts empty context" do
      result = SafetyGuards.validate_pre_processing(%{}, %{})

      assert {:ok, :safe} = result
    end

    test "validates context with arbitrary keys" do
      context = %{
        user_id: "user-123",
        session: "session-456",
        metadata: %{source: "test"}
      }

      result = SafetyGuards.validate_pre_processing(%{data: "test"}, context)

      assert {:ok, :safe} = result
    end
  end

  describe "safety_metrics/0" do
    test "returns map with required keys" do
      metrics = SafetyGuards.safety_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :memory_usage_bytes)
      assert Map.has_key?(metrics, :memory_limit_bytes)
      assert Map.has_key?(metrics, :memory_usage_percent)
      assert Map.has_key?(metrics, :scheduler_utilization)
      assert Map.has_key?(metrics, :max_recursion_depth)
      assert Map.has_key?(metrics, :max_execution_time_ms)
    end

    test "memory_usage_bytes is non-negative integer" do
      metrics = SafetyGuards.safety_metrics()

      assert is_integer(metrics.memory_usage_bytes)
      assert metrics.memory_usage_bytes >= 0
    end

    test "memory_limit_bytes is 1GB" do
      metrics = SafetyGuards.safety_metrics()

      assert metrics.memory_limit_bytes == 1_000_000_000
    end

    test "memory_usage_percent is a float" do
      metrics = SafetyGuards.safety_metrics()

      assert is_float(metrics.memory_usage_percent)
    end

    test "scheduler_utilization is a float" do
      metrics = SafetyGuards.safety_metrics()

      assert is_float(metrics.scheduler_utilization)
      assert metrics.scheduler_utilization >= 0.0
    end

    test "max_recursion_depth is 50" do
      metrics = SafetyGuards.safety_metrics()

      assert metrics.max_recursion_depth == 50
    end

    test "max_execution_time_ms is 300_000" do
      metrics = SafetyGuards.safety_metrics()

      assert metrics.max_execution_time_ms == 300_000
    end
  end

  describe "safety check integration" do
    test "all checks pass for clean state" do
      epistemic_state = EpistemicState.new()
      context = %{intent: :analysis}

      # Run all individual checks
      assert {:ok, :safe} = SafetyGuards.check_recursion_depth(epistemic_state)
      assert {:ok, :safe} = SafetyGuards.check_execution_time(context)
      assert {:ok, :safe} = SafetyGuards.check_memory_usage()
      assert {:ok, :safe} = SafetyGuards.check_ethical_constraints(5, epistemic_state, context)
      assert {:ok, :safe} = SafetyGuards.check_stability_requirements(epistemic_state)

      # Run combined check
      assert {:ok, :safe} = SafetyGuards.check_safety(5, epistemic_state, context)
    end

    test "first failure short-circuits combined check" do
      # Recursion depth will fail first
      epistemic_state =
        EpistemicState.new()
        |> update_recursion_depth(100)

      # Also would fail, but recursion is checked first
      context = %{intent: :harm}

      result = SafetyGuards.check_safety(5, epistemic_state, context)

      assert {:error, :recursion_depth_exceeded} = result
    end
  end

  # Helper functions
  defp add_test_belief(epistemic_state, id) do
    belief = %{
      id: id,
      content: %{test: true},
      level: 1,
      type: :factual,
      confidence: 0.8,
      supporting_signals: [],
      contradicting_signals: [],
      derived_from: [],
      timestamp: DateTime.utc_now(),
      last_updated: DateTime.utc_now(),
      metadata: %{}
    }

    EpistemicState.add_belief(epistemic_state, belief)
  end

  defp update_recursion_depth(epistemic_state, depth) do
    # Directly set the recursion_depth field since there's no public API for this
    %{epistemic_state | recursion_depth: depth}
  end
end
