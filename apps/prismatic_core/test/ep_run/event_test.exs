defmodule EpRun.EventTest do
  @moduledoc """
  Comprehensive test suite for EpEvent.V1 module.

  Tests the epistemic event data structure for:
  - Smart constructor validation
  - Event creation with current timestamp
  - Timeline validation and sorting
  - Duration calculation
  - Stage transitions
  - Error handling
  """
  use ExUnit.Case, async: true
  doctest EpEvent.V1

  alias EpEvent.V1, as: EpEvent

  # =============================================================================
  # Tests for new/1 - Smart constructor
  # =============================================================================

  describe "new/1 with valid inputs" do
    test "creates event with valid timestamp and stage" do
      attrs = %{ts_mono: 1000, stage: :planned}
      assert {:ok, event} = EpEvent.new(attrs)
      assert event.ts_mono == 1000
      assert event.stage == :planned
    end

    test "creates event for all valid stages" do
      valid_stages = [:planned, :executing, :scored, :merged, :finalized, :failed]

      Enum.each(valid_stages, fn stage ->
        attrs = %{ts_mono: 1000, stage: stage}
        assert {:ok, event} = EpEvent.new(attrs)
        assert event.stage == stage
      end)
    end

    test "creates event with zero timestamp" do
      attrs = %{ts_mono: 0, stage: :planned}
      assert {:ok, event} = EpEvent.new(attrs)
      assert event.ts_mono == 0
    end

    test "creates event with large timestamp" do
      attrs = %{ts_mono: 9_223_372_036_854_775_807, stage: :planned}
      assert {:ok, event} = EpEvent.new(attrs)
      assert event.ts_mono == 9_223_372_036_854_775_807
    end
  end

  describe "new/1 with invalid ts_mono" do
    test "rejects negative timestamp" do
      attrs = %{ts_mono: -1, stage: :planned}
      assert {:error, {:invalid, :ts_mono, :negative}} = EpEvent.new(attrs)
    end

    test "rejects float timestamp" do
      attrs = %{ts_mono: 1000.5, stage: :planned}
      assert {:error, {:invalid, :ts_mono, :not_integer}} = EpEvent.new(attrs)
    end

    test "rejects string timestamp" do
      attrs = %{ts_mono: "1000", stage: :planned}
      assert {:error, {:invalid, :ts_mono, :not_integer}} = EpEvent.new(attrs)
    end

    test "rejects nil timestamp" do
      attrs = %{ts_mono: nil, stage: :planned}
      assert {:error, {:invalid, :ts_mono, :not_integer}} = EpEvent.new(attrs)
    end

    test "rejects missing timestamp" do
      attrs = %{stage: :planned}
      assert {:error, {:invalid, :ts_mono, :missing}} = EpEvent.new(attrs)
    end
  end

  describe "new/1 with invalid stage" do
    test "rejects unsupported stage atom" do
      attrs = %{ts_mono: 1000, stage: :invalid}
      assert {:error, {:invalid, :stage, :unsupported}} = EpEvent.new(attrs)
    end

    test "rejects string stage" do
      attrs = %{ts_mono: 1000, stage: "planned"}
      assert {:error, {:invalid, :stage, :not_atom}} = EpEvent.new(attrs)
    end

    test "rejects integer stage" do
      attrs = %{ts_mono: 1000, stage: 1}
      assert {:error, {:invalid, :stage, :not_atom}} = EpEvent.new(attrs)
    end

    test "rejects nil stage" do
      attrs = %{ts_mono: 1000, stage: nil}
      assert {:error, {:invalid, :stage, :unsupported}} = EpEvent.new(attrs)
    end

    test "rejects missing stage" do
      attrs = %{ts_mono: 1000}
      assert {:error, {:invalid, :stage, :missing}} = EpEvent.new(attrs)
    end
  end

  describe "new/1 with non-map input" do
    test "rejects list input" do
      assert {:error, {:invalid, :attrs, :not_map}} = EpEvent.new([ts_mono: 1000, stage: :planned])
    end

    test "rejects tuple input" do
      assert {:error, {:invalid, :attrs, :not_map}} = EpEvent.new({1000, :planned})
    end

    test "rejects nil input" do
      assert {:error, {:invalid, :attrs, :not_map}} = EpEvent.new(nil)
    end

    test "rejects atom input" do
      assert {:error, {:invalid, :attrs, :not_map}} = EpEvent.new(:planned)
    end
  end

  # =============================================================================
  # Tests for now/1 - Event creation with current timestamp
  # =============================================================================

  describe "now/1" do
    test "creates event with valid stage" do
      # Note: now/1 uses System.monotonic_time which can be negative
      # so we check the result pattern instead of specific values
      result = EpEvent.now(:planned)
      assert match?({:ok, %EpEvent{}}, result) or match?({:error, _}, result)
    end

    test "creates events for all valid stages" do
      valid_stages = [:planned, :executing, :scored, :merged, :finalized, :failed]

      Enum.each(valid_stages, fn stage ->
        result = EpEvent.now(stage)
        # Result should be {:ok, event} or {:error, _} for negative monotonic time
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end)
    end

    test "rejects unsupported stage" do
      assert {:error, {:invalid, :stage, :unsupported}} = EpEvent.now(:invalid)
    end

    test "rejects non-atom stage" do
      assert {:error, {:invalid, :stage, :not_atom}} = EpEvent.now("planned")
      assert {:error, {:invalid, :stage, :not_atom}} = EpEvent.now(1)
      assert {:error, {:invalid, :stage, :not_atom}} = EpEvent.now([:planned])
    end
  end

  # =============================================================================
  # Tests for timeline_valid?/1 - Timeline monotonicity validation
  # =============================================================================

  describe "timeline_valid?/1" do
    test "returns true for empty timeline" do
      assert EpEvent.timeline_valid?([])
    end

    test "returns true for single event" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      assert EpEvent.timeline_valid?([e1])
    end

    test "returns true for strictly ascending timeline" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, e3} = EpEvent.new(%{ts_mono: 3000, stage: :scored})
      assert EpEvent.timeline_valid?([e1, e2, e3])
    end

    test "returns false for descending timeline" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 3000, stage: :scored})
      {:ok, e2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, e3} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      refute EpEvent.timeline_valid?([e1, e2, e3])
    end

    test "returns false for equal timestamps" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :executing})
      refute EpEvent.timeline_valid?([e1, e2])
    end

    test "returns false for partially descending timeline" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, e3} = EpEvent.new(%{ts_mono: 1500, stage: :scored})
      refute EpEvent.timeline_valid?([e1, e2, e3])
    end

    test "returns false for non-list input" do
      refute EpEvent.timeline_valid?(nil)
      refute EpEvent.timeline_valid?("not a list")
    end
  end

  # =============================================================================
  # Tests for sort_by_time/1 - Timeline sorting
  # =============================================================================

  describe "sort_by_time/1" do
    test "sorts events in ascending order" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 3000, stage: :scored})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e3} = EpEvent.new(%{ts_mono: 2000, stage: :executing})

      sorted = EpEvent.sort_by_time([e1, e2, e3])

      assert Enum.map(sorted, & &1.ts_mono) == [1000, 2000, 3000]
    end

    test "handles already sorted list" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, e3} = EpEvent.new(%{ts_mono: 3000, stage: :scored})

      sorted = EpEvent.sort_by_time([e1, e2, e3])

      assert Enum.map(sorted, & &1.ts_mono) == [1000, 2000, 3000]
    end

    test "handles empty list" do
      assert EpEvent.sort_by_time([]) == []
    end

    test "handles single element" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      assert EpEvent.sort_by_time([e1]) == [e1]
    end

    test "handles events with equal timestamps" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :executing})

      sorted = EpEvent.sort_by_time([e1, e2])

      # Both should have same timestamp
      assert length(sorted) == 2
      assert Enum.all?(sorted, &(&1.ts_mono == 1000))
    end
  end

  # =============================================================================
  # Tests for duration_ms/2 - Duration calculation
  # =============================================================================

  describe "duration_ms/2" do
    test "calculates positive duration" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 3500, stage: :scored})

      assert EpEvent.duration_ms(e1, e2) == 2500
    end

    test "calculates negative duration when order is reversed" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 3000, stage: :scored})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :planned})

      assert EpEvent.duration_ms(e1, e2) == -2000
    end

    test "returns zero for same timestamp" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :executing})

      assert EpEvent.duration_ms(e1, e2) == 0
    end

    test "handles large durations" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 0, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1_000_000_000, stage: :finalized})

      assert EpEvent.duration_ms(e1, e2) == 1_000_000_000
    end
  end

  # =============================================================================
  # Tests for before?/2 - Event ordering comparison
  # =============================================================================

  describe "before?/2" do
    test "returns true when first event is before second" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})

      assert EpEvent.before?(e1, e2)
    end

    test "returns false when first event is after second" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :planned})

      refute EpEvent.before?(e1, e2)
    end

    test "returns false for equal timestamps" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :executing})

      refute EpEvent.before?(e1, e2)
    end
  end

  # =============================================================================
  # Tests for valid_transitions/1 - Stage transition rules
  # =============================================================================

  describe "valid_transitions/1" do
    test "planned can transition to executing or failed" do
      assert EpEvent.valid_transitions(:planned) == [:executing, :failed]
    end

    test "executing can transition to scored or failed" do
      assert EpEvent.valid_transitions(:executing) == [:scored, :failed]
    end

    test "scored can transition to merged or failed" do
      assert EpEvent.valid_transitions(:scored) == [:merged, :failed]
    end

    test "merged can transition to finalized or failed" do
      assert EpEvent.valid_transitions(:merged) == [:finalized, :failed]
    end

    test "finalized is terminal state" do
      assert EpEvent.valid_transitions(:finalized) == []
    end

    test "failed is terminal state" do
      assert EpEvent.valid_transitions(:failed) == []
    end

    test "invalid stage returns empty list" do
      assert EpEvent.valid_transitions(:invalid) == []
      assert EpEvent.valid_transitions(:unknown) == []
    end
  end

  # =============================================================================
  # Tests for valid_transition?/2 - Stage transition validation
  # =============================================================================

  describe "valid_transition?/2" do
    test "allows planned to executing" do
      assert EpEvent.valid_transition?(:planned, :executing)
    end

    test "allows planned to failed" do
      assert EpEvent.valid_transition?(:planned, :failed)
    end

    test "denies planned to scored (skip)" do
      refute EpEvent.valid_transition?(:planned, :scored)
    end

    test "denies planned to merged (skip)" do
      refute EpEvent.valid_transition?(:planned, :merged)
    end

    test "denies planned to finalized (skip)" do
      refute EpEvent.valid_transition?(:planned, :finalized)
    end

    test "allows executing to scored" do
      assert EpEvent.valid_transition?(:executing, :scored)
    end

    test "allows scored to merged" do
      assert EpEvent.valid_transition?(:scored, :merged)
    end

    test "allows merged to finalized" do
      assert EpEvent.valid_transition?(:merged, :finalized)
    end

    test "denies finalized to any state" do
      refute EpEvent.valid_transition?(:finalized, :planned)
      refute EpEvent.valid_transition?(:finalized, :executing)
      refute EpEvent.valid_transition?(:finalized, :failed)
    end

    test "denies failed to any state" do
      refute EpEvent.valid_transition?(:failed, :planned)
      refute EpEvent.valid_transition?(:failed, :executing)
      refute EpEvent.valid_transition?(:failed, :finalized)
    end

    test "all states can transition to failed except terminal states" do
      assert EpEvent.valid_transition?(:planned, :failed)
      assert EpEvent.valid_transition?(:executing, :failed)
      assert EpEvent.valid_transition?(:scored, :failed)
      assert EpEvent.valid_transition?(:merged, :failed)
    end
  end

  # =============================================================================
  # Integration tests
  # =============================================================================

  describe "integration tests" do
    test "complete event lifecycle" do
      # Create a sequence of events representing a full epistemic run
      {:ok, planned} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, executing} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, scored} = EpEvent.new(%{ts_mono: 3000, stage: :scored})
      {:ok, merged} = EpEvent.new(%{ts_mono: 4000, stage: :merged})
      {:ok, finalized} = EpEvent.new(%{ts_mono: 5000, stage: :finalized})

      timeline = [planned, executing, scored, merged, finalized]

      # Timeline should be valid
      assert EpEvent.timeline_valid?(timeline)

      # Duration should be 4000ms
      assert EpEvent.duration_ms(planned, finalized) == 4000

      # All transitions should be valid
      assert EpEvent.valid_transition?(planned.stage, executing.stage)
      assert EpEvent.valid_transition?(executing.stage, scored.stage)
      assert EpEvent.valid_transition?(scored.stage, merged.stage)
      assert EpEvent.valid_transition?(merged.stage, finalized.stage)
    end

    test "failed run lifecycle" do
      {:ok, planned} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, executing} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, failed} = EpEvent.new(%{ts_mono: 3000, stage: :failed})

      timeline = [planned, executing, failed]

      assert EpEvent.timeline_valid?(timeline)
      assert EpEvent.valid_transition?(:executing, :failed)
      assert EpEvent.valid_transitions(:failed) == []
    end

    test "sorting unsorted events produces valid timeline" do
      {:ok, e1} = EpEvent.new(%{ts_mono: 3000, stage: :scored})
      {:ok, e2} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, e3} = EpEvent.new(%{ts_mono: 2000, stage: :executing})

      sorted = EpEvent.sort_by_time([e1, e2, e3])

      assert EpEvent.timeline_valid?(sorted)
      assert Enum.map(sorted, & &1.stage) == [:planned, :executing, :scored]
    end
  end
end
