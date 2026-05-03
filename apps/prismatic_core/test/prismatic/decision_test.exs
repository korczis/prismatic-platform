defmodule Prismatic.DecisionTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision

  describe "new/2" do
    test "constructs a fresh decision with id, input, and pending stage" do
      d = Decision.new(%{evidence: []})

      assert is_binary(d.id)
      assert byte_size(d.id) > 0
      assert d.input == %{evidence: []}
      assert d.stage == :pending
      assert d.confidence == 0.0
      assert d.errors == []
      assert d.metadata.source == :unspecified
      assert %DateTime{} = d.metadata.created_at
    end

    test "merges caller-supplied metadata" do
      d = Decision.new(%{}, metadata: %{tenant: "acme"}, source: :test_suite)

      assert d.metadata.tenant == "acme"
      assert d.metadata.source == :test_suite
    end

    test "every new decision has a unique id" do
      ids = Enum.map(1..50, fn _ -> Decision.new(%{}).id end)
      assert length(Enum.uniq(ids)) == 50
    end
  end

  describe "put_error/3" do
    test "appends without overwriting earlier errors" do
      d =
        %{}
        |> Decision.new()
        |> Decision.put_error(:stage_a, :reason_a)
        |> Decision.put_error(:stage_b, :reason_b)

      assert d.errors == [{:stage_b, :reason_b}, {:stage_a, :reason_a}]
    end
  end

  describe "put_confidence/2" do
    test "sets confidence in the legal range" do
      d = Decision.new(%{}) |> Decision.put_confidence(0.7)
      assert d.confidence == 0.7
      refute Map.has_key?(d.metadata, :confidence_clamped)
    end

    test "clamps below zero and records the clamp" do
      d = Decision.new(%{}) |> Decision.put_confidence(-0.5)
      assert d.confidence == 0.0
      assert d.metadata.confidence_clamped == %{requested: -0.5, clamped: 0.0}
    end

    test "clamps above one and records the clamp" do
      d = Decision.new(%{}) |> Decision.put_confidence(1.5)
      assert d.confidence == 1.0
      assert d.metadata.confidence_clamped == %{requested: 1.5, clamped: 1.0}
    end

    test "casts integers to floats" do
      d = Decision.new(%{}) |> Decision.put_confidence(1)
      assert d.confidence === 1.0
    end
  end

  describe "put_stage/2" do
    test "marks the current stage" do
      d = Decision.new(%{}) |> Decision.put_stage(:reasoning_engine)
      assert d.stage == :reasoning_engine
    end
  end

  describe "failed?/1" do
    test "false when no errors recorded" do
      refute Decision.failed?(Decision.new(%{}))
    end

    test "true when at least one error recorded" do
      d = Decision.new(%{}) |> Decision.put_error(:s, :r)
      assert Decision.failed?(d)
    end
  end

  describe "summary/1" do
    test "returns the lightweight summary map" do
      d =
        %{}
        |> Decision.new()
        |> Decision.put_stage(:complete)
        |> Decision.put_confidence(0.6)

      summary = Decision.summary(%{d | decision: :proceed})

      assert summary == %{
               id: d.id,
               stage: :complete,
               decision: :proceed,
               confidence: 0.6,
               error_count: 0
             }
    end
  end
end
