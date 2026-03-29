defmodule PrismaticDd.Schemas.DecisionCaseTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.DecisionCase

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{title: "Should we invest?", subject_name: "Acme Corp"}
      changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
      assert changeset.valid?
    end

    test "invalid without title" do
      attrs = %{subject_name: "Acme Corp"}
      changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
      refute changeset.valid?
      assert {:title, _} = hd(changeset.errors)
    end

    test "invalid without subject_name" do
      attrs = %{title: "Should we invest?"}
      changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
      refute changeset.valid?
    end

    test "validates status inclusion" do
      attrs = %{title: "Test", subject_name: "Test Co", status: "invalid_status"}
      changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
      refute changeset.valid?
    end

    test "validates subject_type inclusion" do
      attrs = %{title: "Test", subject_name: "Test Co", subject_type: "invalid_type"}
      changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
      refute changeset.valid?
    end

    test "validates title length" do
      attrs = %{title: "AB", subject_name: "Test Co"}
      changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid statuses" do
      for status <- DecisionCase.statuses() do
        attrs = %{title: "Test case", subject_name: "Test Co", status: status}
        changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
        assert changeset.valid?, "Status '#{status}' should be valid"
      end
    end

    test "accepts all valid subject types" do
      for type <- DecisionCase.subject_types() do
        attrs = %{title: "Test case", subject_name: "Test Co", subject_type: type}
        changeset = DecisionCase.changeset(%DecisionCase{}, attrs)
        assert changeset.valid?, "Subject type '#{type}' should be valid"
      end
    end
  end

  describe "can_transition?/2" do
    test "open can transition to evidence_gathering" do
      dc = %DecisionCase{status: "open"}
      assert DecisionCase.can_transition?(dc, "evidence_gathering")
    end

    test "open can transition to closed" do
      dc = %DecisionCase{status: "open"}
      assert DecisionCase.can_transition?(dc, "closed")
    end

    test "open cannot transition to decided" do
      dc = %DecisionCase{status: "open"}
      refute DecisionCase.can_transition?(dc, "decided")
    end

    test "decided can transition to outcome_recorded" do
      dc = %DecisionCase{status: "decided"}
      assert DecisionCase.can_transition?(dc, "outcome_recorded")
    end

    test "closed cannot transition anywhere" do
      dc = %DecisionCase{status: "closed"}
      refute DecisionCase.can_transition?(dc, "open")
      refute DecisionCase.can_transition?(dc, "decided")
    end
  end
end
