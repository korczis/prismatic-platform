defmodule PrismaticDd.Schemas.RelationshipRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.RelationshipRecord

  # ---------------------------------------------------------------------------
  # changeset/2 - valid data
  # ---------------------------------------------------------------------------

  describe "changeset/2 with valid data" do
    test "valid changeset with required fields" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns"
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all fields" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "director_of",
        source: "parliament",
        confidence: 0.85,
        valid_from: DateTime.utc_now(),
        valid_until: DateTime.add(DateTime.utc_now(), 365 * 24 * 3600, :second),
        attributes: %{"role" => "chairman"},
        metadata: %{"verified" => true}
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
    end

    test "accepts every valid relationship type" do
      from_id = Ecto.UUID.generate()
      to_id = Ecto.UUID.generate()

      for type <- RelationshipRecord.valid_types() do
        attrs = %{from_entity_id: from_id, to_entity_id: to_id, type: type}
        changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
        assert changeset.valid?, "Expected valid changeset for type: #{type}"
      end
    end

    test "allows complex nested attributes" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns",
        attributes: %{
          "percentage" => 25.5,
          "role" => "chairman",
          "start_date" => "2025-01-01",
          "details" => %{"verified" => true}
        }
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
    end

    test "allows updating existing record" do
      existing = %RelationshipRecord{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns"
      }

      changeset = RelationshipRecord.changeset(existing, %{type: "director_of"})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :type) == "director_of"
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - required fields validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 required fields" do
    test "invalid without from_entity_id" do
      attrs = %{to_entity_id: Ecto.UUID.generate(), type: "owns"}
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).from_entity_id
    end

    test "invalid without to_entity_id" do
      attrs = %{from_entity_id: Ecto.UUID.generate(), type: "owns"}
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).to_entity_id
    end

    test "invalid without type" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate()
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).type
    end

    test "invalid with empty map" do
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert "can't be blank" in errors.from_entity_id
      assert "can't be blank" in errors.to_entity_id
      assert "can't be blank" in errors.type
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - type validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 type validation" do
    test "rejects invalid type string" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "invalid_type"
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).type
    end

    test "rejects empty string type" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: ""
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
    end

    test "type validation is case-sensitive" do
      base = %{from_entity_id: Ecto.UUID.generate(), to_entity_id: Ecto.UUID.generate()}

      refute RelationshipRecord.changeset(%RelationshipRecord{}, Map.put(base, :type, "OWNS")).valid?
      assert RelationshipRecord.changeset(%RelationshipRecord{}, Map.put(base, :type, "owns")).valid?
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - confidence validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 confidence validation" do
    test "accepts confidence at boundaries" do
      base = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns"
      }

      assert RelationshipRecord.changeset(%RelationshipRecord{}, Map.put(base, :confidence, 0.0)).valid?
      assert RelationshipRecord.changeset(%RelationshipRecord{}, Map.put(base, :confidence, 0.5)).valid?
      assert RelationshipRecord.changeset(%RelationshipRecord{}, Map.put(base, :confidence, 1.0)).valid?
    end

    test "rejects confidence out of range" do
      base = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns"
      }

      refute RelationshipRecord.changeset(%RelationshipRecord{}, Map.put(base, :confidence, -0.1)).valid?
      refute RelationshipRecord.changeset(%RelationshipRecord{}, Map.put(base, :confidence, 1.1)).valid?
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - defaults
  # ---------------------------------------------------------------------------

  describe "changeset/2 defaults" do
    test "defaults confidence to 1.0" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns"
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :confidence) == 1.0
    end

    test "defaults attributes to empty map" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns"
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :attributes) == %{}
    end

    test "defaults metadata to empty map" do
      attrs = %{
        from_entity_id: Ecto.UUID.generate(),
        to_entity_id: Ecto.UUID.generate(),
        type: "owns"
      }

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end
  end

  # ---------------------------------------------------------------------------
  # valid_types/0
  # ---------------------------------------------------------------------------

  describe "valid_types/0" do
    test "returns list of valid type strings" do
      types = RelationshipRecord.valid_types()
      assert is_list(types)
      assert length(types) > 0

      # Verify key types
      assert "owns" in types
      assert "owned_by" in types
      assert "director_of" in types
      assert "has_director" in types
      assert "board_member_of" in types
      assert "shareholder_of" in types
      assert "employee_of" in types
      assert "represents" in types
      assert "member_of" in types
      assert "family_of" in types
      assert "spouse_of" in types
      assert "related_to" in types
      assert "sanctions_listed_by" in types
    end

    test "all types are binary strings" do
      Enum.each(RelationshipRecord.valid_types(), fn type ->
        assert is_binary(type), "Expected binary, got #{inspect(type)}"
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # Schema defaults
  # ---------------------------------------------------------------------------

  describe "schema defaults" do
    test "struct attributes default to empty map" do
      record = %RelationshipRecord{}
      assert record.attributes == %{}
    end

    test "struct metadata default to empty map" do
      record = %RelationshipRecord{}
      assert record.metadata == %{}
    end

    test "struct confidence defaults to 1.0" do
      record = %RelationshipRecord{}
      assert record.confidence == 1.0
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
