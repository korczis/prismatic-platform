defmodule PrismaticDd.CaseTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Case

  describe "new/2" do
    test "creates case with name" do
      case_data = Case.new("Test Investigation")

      assert case_data.name == "Test Investigation"
      assert case_data.status == :draft
      assert case_data.risk_level == :unknown
      assert case_data.entity_ids == []
      assert case_data.tags == []
      assert String.contains?(case_data.id, "test-investigation")
    end

    test "creates case with attributes" do
      attrs = %{
        description: "Detailed investigation",
        status: :active,
        risk_level: :high,
        entity_ids: ["entity-1", "entity-2"],
        tags: ["fraud", "urgent"]
      }

      case_data = Case.new("Complex Case", attrs)

      assert case_data.description == "Detailed investigation"
      assert case_data.status == :active
      assert case_data.risk_level == :high
      assert case_data.entity_ids == ["entity-1", "entity-2"]
      assert case_data.tags == ["fraud", "urgent"]
    end
  end

  describe "add_entity/2" do
    test "adds entity to case" do
      case_data =
        Case.new("Test")
        |> Case.add_entity("entity-1")

      assert "entity-1" in case_data.entity_ids
    end

    test "does not duplicate entity" do
      case_data =
        Case.new("Test")
        |> Case.add_entity("entity-1")
        |> Case.add_entity("entity-1")

      assert case_data.entity_ids == ["entity-1"]
    end
  end

  describe "remove_entity/2" do
    test "removes entity from case" do
      case_data =
        Case.new("Test", %{entity_ids: ["e1", "e2"]})
        |> Case.remove_entity("e1")

      assert case_data.entity_ids == ["e2"]
    end
  end

  describe "set_status/2" do
    test "updates status" do
      case_data =
        Case.new("Test")
        |> Case.set_status(:active)

      assert case_data.status == :active
    end
  end

  describe "set_risk_level/2" do
    test "updates risk level" do
      case_data =
        Case.new("Test")
        |> Case.set_risk_level(:critical)

      assert case_data.risk_level == :critical
    end
  end

  describe "add_tags/2" do
    test "adds new tags" do
      case_data =
        Case.new("Test")
        |> Case.add_tags(["fraud", "urgent"])

      assert "fraud" in case_data.tags
      assert "urgent" in case_data.tags
    end

    test "deduplicates tags" do
      case_data =
        Case.new("Test", %{tags: ["existing"]})
        |> Case.add_tags(["existing", "new"])

      assert case_data.tags == ["existing", "new"]
    end
  end

  describe "set_notes/2" do
    test "updates notes" do
      case_data =
        Case.new("Test")
        |> Case.set_notes("Important findings here")

      assert case_data.notes == "Important findings here"
    end
  end

  describe "labels" do
    test "status_label/1 returns readable labels" do
      assert Case.status_label(:draft) == "Draft"
      assert Case.status_label(:active) == "Active"
      assert Case.status_label(:review) == "Under Review"
      assert Case.status_label(:closed) == "Closed"
      assert Case.status_label(:archived) == "Archived"
    end

    test "risk_label/1 returns readable labels" do
      assert Case.risk_label(:unknown) == "Unknown"
      assert Case.risk_label(:low) == "Low"
      assert Case.risk_label(:medium) == "Medium"
      assert Case.risk_label(:high) == "High"
      assert Case.risk_label(:critical) == "Critical"
    end
  end

  describe "serialization" do
    test "to_map/1 serializes case" do
      case_data = Case.new("Test Case")
      map = Case.to_map(case_data)

      assert map.name == "Test Case"
      assert map.status == "draft"
      assert map.risk_level == "unknown"
    end

    test "from_map/1 deserializes case" do
      original = Case.new("Original", %{status: :active, risk_level: :high})
      map = Case.to_map(original)
      restored = Case.from_map(map)

      assert restored.name == "Original"
      assert restored.status == :active
      assert restored.risk_level == :high
    end

    test "round-trip preserves all data" do
      case_data =
        Case.new("Full Case", %{
          description: "Full description",
          entity_ids: ["e1", "e2"],
          tags: ["tag1", "tag2"],
          notes: "Some notes"
        })

      restored = case_data |> Case.to_map() |> Case.from_map()

      assert restored.description == "Full description"
      assert restored.entity_ids == ["e1", "e2"]
      assert restored.tags == ["tag1", "tag2"]
      assert restored.notes == "Some notes"
    end
  end

  describe "ID generation" do
    test "includes date in ID" do
      case_data = Case.new("Test")
      today = Date.utc_today() |> Date.to_iso8601()

      assert String.starts_with?(case_data.id, today)
    end

    test "slugifies name in ID" do
      case_data = Case.new("Test With Spaces & Special!")

      assert String.contains?(case_data.id, "test-with-spaces-special")
    end
  end
end
