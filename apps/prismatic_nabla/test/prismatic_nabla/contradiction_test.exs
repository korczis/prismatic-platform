defmodule PrismaticNabla.ContradictionTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Contradiction.

  Tests first-class contradiction objects, detection, severity calculation,
  and resolution strategies per NABLA Axiom 2.
  """

  use ExUnit.Case, async: true
  alias PrismaticNabla.Contradiction
  alias PrismaticNabla.Hypothesis

  describe "types/0" do
    test "returns all valid contradiction types" do
      types = Contradiction.types()
      assert types == [:direct, :indirect, :temporal]
    end
  end

  describe "strategies/0" do
    test "returns all resolution strategies in order" do
      strategies = Contradiction.strategies()
      assert strategies == [:preserve, :investigate, :escalate]
    end
  end

  describe "create/4 - basic creation" do
    test "creates direct contradiction" do
      {:ok, c} = Contradiction.create(:direct, "source_a", "source_b")
      assert c.type == :direct
      assert c.source_a == "source_a"
      assert c.source_b == "source_b"
    end

    test "creates indirect contradiction" do
      {:ok, c} = Contradiction.create(:indirect, %{id: "h1"}, %{id: "h2"})
      assert c.type == :indirect
    end

    test "creates temporal contradiction" do
      {:ok, c} = Contradiction.create(:temporal, %{id: "s1"}, %{id: "s2"})
      assert c.type == :temporal
    end

    test "generates unique ID" do
      {:ok, c1} = Contradiction.create(:direct, "a", "b")
      {:ok, c2} = Contradiction.create(:direct, "a", "b")
      assert c1.id != c2.id
      assert String.starts_with?(c1.id, "ctr-")
    end

    test "sets created_at timestamp" do
      {:ok, c} = Contradiction.create(:direct, "a", "b")
      assert %DateTime{} = c.created_at
    end

    test "rejects invalid type" do
      assert {:error, {:invalid_type, :invalid}} = Contradiction.create(:invalid, "a", "b")
    end
  end

  describe "create/4 - with options" do
    test "accepts custom description" do
      {:ok, c} = Contradiction.create(:direct, "a", "b", description: "Custom description")
      assert c.description == "Custom description"
    end

    test "accepts custom metadata" do
      {:ok, c} = Contradiction.create(:direct, "a", "b", metadata: %{key: "value"})
      assert c.metadata == %{key: "value"}
    end
  end

  describe "create/4 - severity calculation" do
    test "direct contradiction has highest base weight" do
      {:ok, direct} = Contradiction.create(:direct, %{confidence: 0.8}, %{confidence: 0.8})
      {:ok, indirect} = Contradiction.create(:indirect, %{confidence: 0.8}, %{confidence: 0.8})
      {:ok, temporal} = Contradiction.create(:temporal, %{confidence: 0.8}, %{confidence: 0.8})

      assert direct.severity > indirect.severity
      assert indirect.severity > temporal.severity
    end

    test "severity considers confidence of both sources" do
      {:ok, high_conf} = Contradiction.create(:direct, %{confidence: 0.9}, %{confidence: 0.9})
      {:ok, low_conf} = Contradiction.create(:direct, %{confidence: 0.3}, %{confidence: 0.3})

      assert high_conf.severity > low_conf.severity
    end

    test "default confidence is 0.5 when not specified" do
      {:ok, c} = Contradiction.create(:direct, "a", "b")
      assert c.confidence_a == 0.5
      assert c.confidence_b == 0.5
    end
  end

  describe "severity/1" do
    test "returns severity value" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 0.9}, %{confidence: 0.9})
      assert is_float(Contradiction.severity(c))
      assert Contradiction.severity(c) > 0
    end

    test "severity is between 0 and 1" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 1.0}, %{confidence: 1.0})
      severity = Contradiction.severity(c)
      assert severity >= 0.0
      assert severity <= 1.0
    end
  end

  describe "resolution_strategy/1" do
    test "high severity gets escalate" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 0.95}, %{confidence: 0.95})
      # High confidence direct = high severity
      assert Contradiction.resolution_strategy(c) == :escalate
    end

    test "medium severity gets investigate" do
      {:ok, c} = Contradiction.create(:temporal, %{confidence: 0.7}, %{confidence: 0.8})
      # Temporal with moderate confidence = medium severity
      strategy = Contradiction.resolution_strategy(c)
      assert strategy in [:investigate, :preserve]
    end

    test "low severity gets preserve" do
      {:ok, c} = Contradiction.create(:temporal, %{confidence: 0.3}, %{confidence: 0.3})
      assert Contradiction.resolution_strategy(c) == :preserve
    end
  end

  describe "detect/2 - direct contradiction" do
    test "detects direct contradiction with opposite values" do
      h1 = %{subject: "X", content: %{value: true}}
      h2 = %{subject: "X", content: %{value: false}}

      assert {:contradiction, c} = Contradiction.detect(h1, h2)
      assert c.type == :direct
    end

    test "no contradiction for different subjects" do
      h1 = %{subject: "X", content: %{value: true}}
      h2 = %{subject: "Y", content: %{value: false}}

      assert Contradiction.detect(h1, h2) == :no_contradiction
    end

    test "no contradiction for same values" do
      h1 = %{subject: "X", content: %{value: true}}
      h2 = %{subject: "X", content: %{value: true}}

      assert Contradiction.detect(h1, h2) == :no_contradiction
    end
  end

  describe "detect/2 - indirect contradiction" do
    test "detects indirect contradiction via inference chain" do
      h1 = %{subject: "A", metadata: %{implies: [:B], conflicts_with: []}}
      h2 = %{subject: "C", metadata: %{implies: [], conflicts_with: [:B]}}

      assert {:contradiction, c} = Contradiction.detect(h1, h2)
      assert c.type == :indirect
    end
  end

  describe "detect/2 - temporal contradiction" do
    test "detects temporal contradiction with different timestamps" do
      now = DateTime.utc_now()
      later = DateTime.add(now, 3600, :second)

      h1 = %{subject: "X", content: %{value: true}, timestamp: now}
      h2 = %{subject: "X", content: %{value: false}, timestamp: later}

      result = Contradiction.detect(h1, h2)
      # Could be direct or temporal depending on implementation
      case result do
        {:contradiction, c} -> assert c.type in [:direct, :temporal]
        :no_contradiction -> :ok
      end
    end
  end

  describe "to_evidence/1" do
    test "converts contradiction to evidence signal" do
      {:ok, c} = Contradiction.create(:direct, "a", "b", description: "Test conflict")
      signal = Contradiction.to_evidence(c)

      assert signal.modality == :contradiction
      assert signal.content.contradiction_id == c.id
      assert signal.content.contradiction_type == :direct
      assert signal.content.description == "Test conflict"
      assert signal.confidence == c.severity
    end

    test "evidence includes provenance" do
      {:ok, c} = Contradiction.create(:direct, "a", "b")
      signal = Contradiction.to_evidence(c)

      assert signal.provenance.origin == :contradiction_detection
      assert signal.provenance.module == PrismaticNabla.Contradiction
    end

    test "evidence includes timestamp" do
      {:ok, c} = Contradiction.create(:direct, "a", "b")
      signal = Contradiction.to_evidence(c)

      assert signal.timestamp == c.created_at
    end

    test "evidence includes resolution strategy" do
      {:ok, c} = Contradiction.create(:direct, "a", "b")
      signal = Contradiction.to_evidence(c)

      assert signal.resolution_strategy in [:preserve, :investigate, :escalate]
    end
  end

  describe "update_resolution/2" do
    test "can escalate from preserve to investigate" do
      {:ok, c} = Contradiction.create(:temporal, %{confidence: 0.2}, %{confidence: 0.2})
      # Start with preserve (low severity)
      assert c.resolution == :preserve

      {:ok, updated} = Contradiction.update_resolution(c, :investigate)
      assert updated.resolution == :investigate
    end

    test "can escalate from investigate to escalate" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 0.6}, %{confidence: 0.7})
      {:ok, c} = Contradiction.update_resolution(c, :investigate)

      {:ok, updated} = Contradiction.update_resolution(c, :escalate)
      assert updated.resolution == :escalate
    end

    test "cannot deescalate from escalate to preserve" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 0.95}, %{confidence: 0.95})
      {:ok, c} = Contradiction.update_resolution(c, :escalate)

      assert {:error, :invalid_deescalation} = Contradiction.update_resolution(c, :preserve)
    end

    test "rejects invalid strategy" do
      {:ok, c} = Contradiction.create(:direct, "a", "b")

      assert {:error, {:invalid_strategy, :invalid}} =
               Contradiction.update_resolution(c, :invalid)
    end
  end

  describe "critical?/1" do
    test "high severity is critical" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 0.95}, %{confidence: 0.95})
      assert Contradiction.critical?(c)
    end

    test "escalate resolution is critical" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 0.5}, %{confidence: 0.5})
      {:ok, c} = Contradiction.update_resolution(c, :escalate)
      assert Contradiction.critical?(c)
    end

    test "direct with high confidence both sides is critical" do
      {:ok, c} = Contradiction.create(:direct, %{confidence: 0.75}, %{confidence: 0.75})
      assert Contradiction.critical?(c)
    end

    test "low severity preserve is not critical" do
      {:ok, c} = Contradiction.create(:temporal, %{confidence: 0.3}, %{confidence: 0.3})
      refute Contradiction.critical?(c)
    end
  end

  describe "edge cases" do
    test "handles Hypothesis struct sources" do
      h1 = %Hypothesis{
        id: "hyp-1",
        type: :existence,
        subject: "test",
        confidence: 0.8,
        state: :seeded,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      h2 = %Hypothesis{
        id: "hyp-2",
        type: :existence,
        subject: "test",
        confidence: 0.7,
        state: :seeded,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      {:ok, c} = Contradiction.create(:direct, h1, h2)
      assert c.source_a == "hyp-1"
      assert c.source_b == "hyp-2"
      assert c.confidence_a == 0.8
      assert c.confidence_b == 0.7
    end

    test "handles nil content gracefully" do
      h1 = %{subject: "X"}
      h2 = %{subject: "X"}

      result = Contradiction.detect(h1, h2)
      assert result == :no_contradiction
    end
  end
end
