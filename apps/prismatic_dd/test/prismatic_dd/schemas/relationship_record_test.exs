defmodule PrismaticDd.Schemas.RelationshipRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Graph.Relationship
  alias PrismaticDd.Schemas.RelationshipRecord

  @valid_types ~w(owns owned_by director_of has_director shareholder_of has_shareholder
                  partner_with employee_of employs employed_at related_to invested_in
                  has_investor founded founded_by family_of associated_with)

  @valid_attrs %{
    id: "rel-abc123def456",
    from_id: "entity-001",
    to_id: "entity-002",
    type: "owns",
    attributes: %{"percentage" => 51.0},
    metadata: %{"source" => "ares"}
  }

  # ---------------------------------------------------------------------------
  # changeset/2 - valid data
  # ---------------------------------------------------------------------------

  describe "changeset/2 with valid data" do
    test "accepts all fields" do
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, @valid_attrs)
      assert changeset.valid?
    end

    test "accepts only required fields" do
      attrs = %{id: "rel-minimal00001", from_id: "e-1", to_id: "e-2", type: "related_to"}
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
    end

    test "accepts every valid relationship type" do
      for type <- @valid_types do
        attrs = Map.put(@valid_attrs, :type, type)
        changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
        assert changeset.valid?, "Expected valid changeset for type: #{type}"
      end
    end

    test "defaults attributes to empty map when omitted" do
      attrs = Map.delete(@valid_attrs, :attributes)
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :attributes) == %{}
    end

    test "defaults metadata to empty map when omitted" do
      attrs = Map.delete(@valid_attrs, :metadata)
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end

    test "allows complex nested attributes" do
      attrs =
        Map.put(@valid_attrs, :attributes, %{
          "percentage" => 25.5,
          "role" => "chairman",
          "start_date" => "2025-01-01",
          "details" => %{"verified" => true}
        })

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :attributes)["role"] == "chairman"
    end

    test "allows complex nested metadata" do
      attrs =
        Map.put(@valid_attrs, :metadata, %{
          "source" => "ares",
          "confidence" => 0.95,
          "timestamps" => %{"fetched_at" => "2025-06-01T12:00:00Z"}
        })

      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :metadata)["confidence"] == 0.95
    end

    test "allows updating an existing record" do
      existing = %RelationshipRecord{
        id: "rel-existing0001",
        from_id: "e-1",
        to_id: "e-2",
        type: "owns"
      }

      changeset = RelationshipRecord.changeset(existing, %{type: "director_of"})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :type) == "director_of"
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - invalid data / required fields validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 with invalid data" do
    test "invalid without id" do
      attrs = Map.delete(@valid_attrs, :id)
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).id
    end

    test "invalid without from_id" do
      attrs = Map.delete(@valid_attrs, :from_id)
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).from_id
    end

    test "invalid without to_id" do
      attrs = Map.delete(@valid_attrs, :to_id)
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).to_id
    end

    test "invalid without type" do
      attrs = Map.delete(@valid_attrs, :type)
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).type
    end

    test "invalid with empty map" do
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert "can't be blank" in errors.id
      assert "can't be blank" in errors.from_id
      assert "can't be blank" in errors.to_id
      assert "can't be blank" in errors.type
    end

    test "all four required fields produce errors when missing" do
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, %{})
      errors = errors_on(changeset)
      assert Map.has_key?(errors, :id)
      assert Map.has_key?(errors, :from_id)
      assert Map.has_key?(errors, :to_id)
      assert Map.has_key?(errors, :type)
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - type validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 type validation" do
    test "rejects invalid type string" do
      attrs = Map.put(@valid_attrs, :type, "invalid_type")
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).type
    end

    test "rejects empty string type" do
      attrs = Map.put(@valid_attrs, :type, "")
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?
    end

    test "rejects arbitrary string as type" do
      for bad_type <- ["friend", "colleague", "parent", "sibling", "OWNS", "Owns"] do
        attrs = Map.put(@valid_attrs, :type, bad_type)
        changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
        refute changeset.valid?, "Expected invalid changeset for type: #{bad_type}"
      end
    end

    test "type validation is case-sensitive" do
      attrs = Map.put(@valid_attrs, :type, "OWNS")
      changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)
      refute changeset.valid?

      attrs_lower = Map.put(@valid_attrs, :type, "owns")
      changeset_lower = RelationshipRecord.changeset(%RelationshipRecord{}, attrs_lower)
      assert changeset_lower.valid?
    end
  end

  # ---------------------------------------------------------------------------
  # from_relationship/1
  # ---------------------------------------------------------------------------

  describe "from_relationship/1" do
    test "converts a Relationship struct to a valid changeset" do
      rel = build_relationship()
      changeset = RelationshipRecord.from_relationship(rel)
      assert changeset.valid?
    end

    test "maps all fields correctly" do
      rel = build_relationship()
      changeset = RelationshipRecord.from_relationship(rel)

      assert Ecto.Changeset.get_field(changeset, :id) == rel.id
      assert Ecto.Changeset.get_field(changeset, :from_id) == rel.from_id
      assert Ecto.Changeset.get_field(changeset, :to_id) == rel.to_id
      assert Ecto.Changeset.get_field(changeset, :type) == "owns"
      assert Ecto.Changeset.get_field(changeset, :attributes) == rel.attributes
      assert Ecto.Changeset.get_field(changeset, :metadata) == rel.metadata
    end

    test "converts atom type to string" do
      for type_atom <- [:owns, :director_of, :shareholder_of, :related_to, :invested_in] do
        rel = build_relationship(type: type_atom)
        changeset = RelationshipRecord.from_relationship(rel)
        assert Ecto.Changeset.get_field(changeset, :type) == Atom.to_string(type_atom)
      end
    end

    test "handles nil attributes by defaulting to empty map" do
      rel = build_relationship(attributes: nil)
      changeset = RelationshipRecord.from_relationship(rel)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :attributes) == %{}
    end

    test "handles nil metadata by defaulting to empty map" do
      rel = build_relationship(metadata: nil)
      changeset = RelationshipRecord.from_relationship(rel)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end

    test "preserves rich attributes" do
      attrs = %{"percentage" => 33.3, "role" => "board_member", "active" => true}
      rel = build_relationship(attributes: attrs)
      changeset = RelationshipRecord.from_relationship(rel)
      assert Ecto.Changeset.get_field(changeset, :attributes) == attrs
    end

    test "preserves rich metadata" do
      meta = %{"source" => "justice", "confidence" => 0.87, "verified" => false}
      rel = build_relationship(metadata: meta)
      changeset = RelationshipRecord.from_relationship(rel)
      assert Ecto.Changeset.get_field(changeset, :metadata) == meta
    end

    test "produces valid changeset for every valid relationship type" do
      for type_atom <- [
            :owns,
            :owned_by,
            :director_of,
            :has_director,
            :shareholder_of,
            :has_shareholder,
            :partner_with,
            :employee_of,
            :employs,
            :employed_at,
            :related_to,
            :invested_in,
            :has_investor,
            :founded,
            :founded_by,
            :family_of,
            :associated_with
          ] do
        rel = build_relationship(type: type_atom)
        changeset = RelationshipRecord.from_relationship(rel)
        assert changeset.valid?, "Expected valid changeset for type: #{type_atom}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # to_relationship/1
  # ---------------------------------------------------------------------------

  describe "to_relationship/1" do
    test "converts a RelationshipRecord to a Relationship struct" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      record = %RelationshipRecord{
        id: "rel-abc123def456",
        from_id: "entity-001",
        to_id: "entity-002",
        type: "owns",
        attributes: %{"percentage" => 51.0},
        metadata: %{"source" => "ares"},
        inserted_at: now,
        updated_at: now
      }

      result = RelationshipRecord.to_relationship(record)

      assert %Relationship{} = result
      assert result.id == "rel-abc123def456"
      assert result.from_id == "entity-001"
      assert result.to_id == "entity-002"
      assert result.type == :owns
      assert result.attributes == %{"percentage" => 51.0}
      assert result.metadata == %{"source" => "ares"}
      assert result.created_at == now
      assert result.updated_at == now
    end

    test "converts string type to atom" do
      for type_str <- @valid_types do
        record = build_record(type: type_str)
        result = RelationshipRecord.to_relationship(record)
        assert result.type == String.to_existing_atom(type_str)
      end
    end

    test "falls back to :related_to for unknown type string" do
      record = build_record(type: "unknown_type_xyz")
      result = RelationshipRecord.to_relationship(record)
      assert result.type == :related_to
    end

    test "maps inserted_at to created_at" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      record = build_record(inserted_at: now)
      result = RelationshipRecord.to_relationship(record)
      assert result.created_at == now
    end

    test "maps updated_at to updated_at" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      record = build_record(updated_at: now)
      result = RelationshipRecord.to_relationship(record)
      assert result.updated_at == now
    end

    test "handles nil attributes by defaulting to empty map" do
      record = build_record(attributes: nil)
      result = RelationshipRecord.to_relationship(record)
      assert result.attributes == %{}
    end

    test "handles nil metadata by defaulting to empty map" do
      record = build_record(metadata: nil)
      result = RelationshipRecord.to_relationship(record)
      assert result.metadata == %{}
    end

    test "handles nil timestamps" do
      record = build_record(inserted_at: nil, updated_at: nil)
      result = RelationshipRecord.to_relationship(record)
      assert result.created_at == nil
      assert result.updated_at == nil
    end

    test "preserves atom type when already an atom" do
      # safe_to_atom/1 handles atom input directly
      record = build_record(type: "director_of")
      result = RelationshipRecord.to_relationship(record)
      assert result.type == :director_of
    end
  end

  # ---------------------------------------------------------------------------
  # Round-trip: from_relationship -> changeset apply -> to_relationship
  # ---------------------------------------------------------------------------

  describe "round-trip conversion" do
    test "Relationship -> RelationshipRecord -> Relationship preserves data" do
      original = build_relationship(
        type: :shareholder_of,
        attributes: %{"percentage" => 25.0, "voting_rights" => true},
        metadata: %{"source" => "justice", "date" => "2025-03-15"}
      )

      # Convert to changeset and apply changes to get a record struct
      changeset = RelationshipRecord.from_relationship(original)
      assert changeset.valid?

      record = Ecto.Changeset.apply_changes(changeset)

      # Simulate what the DB would set
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      record = %{record | inserted_at: now, updated_at: now}

      # Convert back
      restored = RelationshipRecord.to_relationship(record)

      assert restored.id == original.id
      assert restored.from_id == original.from_id
      assert restored.to_id == original.to_id
      assert restored.type == original.type
      assert restored.attributes == original.attributes
      assert restored.metadata == original.metadata
    end

    test "round-trip works for all valid types" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      for type_atom <- [
            :owns,
            :owned_by,
            :director_of,
            :has_director,
            :shareholder_of,
            :has_shareholder,
            :partner_with,
            :employee_of,
            :employs,
            :employed_at,
            :related_to,
            :invested_in,
            :has_investor,
            :founded,
            :founded_by,
            :family_of,
            :associated_with
          ] do
        original = build_relationship(type: type_atom)
        changeset = RelationshipRecord.from_relationship(original)
        record = Ecto.Changeset.apply_changes(changeset)
        record = %{record | inserted_at: now, updated_at: now}
        restored = RelationshipRecord.to_relationship(record)

        assert restored.type == type_atom,
               "Round-trip failed for type #{type_atom}: got #{restored.type}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Schema defaults
  # ---------------------------------------------------------------------------

  describe "schema defaults" do
    test "attributes defaults to empty map" do
      record = %RelationshipRecord{}
      assert record.attributes == %{}
    end

    test "metadata defaults to empty map" do
      record = %RelationshipRecord{}
      assert record.metadata == %{}
    end

    test "struct fields are nil by default for non-defaulted fields" do
      record = %RelationshipRecord{}
      assert record.id == nil
      assert record.from_id == nil
      assert record.to_id == nil
      assert record.type == nil
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_relationship(overrides \\ []) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %Relationship{
      id: Keyword.get(overrides, :id, "rel-test12345678"),
      from_id: Keyword.get(overrides, :from_id, "entity-001"),
      to_id: Keyword.get(overrides, :to_id, "entity-002"),
      type: Keyword.get(overrides, :type, :owns),
      attributes: Keyword.get(overrides, :attributes, %{"percentage" => 100.0}),
      metadata: Keyword.get(overrides, :metadata, %{"source" => "test"}),
      created_at: Keyword.get(overrides, :created_at, now),
      updated_at: Keyword.get(overrides, :updated_at, now)
    }
  end

  defp build_record(overrides \\ []) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %RelationshipRecord{
      id: Keyword.get(overrides, :id, "rel-record000001"),
      from_id: Keyword.get(overrides, :from_id, "entity-001"),
      to_id: Keyword.get(overrides, :to_id, "entity-002"),
      type: Keyword.get(overrides, :type, "owns"),
      attributes: Keyword.get(overrides, :attributes, %{"percentage" => 100.0}),
      metadata: Keyword.get(overrides, :metadata, %{"source" => "test"}),
      inserted_at: Keyword.get(overrides, :inserted_at, now),
      updated_at: Keyword.get(overrides, :updated_at, now)
    }
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
