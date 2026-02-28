defmodule PrismaticOsintCore.Hypothesis.HypothesisTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Hypothesis

  describe "new/3" do
    test "creates hypothesis with required fields" do
      h =
        Hypothesis.new(:existence, "domain#example.com",
          tenant_id: "t1",
          case_id: "c42"
        )

      assert h.type == :existence
      assert h.subject == "domain#example.com"
      assert h.tenant_id == "t1"
      assert h.case_id == "c42"
      assert h.state == :seeded
      assert h.trust == 0.0
      assert String.starts_with?(h.id, "H-")
    end

    test "creates hypothesis with optional fields" do
      h =
        Hypothesis.new(:identity, "email#test@example.com",
          tenant_id: "t1",
          case_id: "c42",
          predicate: "belongs_to(email#test@example.com)?",
          description: "Who owns this email?",
          ttl_days: 7
        )

      assert h.predicate == "belongs_to(email#test@example.com)?"
      assert h.description == "Who owns this email?"
      assert h.ttl_seconds == 7 * 86_400
      assert h.expires_at != nil
    end

    test "supports all hypothesis types" do
      types = [:existence, :identity, :relation, :control, :behavior, :risk]

      for type <- types do
        h = Hypothesis.new(type, "subject#test", tenant_id: "t1", case_id: "c1")
        assert h.type == type
      end
    end
  end

  describe "transition/2" do
    test "allows valid transition from seeded to accumulating" do
      h = Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")
      assert h.state == :seeded

      {:ok, new_h} = Hypothesis.transition(h, :accumulating)
      assert new_h.state == :accumulating
    end

    test "rejects invalid transition" do
      h = Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")

      # Cannot go directly from seeded to conflicted
      {:error, :invalid_transition} = Hypothesis.transition(h, :conflicted)
    end

    test "rejects transition from terminal state" do
      h = Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")
      {:ok, h} = Hypothesis.transition(h, :accumulating)
      {:ok, h} = Hypothesis.transition(h, :dropped)

      # Cannot transition from dropped
      {:error, :terminal_state} = Hypothesis.transition(h, :archived)
    end
  end

  describe "expired?/1" do
    test "returns false when no TTL set" do
      h = Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")
      refute Hypothesis.expired?(h)
    end

    test "returns false when not expired" do
      h =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c1",
          ttl_days: 7
        )

      refute Hypothesis.expired?(h)
    end

    test "returns true when expired" do
      # Create with already-past expiration
      h = %Hypothesis{
        Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")
        | expires_at: DateTime.add(DateTime.utc_now(), -1, :hour)
      }

      assert Hypothesis.expired?(h)
    end
  end

  describe "add_evidence/1" do
    test "increments evidence count" do
      h = Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")
      assert h.evidence_count == 0

      h = Hypothesis.add_evidence(h)
      assert h.evidence_count == 1

      h = Hypothesis.add_evidence(h)
      assert h.evidence_count == 2
    end
  end

  describe "add_conflict/1" do
    test "increments conflict count" do
      h = Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")
      assert h.conflict_count == 0

      h = Hypothesis.add_conflict(h)
      assert h.conflict_count == 1
    end
  end

  describe "update_trust/2" do
    test "clamps trust between 0 and 1" do
      h = Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c1")

      h = Hypothesis.update_trust(h, 0.5)
      assert h.trust == 0.5

      h = Hypothesis.update_trust(h, -0.5)
      assert h.trust == 0.0

      h = Hypothesis.update_trust(h, 1.5)
      assert h.trust == 1.0
    end
  end
end
