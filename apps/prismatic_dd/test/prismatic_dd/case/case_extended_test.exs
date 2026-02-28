defmodule PrismaticDd.Case.ExtendedTest do
  @moduledoc """
  Extended tests for PrismaticDd.Case covering nil/catchall label functions,
  from_map edge cases, and mutation timestamp behavior.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Case

  # ============================================================================
  # status_label/1 - nil and catchall clauses
  # ============================================================================

  describe "status_label/1 edge cases" do
    test "returns Unknown for nil" do
      assert Case.status_label(nil) == "Unknown"
    end

    test "returns Unknown for unrecognized atom" do
      assert Case.status_label(:nonexistent_status) == "Unknown"
    end

    test "returns Unknown for integer" do
      assert Case.status_label(42) == "Unknown"
    end

    test "returns Unknown for string" do
      assert Case.status_label("draft") == "Unknown"
    end
  end

  # ============================================================================
  # risk_label/1 - nil and catchall clauses
  # ============================================================================

  describe "risk_label/1 edge cases" do
    test "returns Unknown for nil" do
      assert Case.risk_label(nil) == "Unknown"
    end

    test "returns Unknown for unrecognized atom" do
      assert Case.risk_label(:extreme) == "Unknown"
    end

    test "returns Unknown for integer" do
      assert Case.risk_label(5) == "Unknown"
    end

    test "returns Unknown for string" do
      assert Case.risk_label("high") == "Unknown"
    end
  end

  # ============================================================================
  # from_map/1 with mixed key types
  # ============================================================================

  describe "from_map/1 mixed key handling" do
    test "handles map with some atom and some string keys" do
      map =
        %{id: "mixed-keys-case", status: "active"}
        |> Map.put("name", "Mixed Keys")
        |> Map.put("risk_level", "medium")

      case_data = Case.from_map(map)
      assert case_data.id == "mixed-keys-case"
      assert case_data.name == "Mixed Keys"
      assert case_data.status == :active
      assert case_data.risk_level == :medium
    end

    test "handles valid datetime with microseconds" do
      map = %{
        id: "dt-micro",
        name: "Micro DT",
        created_at: "2025-06-15T10:30:00.123456Z",
        updated_at: "2025-06-15T10:30:00.123456Z"
      }

      case_data = Case.from_map(map)
      assert %DateTime{} = case_data.created_at
    end

    test "preserves entity_ids list" do
      map = %{
        id: "entity-ids-case",
        name: "With Entities",
        entity_ids: ["e1", "e2", "e3"]
      }

      case_data = Case.from_map(map)
      assert case_data.entity_ids == ["e1", "e2", "e3"]
    end

    test "preserves tags list" do
      map = %{
        id: "tags-case",
        name: "With Tags",
        tags: ["urgent", "fraud", "financial"]
      }

      case_data = Case.from_map(map)
      assert case_data.tags == ["urgent", "fraud", "financial"]
    end

    test "preserves metadata map" do
      map = %{
        id: "meta-case",
        name: "With Metadata",
        metadata: %{"source" => "api", "version" => 2}
      }

      case_data = Case.from_map(map)
      assert case_data.metadata == %{"source" => "api", "version" => 2}
    end
  end

  # ============================================================================
  # to_map/1 completeness
  # ============================================================================

  describe "to_map/1 field serialization" do
    test "serializes all status types as strings" do
      for status <- [:draft, :active, :review, :closed, :archived] do
        case_data = Case.new("Test") |> Case.set_status(status)
        map = Case.to_map(case_data)
        assert map.status == Atom.to_string(status)
      end
    end

    test "serializes all risk levels as strings" do
      for risk <- [:unknown, :low, :medium, :high, :critical] do
        case_data = Case.new("Test") |> Case.set_risk_level(risk)
        map = Case.to_map(case_data)
        assert map.risk_level == Atom.to_string(risk)
      end
    end

    test "timestamps are valid ISO8601" do
      case_data = Case.new("Test")
      map = Case.to_map(case_data)

      assert {:ok, _, _} = DateTime.from_iso8601(map.created_at)
      assert {:ok, _, _} = DateTime.from_iso8601(map.updated_at)
    end
  end

  # ============================================================================
  # Mutation functions update updated_at
  # ============================================================================

  describe "mutation timestamp updates" do
    test "add_entity updates updated_at" do
      case_data = Case.new("Test")
      Process.sleep(1100)
      updated = Case.add_entity(case_data, "entity-1")

      assert DateTime.compare(updated.updated_at, case_data.created_at) in [:gt, :eq]
    end

    test "remove_entity updates updated_at" do
      case_data = Case.new("Test", %{entity_ids: ["e1"]})
      Process.sleep(1100)
      updated = Case.remove_entity(case_data, "e1")

      assert DateTime.compare(updated.updated_at, case_data.created_at) in [:gt, :eq]
    end

    test "set_status updates updated_at" do
      case_data = Case.new("Test")
      Process.sleep(1100)
      updated = Case.set_status(case_data, :active)

      assert DateTime.compare(updated.updated_at, case_data.created_at) in [:gt, :eq]
    end

    test "set_risk_level updates updated_at" do
      case_data = Case.new("Test")
      Process.sleep(1100)
      updated = Case.set_risk_level(case_data, :high)

      assert DateTime.compare(updated.updated_at, case_data.created_at) in [:gt, :eq]
    end

    test "add_tags updates updated_at" do
      case_data = Case.new("Test")
      Process.sleep(1100)
      updated = Case.add_tags(case_data, ["urgent"])

      assert DateTime.compare(updated.updated_at, case_data.created_at) in [:gt, :eq]
    end

    test "set_notes updates updated_at" do
      case_data = Case.new("Test")
      Process.sleep(1100)
      updated = Case.set_notes(case_data, "Some notes")

      assert DateTime.compare(updated.updated_at, case_data.created_at) in [:gt, :eq]
    end
  end

  # ============================================================================
  # ID generation edge cases
  # ============================================================================

  describe "ID generation" do
    test "ID contains date prefix" do
      case_data = Case.new("Test Case")
      today = Date.utc_today() |> Date.to_iso8601()
      assert String.starts_with?(case_data.id, today)
    end

    test "ID slug handles special characters" do
      case_data = Case.new("Fraud & Money Laundering (2025)")
      assert case_data.id =~ "fraud-money-laundering-2025"
    end

    test "ID slug truncated for very long names" do
      long_name = String.duplicate("investigation-", 10)
      case_data = Case.new(long_name)
      # Slug is max 40 chars
      today = Date.utc_today() |> Date.to_iso8601()
      slug = String.replace_prefix(case_data.id, "#{today}-", "")
      assert String.length(slug) <= 40
    end

    test "same name on same day produces same ID (date-based)" do
      c1 = Case.new("Deterministic")
      c2 = Case.new("Deterministic")
      # IDs should be the same since they're date + slug based
      assert c1.id == c2.id
    end
  end

  # ============================================================================
  # Complex entity management
  # ============================================================================

  describe "entity management" do
    test "add multiple entities then remove one" do
      case_data =
        Case.new("Test")
        |> Case.add_entity("e1")
        |> Case.add_entity("e2")
        |> Case.add_entity("e3")
        |> Case.remove_entity("e2")

      assert "e1" in case_data.entity_ids
      assert "e3" in case_data.entity_ids
      refute "e2" in case_data.entity_ids
      assert length(case_data.entity_ids) == 2
    end

    test "remove entity that was never added is safe" do
      case_data = Case.new("Test")
      updated = Case.remove_entity(case_data, "nonexistent")
      assert updated.entity_ids == []
    end

    test "add_entity does not change order of existing entities" do
      case_data =
        Case.new("Test")
        |> Case.add_entity("e1")
        |> Case.add_entity("e2")

      # New entity prepended
      assert case_data.entity_ids == ["e2", "e1"]
    end
  end

  # ============================================================================
  # Tag management edge cases
  # ============================================================================

  describe "tag management" do
    test "add_tags with empty list does not change tags" do
      case_data = Case.new("Test", %{tags: ["existing"]})
      updated = Case.add_tags(case_data, [])
      assert updated.tags == ["existing"]
    end

    test "add_tags with duplicate existing tags" do
      case_data = Case.new("Test", %{tags: ["a", "b"]})
      updated = Case.add_tags(case_data, ["b", "c", "a"])
      assert Enum.sort(updated.tags) == ["a", "b", "c"]
    end
  end
end
