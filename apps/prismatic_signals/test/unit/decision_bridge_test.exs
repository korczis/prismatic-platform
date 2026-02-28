defmodule PrismaticSignals.DecisionBridgeTest do
  @moduledoc """
  Unit tests for PrismaticSignals.DecisionBridge module.

  Tests decision gating invariants, turbulence thresholds,
  consensus requirements, and integration with DecisionEnvelope.
  """

  use ExUnit.Case, async: false

  alias PrismaticSignals.{DecisionBridge, TestUtils, Factory}

  import PrismaticSignals.Factory

  @moduletag :unit

  setup do
    # Start a clean test context for each test
    context_id = "test_context_#{System.unique_integer([:positive])}"
    {:ok, _pid} = TestUtils.start_test_context(context_id)

    on_exit(fn ->
      TestUtils.stop_test_context(context_id)
    end)

    %{context_id: context_id}
  end

  describe "gate_decision/3" do
    test "allows decisions during low turbulence", %{context_id: context_id} do
      # Simulate low turbulence state
      inject_low_turbulence_state(context_id)

      decision_proposal = %{
        type: :classification,
        confidence: 0.8,
        payload: %{class: :positive},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, decision_proposal)

      assert {:proceed, metadata} = result
      assert metadata.signal_support in [:stable, :confirmed, :insufficient]
      assert metadata.turbulence_level == :low
      assert :turbulence in metadata.gates_passed
    end

    test "defers decisions during high turbulence", %{context_id: context_id} do
      # Simulate high turbulence state
      inject_high_turbulence_state(context_id)

      decision_proposal = %{
        type: :escalation,
        confidence: 0.9,
        payload: %{severity: :high},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, decision_proposal)

      assert {:defer, reason} = result
      assert reason =~ "turbulence"
    end

    test "holds decisions during critical turbulence", %{context_id: context_id} do
      # Simulate critical turbulence state
      inject_critical_turbulence_state(context_id)

      decision_proposal = %{
        type: :classification,
        confidence: 0.7,
        payload: %{class: :negative},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, decision_proposal)

      assert {:hold, reason} = result
      assert reason =~ "Critical turbulence"
    end

    test "requires consensus for major decisions", %{context_id: context_id} do
      # Low turbulence but no consensus signals
      inject_low_turbulence_state(context_id)

      major_decision = %{
        type: :major_decision,
        confidence: 0.85,
        payload: %{action: :critical_action},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, major_decision)

      assert {:defer, reason} = result
      assert reason =~ "consensus"
    end

    test "allows major decisions with sufficient consensus", %{context_id: context_id} do
      # Low turbulence and good consensus
      inject_consensus_state(context_id)

      major_decision = %{
        type: :major_decision,
        confidence: 0.85,
        payload: %{action: :critical_action},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, major_decision)

      assert {:proceed, metadata} = result
      assert :consensus in metadata.gates_passed
      assert metadata.weak_signals_count > 0
    end

    test "enforces cooldown after regime change", %{context_id: context_id} do
      # Inject recent regime change signal
      inject_regime_change_state(context_id)

      decision_proposal = %{
        type: :classification,
        confidence: 0.8,
        payload: %{class: :positive},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, decision_proposal)

      assert {:defer, reason} = result
      assert reason =~ "cooldown"
    end

    test "requires evidence support for high-confidence claims", %{context_id: context_id} do
      # High confidence claim without supporting signals
      inject_quiet_state(context_id)  # No weak signals, low turbulence

      high_confidence_decision = %{
        type: :classification,
        confidence: 0.95,  # Above high_confidence_threshold
        payload: %{class: :positive, certainty: :high},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, high_confidence_decision)

      assert {:defer, reason} = result
      assert reason =~ "evidence"
    end

    test "allows high-confidence claims with signal support", %{context_id: context_id} do
      # High confidence with supporting weak signals
      inject_supporting_signals_state(context_id)

      high_confidence_decision = %{
        type: :classification,
        confidence: 0.95,
        payload: %{class: :positive, certainty: :high},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, high_confidence_decision)

      assert {:proceed, metadata} = result
      assert :evidence in metadata.gates_passed
    end

    test "configurable gating thresholds" do
      context_id = "threshold_test"
      {:ok, _} = TestUtils.start_test_context(context_id)

      inject_medium_turbulence_state(context_id)

      decision_proposal = %{
        type: :classification,
        confidence: 0.8,
        payload: %{class: :positive},
        metadata: %{}
      }

      # Strict threshold should defer
      strict_result = DecisionBridge.gate_decision(context_id, decision_proposal,
        turbulence_threshold: 0.3  # Low threshold
      )
      assert {:defer, _} = strict_result

      # Lenient threshold should proceed
      lenient_result = DecisionBridge.gate_decision(context_id, decision_proposal,
        turbulence_threshold: 0.8  # High threshold
      )
      assert {:proceed, _} = lenient_result

      TestUtils.stop_test_context(context_id)
    end

    test "handles context with no signal data", %{context_id: context_id} do
      # Don't inject any state - test empty context
      decision_proposal = %{
        type: :classification,
        confidence: 0.8,
        payload: %{class: :positive},
        metadata: %{}
      }

      result = DecisionBridge.gate_decision(context_id, decision_proposal)

      # Should proceed with unknown signal support
      assert {:proceed, metadata} = result
      assert metadata.signal_support == :insufficient
      assert metadata.turbulence_level == :unknown
    end

    test "metadata contains comprehensive gating information", %{context_id: context_id} do
      inject_comprehensive_state(context_id)

      decision_proposal = %{
        type: :classification,
        confidence: 0.8,
        payload: %{class: :positive},
        metadata: %{}
      }

      {:proceed, metadata} = DecisionBridge.gate_decision(context_id, decision_proposal)

      # Check metadata structure
      assert is_atom(metadata.signal_support)
      assert metadata.signal_support in [:strong_consensus, :confirmed, :stable, :turbulent, :insufficient]

      assert is_atom(metadata.turbulence_level)
      assert metadata.turbulence_level in [:low, :medium, :high, :critical, :unknown]

      assert is_integer(metadata.weak_signals_count)
      assert metadata.weak_signals_count >= 0

      assert is_list(metadata.gates_passed)
      assert :turbulence in metadata.gates_passed

      assert is_map(metadata.gating_metadata)
      assert Map.has_key?(metadata.gating_metadata, :turbulence)
    end
  end

  describe "create_decision_metadata/1" do
    test "creates structured metadata for decision envelope", %{context_id: context_id} do
      inject_comprehensive_state(context_id)

      metadata = DecisionBridge.create_decision_metadata(context_id)

      assert %{
               signal_context_id: ^context_id,
               turbulence_snapshot: turbulence,
               weak_signals_snapshot: weak_signals,
               signal_timestamp: timestamp,
               signal_version: version
             } = metadata

      assert is_map(turbulence) or is_nil(turbulence)
      assert is_list(weak_signals)
      assert %DateTime{} = timestamp
      assert is_binary(version)
    end

    test "serializes weak signals correctly", %{context_id: context_id} do
      inject_consensus_state(context_id)

      metadata = DecisionBridge.create_decision_metadata(context_id)

      # Check weak signal serialization
      Enum.each(metadata.weak_signals_snapshot, fn signal ->
        assert is_atom(signal.channel_id)
        assert is_number(signal.t0)
        assert is_number(signal.t1)
        assert is_float(signal.strength)
        assert is_list(signal.scales)
        assert is_map(signal.evidence_summary)
        assert is_binary(signal.detected_at)  # ISO8601 string

        # Check evidence summary structure
        evidence = signal.evidence_summary
        assert is_integer(evidence.peaks)
        assert is_float(evidence.consensus)
        assert is_float(evidence.persistence)
      end)
    end

    test "handles empty context gracefully" do
      empty_context = "empty_context"
      {:ok, _} = TestUtils.start_test_context(empty_context)

      metadata = DecisionBridge.create_decision_metadata(empty_context)

      assert metadata.signal_context_id == empty_context
      assert metadata.turbulence_snapshot == nil
      assert metadata.weak_signals_snapshot == []
      assert %DateTime{} = metadata.signal_timestamp

      TestUtils.stop_test_context(empty_context)
    end
  end

  describe "in_cooldown?/2" do
    test "detects recent regime change signals", %{context_id: context_id} do
      # Inject recent high-strength regime change
      inject_regime_change_state(context_id)

      assert DecisionBridge.in_cooldown?(context_id, 60_000)
    end

    test "allows decisions after cooldown period", %{context_id: context_id} do
      # Inject old regime change (outside cooldown window)
      inject_old_regime_change_state(context_id)

      refute DecisionBridge.in_cooldown?(context_id, 5_000)  # Short cooldown
    end

    test "ignores weak signals for cooldown", %{context_id: context_id} do
      # Inject weak signals that shouldn't trigger cooldown
      inject_weak_signals_state(context_id)

      refute DecisionBridge.in_cooldown?(context_id, 60_000)
    end

    test "configurable cooldown window" do
      context_id = "cooldown_test"
      {:ok, _} = TestUtils.start_test_context(context_id)

      inject_regime_change_state(context_id)

      # Short window should not be in cooldown
      refute DecisionBridge.in_cooldown?(context_id, 100)

      # Long window should be in cooldown
      assert DecisionBridge.in_cooldown?(context_id, 60_000)

      TestUtils.stop_test_context(context_id)
    end

    test "returns false for unknown context" do
      unknown_context = "unknown_#{System.unique_integer()}"

      refute DecisionBridge.in_cooldown?(unknown_context, 60_000)
    end
  end

  # ============================================================================
  # Test Helper Functions
  # ============================================================================

  defp inject_low_turbulence_state(context_id) do
    # Simulate low turbulence by injecting calm signal data
    Enum.each(1..10, fn i ->
      PrismaticSignals.ingest(context_id, :confidence, timestamp_ms() + i * 100, 0.8 + :rand.uniform() * 0.1)
    end)

    TestUtils.wait_for_async(200)
  end

  defp inject_high_turbulence_state(context_id) do
    # Simulate high turbulence with volatile signal data
    Enum.each(1..20, fn i ->
      volatile_value = if rem(i, 3) == 0, do: 0.9, else: 0.3
      PrismaticSignals.ingest(context_id, :confidence, timestamp_ms() + i * 50, volatile_value)
    end)

    TestUtils.wait_for_async(300)
  end

  defp inject_critical_turbulence_state(context_id) do
    # Simulate critical turbulence with chaotic signal pattern
    Enum.each(1..30, fn i ->
      chaotic_value = :rand.uniform()  # Completely random
      PrismaticSignals.ingest(context_id, :confidence, timestamp_ms() + i * 30, chaotic_value)
      PrismaticSignals.ingest(context_id, :uncertainty, timestamp_ms() + i * 30, 1.0 - chaotic_value)
    end)

    TestUtils.wait_for_async(400)
  end

  defp inject_medium_turbulence_state(context_id) do
    # Simulate medium turbulence
    Enum.each(1..15, fn i ->
      medium_value = 0.5 + (:rand.uniform() - 0.5) * 0.6  # Moderate variation
      PrismaticSignals.ingest(context_id, :confidence, timestamp_ms() + i * 75, medium_value)
    end)

    TestUtils.wait_for_async(250)
  end

  defp inject_consensus_state(context_id) do
    # Inject pattern that should produce consensus across multiple scales
    base_time = timestamp_ms()

    # Step pattern in confidence
    Enum.each(1..20, fn i ->
      value = if i <= 10, do: 0.3, else: 0.8  # Clear step
      PrismaticSignals.ingest(context_id, :confidence, base_time + i * 100, value)
    end)

    # Complementary pattern in uncertainty
    Enum.each(1..20, fn i ->
      value = if i <= 10, do: 0.6, else: 0.2  # Inverse step
      PrismaticSignals.ingest(context_id, :uncertainty, base_time + i * 100, value)
    end)

    TestUtils.wait_for_async(300)
  end

  defp inject_regime_change_state(context_id) do
    # Inject recent strong signals that indicate regime change
    base_time = timestamp_ms()

    # Strong change pattern
    Enum.each(1..25, fn i ->
      value = cond do
        i <= 8 -> 0.2
        i <= 12 -> 0.9  # Sharp transition
        true -> 0.7
      end

      PrismaticSignals.ingest(context_id, :confidence, base_time + i * 80, value)
    end)

    TestUtils.wait_for_async(350)
  end

  defp inject_old_regime_change_state(context_id) do
    # Inject old regime change (outside typical cooldown window)
    old_time = timestamp_ms() - 120_000  # 2 minutes ago

    Enum.each(1..15, fn i ->
      value = if i <= 7, do: 0.2, else: 0.8  # Step pattern
      PrismaticSignals.ingest(context_id, :confidence, old_time + i * 100, value)
    end)

    TestUtils.wait_for_async(200)
  end

  defp inject_quiet_state(context_id) do
    # Inject minimal, stable signal data (low turbulence, no events)
    base_time = timestamp_ms()

    Enum.each(1..10, fn i ->
      stable_value = 0.5 + (:rand.uniform() - 0.5) * 0.02  # Very low variance
      PrismaticSignals.ingest(context_id, :confidence, base_time + i * 200, stable_value)
    end)

    TestUtils.wait_for_async(200)
  end

  defp inject_supporting_signals_state(context_id) do
    inject_low_turbulence_state(context_id)
    inject_consensus_state(context_id)
    TestUtils.wait_for_async(100)
  end

  defp inject_weak_signals_state(context_id) do
    # Inject signals that are detectable but not strong enough for cooldown
    base_time = timestamp_ms()

    Enum.each(1..20, fn i ->
      # Gentle variation - detectable but not regime-changing
      value = 0.6 + (:rand.uniform() - 0.5) * 0.2
      PrismaticSignals.ingest(context_id, :confidence, base_time + i * 100, value)
    end)

    TestUtils.wait_for_async(300)
  end

  defp inject_comprehensive_state(context_id) do
    # Inject a mix of low turbulence and some weak signals
    inject_low_turbulence_state(context_id)

    # Add some weak signals
    base_time = timestamp_ms() + 2000

    Enum.each(1..10, fn i ->
      value = 0.6 + :rand.uniform() * 0.2
      PrismaticSignals.ingest(context_id, :score, base_time + i * 150, value)
    end)

    TestUtils.wait_for_async(200)
  end

  defp timestamp_ms do
    System.system_time(:millisecond)
  end
end
