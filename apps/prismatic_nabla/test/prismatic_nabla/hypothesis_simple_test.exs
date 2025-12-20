defmodule PrismaticNabla.HypothesisSimpleTest do
  use ExUnit.Case, async: true
  alias PrismaticNabla.Hypothesis

  test "returns all valid types" do
    types = Hypothesis.types()
    expected = [:existence, :identity, :relation, :control, :behavior, :risk]
    assert types == expected
    assert length(types) == 6
  end

  test "creates existence hypothesis with valid inputs" do
    signals = [
      %{
        id: "s1",
        modality: :textual,
        content: "test",
        confidence: 0.8,
        timestamp: DateTime.utc_now()
      },
      %{
        id: "s2",
        modality: :visual,
        content: "image",
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }
    ]

    assert {:ok, hypothesis} = Hypothesis.create(:existence, "user_123", signals)
    assert hypothesis.type == :existence
    assert hypothesis.subject == "user_123"
    assert hypothesis.supporting_signals == signals
    assert hypothesis.state == :seeded
    assert hypothesis.confidence == 0.0
    assert String.starts_with?(hypothesis.id, "hyp-")
    # "hyp-" + 16 hex chars
    assert String.length(hypothesis.id) == 20
  end

  test "rejects invalid hypothesis type" do
    signals = [
      %{
        id: "s1",
        modality: :textual,
        content: "test",
        confidence: 0.8,
        timestamp: DateTime.utc_now()
      },
      %{
        id: "s2",
        modality: :visual,
        content: "image",
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }
    ]

    assert {:error, {:invalid_type, :invalid_type}} =
             Hypothesis.create(:invalid_type, "subject", signals)
  end

  test "prevents cross-type inference" do
    signals = [
      %{
        id: "s1",
        modality: :textual,
        content: "test",
        confidence: 0.8,
        timestamp: DateTime.utc_now()
      },
      %{
        id: "s2",
        modality: :visual,
        content: "image",
        confidence: 0.9,
        timestamp: DateTime.utc_now()
      }
    ]

    {:ok, existence_hyp} = Hypothesis.create(:existence, "subject", signals)
    {:ok, risk_hyp} = Hypothesis.create(:risk, "subject", signals)

    assert {:violation, message} =
             Hypothesis.prevent_cross_type_inference(existence_hyp, risk_hyp)

    assert message == "Cross-type inference from existence to risk is forbidden"
  end
end
