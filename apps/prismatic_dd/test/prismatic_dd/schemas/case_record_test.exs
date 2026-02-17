defmodule PrismaticDd.Schemas.CaseRecordTest do
  use ExUnit.Case

  alias PrismaticDd.Schemas.CaseRecord

  @valid_attrs %{
    id: "case-001",
    name: "Test Case",
    description: "A test due diligence case",
    status: :active,
    risk_level: :medium,
    entity_ids: ["entity-1", "entity-2"],
    tags: ["urgent", "financial"],
    notes: "Some notes about the case",
    metadata: %{"source" => "manual"}
  }

  describe "changeset/2" do
    test "valid changeset with all fields" do
      changeset = CaseRecord.changeset(%CaseRecord{}, @valid_attrs)
      assert changeset.valid?
    end

    test "valid changeset with only required fields" do
      attrs = %{id: "case-002", name: "Minimal Case"}
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid without id" do
      attrs = Map.delete(@valid_attrs, :id)
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).id
    end

    test "invalid without name" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).name
    end

    test "valid with all status values" do
      for status <- [:draft, :active, :review, :closed, :archived] do
        attrs = Map.put(@valid_attrs, :status, status)
        changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
        assert changeset.valid?, "Expected valid for status: #{status}"
      end
    end

    test "invalid with invalid status" do
      attrs = Map.put(@valid_attrs, :status, :invalid_status)
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with all risk levels" do
      for level <- [:unknown, :low, :medium, :high, :critical] do
        attrs = Map.put(@valid_attrs, :risk_level, level)
        changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
        assert changeset.valid?, "Expected valid for risk_level: #{level}"
      end
    end

    test "invalid with invalid risk_level" do
      attrs = Map.put(@valid_attrs, :risk_level, :invalid_level)
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid with empty name" do
      attrs = Map.put(@valid_attrs, :name, "")
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid with name exceeding max length" do
      attrs = Map.put(@valid_attrs, :name, String.duplicate("x", 256))
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      refute changeset.valid?
    end

    test "defaults entity_ids to empty list" do
      attrs = %{id: "case-003", name: "Default Test"}
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :entity_ids) == []
    end

    test "defaults tags to empty list" do
      attrs = %{id: "case-004", name: "Default Tags"}
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :tags) == []
    end

    test "defaults metadata to empty map" do
      attrs = %{id: "case-005", name: "Default Metadata"}
      changeset = CaseRecord.changeset(%CaseRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end

    test "allows updating existing record" do
      existing = %CaseRecord{
        id: "case-006",
        name: "Original",
        status: :draft,
        risk_level: :unknown
      }

      changeset = CaseRecord.changeset(existing, %{status: :active, risk_level: :high})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :status) == :active
      assert Ecto.Changeset.get_change(changeset, :risk_level) == :high
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
